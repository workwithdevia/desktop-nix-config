#!/usr/bin/env bash

# Make sure user PATH is loaded if dms/jq are in ~/.nix-profile/bin or ~/.local/bin
export PATH="$HOME/.nix-profile/bin:$HOME/.local/bin:$PATH"

# Imprime el nombre de la cheatsheet (config/cheatsheets/<nombre>.json) que
# corresponde a la ventana enfocada. Si algún programa no sale, mira su id con:
#   swaymsg -t get_tree | jq '..|select(.focused?==true)|{app_id,class:.window_properties.class,name}'
APP=$(swaymsg -t get_tree | jq -r '
  {
    "code": "vscode",
    "code-oss": "vscode",
    "btop-float": "btop",
    "org.qbittorrent.qbittorrent": "qbittorrent",
    "com.bitwarden.desktop": "bitwarden",
    "org.jkiss.dbeaver.core.product": "dbeaver"
  } as $alias
  | ..
  | select(.focused? == true)
  | (.app_id // .window_properties.class // "" | ascii_downcase) as $id
  | (.name // "" | ascii_downcase) as $name
  | if ($id | contains("chromium") or contains("chrome")) then
      "chrome"
    elif ($id == "org.wezfurlong.wezterm") then
      if   ($name | contains("nvim"))    then "nvim"
      elif ($name | contains("lazygit")) then "lazygit"
      elif ($name | contains("goose"))   then "goose"
      elif ($name | contains("yazi"))    then "yazi"
      elif ($name | contains("btop"))    then "btop"
      elif ($name | contains("zellij"))  then "zellij"
      else "wezterm" end
    else
      ($alias[$id] // $id)
    end
')

dms ipc call keybinds toggle "$APP"
