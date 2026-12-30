//! Sway backend for GPUi Shell. State is read through swaymsg's JSON IPC and
//! refreshed on workspace, window, output and mode events.

use std::{
    collections::HashMap,
    env,
    io::{BufRead, BufReader},
    process::{Command as ProcessCommand, Stdio},
    sync::mpsc::{self, RecvTimeoutError},
    thread,
    time::Duration,
};

use anyhow::{Context, Result};
use futures_signals::signal::Mutable;
use serde_json::Value;
use tracing::info;

use crate::lifecycle::RunToken;

use super::types::{
    ActiveWindow, CompositorCommand, CompositorState, Monitor, Window, WindowGeometry, Workspace,
};

pub fn is_available() -> bool {
    env::var_os("SWAYSOCK").is_some()
}

fn items(value: &Value) -> &[Value] {
    value.as_array().map(|values| values.as_slice()).unwrap_or(&[])
}

fn number(value: &Value) -> i32 {
    value.as_i64()
        .and_then(|value| i32::try_from(value).ok())
        .unwrap_or_default()
}

fn query(kind: &str) -> Result<Value> {
    let output = ProcessCommand::new("swaymsg")
        .args(["-r", "-t", kind])
        .output()
        .with_context(|| format!("Failed to run swaymsg -t {kind}"))?;
    if !output.status.success() {
        anyhow::bail!(
            "swaymsg -t {kind} failed: {}",
            String::from_utf8_lossy(&output.stderr).trim()
        );
    }
    serde_json::from_slice(&output.stdout)
        .with_context(|| format!("Failed to parse Sway {kind} JSON"))
}

fn dispatch(command: &str) -> Result<()> {
    let output = ProcessCommand::new("swaymsg")
        .arg(command)
        .output()
        .with_context(|| format!("Failed to run Sway command: {command}"))?;
    if !output.status.success() {
        anyhow::bail!(
            "Sway command failed: {} ({})",
            command,
            String::from_utf8_lossy(&output.stderr).trim()
        );
    }

    let response = serde_json::from_slice::<Value>(&output.stdout).unwrap_or(Value::Null);
    if response.as_array().is_some_and(|items| {
        items.iter().any(|item| item["success"].as_bool() == Some(false))
    }) {
        anyhow::bail!("Sway rejected command: {command}");
    }
    Ok(())
}

fn map_workspaces(value: &Value) -> Vec<Workspace> {
    items(value)
        .iter()
        .map(|workspace| {
            let name = workspace["name"].as_str().unwrap_or_default().to_string();
            let id = workspace["id"]
                .as_i64()
                .map(|value| value as i32)
                .or_else(|| workspace["num"].as_i64().map(|value| value as i32))
                .unwrap_or_default();
            let index = workspace["num"]
                .as_i64()
                .map(|value| value as i32)
                .or_else(|| name.parse::<i32>().ok())
                .unwrap_or(id);
            Workspace {
                id,
                index,
                name,
                monitor: workspace["output"].as_str().unwrap_or_default().to_string(),
                monitor_id: None,
                windows: 0,
                is_special: false,
                has_urgent: workspace["urgent"].as_bool().unwrap_or(false),
            }
        })
        .collect()
}

fn map_monitors(value: &Value, workspaces: &[Workspace], raw_workspaces: &Value) -> Vec<Monitor> {
    items(value)
        .iter()
        .enumerate()
        .map(|(index, output)| {
            let name = output["name"].as_str().unwrap_or_default().to_string();
            let rect = &output["rect"];
            let mode = &output["current_mode"];
            let active_workspace_id = items(raw_workspaces)
                .iter()
                .find(|workspace| {
                    workspace["output"].as_str() == Some(name.as_str())
                        && workspace["focused"].as_bool() == Some(true)
                })
                .map(|workspace| number(&workspace["id"]))
                .unwrap_or_else(|| {
                    workspaces
                        .iter()
                        .find(|workspace| workspace.monitor == name)
                        .map(|workspace| workspace.id)
                        .unwrap_or_default()
                });
            Monitor {
                id: index as i128,
                name,
                active_workspace_id,
                special_workspace_id: 0,
                width: mode["width"]
                    .as_u64()
                    .or_else(|| rect["width"].as_u64())
                    .unwrap_or_default() as u32,
                height: mode["height"]
                    .as_u64()
                    .or_else(|| rect["height"].as_u64())
                    .unwrap_or_default() as u32,
                x: number(&rect["x"]),
                y: number(&rect["y"]),
                scale: output["scale"].as_f64().unwrap_or(1.0) as f32,
            }
        })
        .collect()
}

