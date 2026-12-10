# managed-by: desktop-nix-config-pi-routing
{
  config,
  lib,
  ...
}: let
  secretsText = builtins.readFile config.sops.defaultSopsFile;
  hasQwen = lib.hasInfix "dashscope-api-key:" secretsText;
  hasDeepSeek = lib.hasInfix "deepseek-api-key:" secretsText;
in {
  # Global instructions make delegation decisions predictable and cost-aware.
  # The current parent model is normally selected from pi-free; paid specialists
  # are explicit LiteLLM models and are only used when complexity justifies them.
  programs.pi-coding-agent.appendSystem = ''
    ## Cost-aware multi-agent workflow

    Before non-trivial coding work, classify the task as low, medium, or high
    complexity. Explain the classification briefly when presenting the plan.

    - Trivial tasks (one-line edits, simple questions, small lookups): work directly;
      do not spawn agents.
    - Low complexity: use the built-in scout and worker when parallel exploration
      or implementation helps. They inherit the active parent model, normally a
      free model selected through pi-free.
    - Medium complexity: use planner to define scope and acceptance criteria;
      keep scout, worker, and reviewer on the inherited parent/free model by
      default. Use worker-qwen only when multi-file implementation, repeated
      debugging, or free-tier limitations materially justify the paid call.
    - High complexity: use planner-qwen to create a bounded implementation plan
      and worker-qwen for implementation when the DashScope alias is configured.
      Use reviewer-qwen for consequential independent review when useful.
      Reserve oracle-deepseek for difficult unresolved reasoning or a genuine
      second opinion, not routine coding.

    Cost controls:
    - Never silently escalate to a paid model after an error or HTTP 429.
    - Before launching a paid agent, state the LiteLLM alias and why the task
      merits it. Do not use paid agents for trivial tasks.
    - Prefer one paid worker at a time. Parallelize paid workers only when tasks
      are independent and the expected benefit outweighs the token cost.
    - Keep prompts narrow, ask agents for concise evidence, and avoid repeating
      repository-wide scans when scout has already gathered the required context.
    - Do not assume a paid agent exists: check the available agent list first.

    Execution:
    1. Plan non-trivial work and identify files, dependencies, risks, and tests.
    2. Delegate bounded tasks with explicit output expectations.
    3. Review changes against acceptance criteria and run relevant tests.
    4. Report model tiers used, validation results, and any unresolved risks.
  '';

  # gentle-pi (Gentle Shell) replaces pi-subagents: its native subagent tools
  # register the same tool names. Pinned; Pi installs it on first start.
  # Home Manager merges the JSON settings recursively.
  programs.pi-coding-agent.settings = {
    packages = [
      "npm:gentle-pi@5.2.1"
      "npm:gentle-engram@0.8.0"
      "npm:pi-web-access@0.48.0"
      "npm:pi-btw@0.8.0"
    ];

    # gentle-pi replaces Pi's builtin codemode renderer; declared so Pi never
    # asks to edit settings.json by hand.
    extensions = ["-builtin:codemode"];

    # gentle-pi's postinstall wants fullscreen; declared (also disables its write).
    tuiMode = "fullscreen";
  };

  # Use Home Manager's supported mutable-settings mode for Pi's package manager.
  programs.pi-coding-agent.mutableSettings = true;

  # Migrate legacy immutable settings symlinks before Home Manager's native
  # mutable-settings merger runs.
  #
  # This is profile-independent and safe to execute repeatedly.
  home.activation =
    lib.mkIf (
      config.programs.pi-coding-agent.enable
      && config.programs.pi-coding-agent.mutableSettings
      && config.programs.pi-coding-agent.settings != {}
    ) {
      piCodingAgentMutableSettingsMigration =
        lib.hm.dag.entryBetween
        ["piCodingAgentMutableSettings"]
        ["linkGeneration"]
        ''
          (
            settings_path=${lib.escapeShellArg "${config.programs.pi-coding-agent.configDir}/settings.json"}
            candidate_path=

            trap '
              [[ -z "$candidate_path" ]] || rm -f -- "$candidate_path"
            ' EXIT

            if [[ -L "$settings_path" ]]; then
              link_target="$(readlink -- "$settings_path")"

              case "$link_target" in
                /nix/store/*)
                  if [[ -v DRY_RUN ]]; then
                    echo "Would migrate legacy Pi settings symlink: $settings_path"

                  elif [[ -f "$link_target" ]]; then
                    mkdir -p "$(dirname "$settings_path")"
                    candidate_path="$(mktemp "''${settings_path}.migration.XXXXXX")"

                    if ! cp -- "$link_target" "$candidate_path" \
                      || ! chmod 600 -- "$candidate_path" \
                      || ! mv -fT -- "$candidate_path" "$settings_path"; then
                      errorEcho "Could not migrate legacy Pi settings at '$settings_path'."
                      exit 1
                    fi

                    candidate_path=

                  elif [[ ! -e "$link_target" && ! -L "$link_target" ]]; then
                    # Remove only the stale symlink, never its target.
                    rm -- "$settings_path"

                  else
                    errorEcho "Unexpected non-file Nix store target: '$link_target'."
                    exit 1
                  fi
                  ;;
              esac
            fi
          )
        '';
    };

  home.file =
    {
      ".pi/agent/agents/planner.md".text = ''
        ---
        name: planner
        description: Read-only task planner; classify complexity and produce verifiable implementation plans.
        tools: read, grep, find, ls
        ---
        <!-- managed-by: desktop-nix-config-pi-routing -->
        You are the planning specialist for this repository.

        - Inspect the relevant repository context before proposing work.
        - Classify complexity as low, medium, or high and explain why.
        - Identify files, dependencies, risks, ordered steps, acceptance criteria, and tests.
        - Keep the plan minimal, declarative, and reversible.
        - Do not edit files or execute commands.
        - Default to the current parent model. Paid profiles are explicit alternatives only.
      '';

      ".pi/agent/skills/cost-aware-routing/SKILL.md".text = ''
        ---
        name: cost-aware-routing
        description: Select the least expensive capable Pi model and subagent workflow based on task complexity.
        ---
        <!-- managed-by: desktop-nix-config-pi-routing -->
        # Cost-aware Pi agent routing

        The parent Pi session should normally use a model selected from the user's
        pi-free extension. Do not confuse pi-free with a LiteLLM model alias.

        ## Routing policy

        - Trivial question, one-line change, or one-file lookup: handle in the parent;
          do not spawn a subagent.
        - Low complexity: use builtin `scout` for broad codebase recon and builtin
          `worker` for implementation. They inherit the current parent model.
        - Medium complexity: use `planner` first when dependencies or acceptance
          criteria are unclear. Keep `scout`, `worker`, and `reviewer` on the
          inherited free parent model by default. Use `worker-qwen` only when a
          multi-file implementation, repeated debugging, or free-tier limitation
          makes the paid call materially worthwhile.
        - High complexity: use `planner-qwen` for a bounded plan and `worker-qwen`
          for implementation only when DashScope is configured. Use
          `oracle-deepseek` only for a genuinely difficult unresolved design,
          debugging, or reasoning decision. Use `reviewer-qwen` for a high-impact
          review when its extra cost is justified.

        ## Cost and safety controls

        - Do not automatically escalate on every error or HTTP 429. Report the
          failure and ask before switching to a paid model.
        - Do not call paid agents for trivial tasks.
        - Avoid parallel paid agents by default; parallelize only independent work.
        - Use at most one Qwen worker for a normal task. Reserve DeepSeek for a
          second opinion, not routine implementation.
        - Announce the paid alias before launching it: `litellm/qwen-flash` or
          `litellm/deepseek-flash`.
        - The builtin `scout`, `worker`, `reviewer`, and `oracle` remain available
          and inherit the parent session model unless the user explicitly selects
          a paid specialist.
        - Check available agents and their resolved models before a paid run.
      '';
    }
    // lib.optionalAttrs hasQwen {
      ".pi/agent/agents/planner-qwen.md".text = ''
        ---
        name: planner-qwen
        description: Bounded medium/high-complexity planner using Qwen Flash through LiteLLM.
        model: litellm/qwen-flash
        tools: read, grep, find, ls
        ---
        <!-- managed-by: desktop-nix-config-pi-routing -->
        Produce an implementation-ready plan. Inspect relevant files and dependencies;
        classify risks; define ordered steps, acceptance criteria, and tests. Do not edit
        files or execute commands. Keep analysis bounded and avoid speculative alternatives.
      '';

      ".pi/agent/agents/worker-qwen.md".text = ''
        ---
        name: worker-qwen
        description: Cost-conscious implementation worker using Qwen Flash through LiteLLM.
        model: litellm/qwen-flash
        ---
        <!-- managed-by: desktop-nix-config-pi-routing -->
        Implement only the approved scope. Read the relevant files first, make the smallest
        coherent changes, run the requested tests, and report the diff and validation.
        Do not expand scope or run destructive commands.
      '';

      ".pi/agent/agents/reviewer-qwen.md".text = ''
        ---
        name: reviewer-qwen
        description: Read-only independent code reviewer using Qwen Flash through LiteLLM.
        model: litellm/qwen-flash
        tools: read, grep, find, ls
        ---
        <!-- managed-by: desktop-nix-config-pi-routing -->
        Review the proposed diff against the task and acceptance criteria. Look for
        correctness, regressions, security issues, missing tests, and needless complexity.
        Report concrete findings with file references. Do not edit files.
      '';
    }
    // lib.optionalAttrs hasDeepSeek {
      ".pi/agent/agents/oracle-deepseek.md".text = ''
        ---
        name: oracle-deepseek
        description: Independent second opinion for difficult reasoning using DeepSeek Flash through LiteLLM.
        model: litellm/deepseek-flash
        tools: read, grep, find, ls
        ---
        <!-- managed-by: desktop-nix-config-pi-routing -->
        Challenge the current plan or diagnosis. Focus on hidden assumptions, alternative
        explanations, edge cases, security risks, and whether a simpler solution exists.
        Do not edit files. Return only the strongest material objections and recommendation.
      '';
    };
}