fn collect_windows(
    node: &Value,
    output_name: &str,
    workspace_id: i32,
    windows: &mut Vec<Window>,
) {
    let node_type = node["type"].as_str().unwrap_or_default();
    let output_name = if node_type == "output" {
        node["name"].as_str().unwrap_or(output_name)
    } else {
        output_name
    };
    let workspace_id = if node_type == "workspace" {
        number(&node["id"])
    } else {
        workspace_id
    };

    let properties = &node["window_properties"];
    let app_id = node["app_id"]
        .as_str()
        .or_else(|| properties["class"].as_str())
        .or_else(|| properties["instance"].as_str())
        .unwrap_or_default();
    let is_window = matches!(node_type, "con" | "floating_con")
        && (node.get("window").is_some_and(|value| !value.is_null())
            || !app_id.is_empty()
            || !properties.is_null());

    if is_window {
        let rect = &node["rect"];
        let id = node["id"]
            .as_i64()
            .map(|value| value.to_string())
            .or_else(|| node["id"].as_u64().map(|value| value.to_string()))
            .unwrap_or_default();
        windows.push(Window {
            id,
            app_id: app_id.to_string(),
            title: node["name"].as_str().unwrap_or_default().to_string(),
            monitor: output_name.to_string(),
            workspace_id,
            is_focused: node["focused"].as_bool().unwrap_or(false),
            is_minimized: false,
            is_urgent: node["urgent"].as_bool().unwrap_or(false),
            pid: node["pid"].as_u64().and_then(|pid| u32::try_from(pid).ok()),
            geometry: Some(WindowGeometry {
                x: number(&rect["x"]),
                y: number(&rect["y"]),
                width: rect["width"].as_u64().unwrap_or_default() as u32,
                height: rect["height"].as_u64().unwrap_or_default() as u32,
            }),
        });
    }

    for child in items(&node["nodes"]).iter().chain(items(&node["floating_nodes"])) {
        collect_windows(child, output_name, workspace_id, windows);
    }
}

fn keyboard_layout(value: &Value) -> String {
    let keyboard = items(value)
        .iter()
        .find(|input| input["type"].as_str() == Some("keyboard"));
    let Some(keyboard) = keyboard else {
        return String::new();
    };
    let index = keyboard["xkb_active_layout_index"].as_u64().unwrap_or(0) as usize;
    items(&keyboard["xkb_layout_names"])
        .get(index)
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string()
}

pub fn fetch_full_state() -> Result<CompositorState> {
    let raw_workspaces = query("get_workspaces")?;
    let raw_outputs = query("get_outputs")?;
    let raw_tree = query("get_tree")?;
    let raw_inputs = query("get_inputs")?;

    let mut workspaces = map_workspaces(&raw_workspaces);
    let monitors = map_monitors(&raw_outputs, &workspaces, &raw_workspaces);
    for workspace in &mut workspaces {
        workspace.monitor_id = monitors
            .iter()
            .find(|monitor| monitor.name == workspace.monitor)
            .map(|monitor| monitor.id);
    }

    let mut windows = Vec::new();
    collect_windows(&raw_tree, "", 0, &mut windows);
    let mut counts = HashMap::<i32, u16>::new();
    for window in &windows {
        *counts.entry(window.workspace_id).or_default() += 1;
    }
    for workspace in &mut workspaces {
        workspace.windows = counts.get(&workspace.id).copied().unwrap_or_default();
    }

    let active_workspace_id = items(&raw_workspaces)
        .iter()
        .find(|workspace| workspace["focused"].as_bool() == Some(true))
        .map(|workspace| number(&workspace["id"]));
    let active_window = windows
        .iter()
        .find(|window| window.is_focused)
        .map(|window| ActiveWindow {
            title: window.title.clone(),
            class: window.app_id.clone(),
            address: window.id.clone(),
        });

    Ok(CompositorState {
        workspaces,
        monitors,
        active_workspace_id,
        active_window,
        windows,
        keyboard_layout: keyboard_layout(&raw_inputs),
        submap: None,
    })
}

fn quote(value: &str) -> String {
    serde_json::to_string(value).unwrap_or_else(|_| "\"\"".to_string())
}

pub fn execute_command(command: CompositorCommand) -> Result<()> {
    match command {
        CompositorCommand::FocusWorkspace(id) => {
            let workspaces = query("get_workspaces")?;
            let workspace = items(&workspaces)
                .iter()
                .find(|workspace| number(&workspace["id"]) == id)
                .context("Workspace no longer exists in Sway")?;
            let index = workspace["num"].as_i64();
            let name = workspace["name"].as_str().unwrap_or_default();
            if let Some(index) = index.filter(|index| *index > 0) {
                dispatch(&format!("workspace number {index}"))
            } else {
                dispatch(&format!("workspace {}", quote(name)))
            }
        }
        CompositorCommand::FocusSpecialWorkspace(_) => dispatch("scratchpad show"),
        CompositorCommand::ToggleSpecialWorkspace(_) => dispatch("scratchpad show"),
        CompositorCommand::FocusMonitor(id) => {
            let outputs = query("get_outputs")?;
            let index = usize::try_from(id).context("Invalid Sway output index")?;
            let output = items(&outputs)
                .get(index)
                .context("Output no longer exists in Sway")?;
            let name = output["name"].as_str().unwrap_or_default();
            dispatch(&format!("focus output {}", quote(name)))
        }
        CompositorCommand::ScrollWorkspace(direction) => {
            if direction >= 0 {
                dispatch("workspace next")
            } else {
                dispatch("workspace prev")
            }
        }
        CompositorCommand::NextKeyboardLayout => {
            dispatch("input type:keyboard xkb_switch_layout next")
        }
        CompositorCommand::FocusWindow(id) => {
            let id = id.parse::<u64>().context("Invalid Sway container ID")?;
            dispatch(&format!("[con_id={id}] focus"))
        }
        CompositorCommand::CloseWindow(id) => {
            let id = id.parse::<u64>().context("Invalid Sway container ID")?;
            dispatch(&format!("[con_id={id}] kill"))
        }
        CompositorCommand::Custom(action, arguments) => {
            if action == "spawn" || action == "exec" {
                dispatch(&format!("exec --no-startup-id {arguments}"))
            } else {
                anyhow::bail!("Unsupported Sway custom dispatch: {action}");
            }
        }
    }
}

pub fn start_listener(data: Mutable<CompositorState>, token: RunToken) {
    token.supervise_blocking("Sway", move |token| run_listener(&data, token));
}

fn run_listener(data: &Mutable<CompositorState>, token: &RunToken) -> Result<()> {
    info!("Starting Sway IPC event listener");
    let mut child = ProcessCommand::new("swaymsg")
        .args([
            "-m",
            "-t",
            "subscribe",
            r#"["workspace","window","output","mode"]"#,
        ])
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .context("Failed to subscribe to Sway IPC events")?;
    let stdout = child.stdout.take().context("Sway event stream has no stdout")?;
    let (sender, receiver) = mpsc::channel::<std::result::Result<(), String>>();

    thread::Builder::new()
        .name("sway-events-reader".to_string())
        .spawn(move || {
            let mut reader = BufReader::new(stdout);
            loop {
                let mut line = String::new();
                match reader.read_line(&mut line) {
                    Ok(0) => {
                        let _ = sender.send(Err("Sway event stream closed".to_string()));
                        break;
                    }
                    Ok(_) => {
                        if sender.send(Ok(())).is_err() {
                            break;
                        }
                    }
                    Err(error) => {
                        let _ = sender.send(Err(error.to_string()));
                        break;
                    }
                }
            }
        })
        .context("Failed to start Sway event reader")?;

    token.active();
    let result = (|| -> Result<()> {
        loop {
            if !token.alive() {
                return Ok(());
            }

            match receiver.recv_timeout(Duration::from_millis(500)) {
                Ok(Ok(())) => {
                    let state = fetch_full_state().context("Failed to refresh Sway state")?;
                    token.write(data, |current| *current = state);
                    token.active();
                }
                Ok(Err(error)) => anyhow::bail!("Sway event listener failed: {error}"),
                Err(RecvTimeoutError::Timeout) => {
                    if let Some(status) = child.try_wait()? {
                        anyhow::bail!("Sway event listener exited: {status}");
                    }
                }
                Err(RecvTimeoutError::Disconnected) => {
                    anyhow::bail!("Sway event reader disconnected");
                }
            }
        }
    })();
    let _ = child.kill();
    let _ = child.wait();
    result
}
