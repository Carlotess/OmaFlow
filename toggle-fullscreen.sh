#!/usr/bin/env bash
set -euo pipefail

action="${1:-toggle}"

case "$action" in
  on|down)
    # Closed -> History (fullscreen) -> Day menu (fullscreen)
    omarchy-shell carlos.tiempos stepDown >/dev/null 2>&1 || true
    ;;
  off|up)
    # Day menu -> History -> Closed (or un-maximize active window when already closed)
    res="$(omarchy-shell carlos.tiempos stepUp 2>/dev/null || true)"
    if [[ "$res" == *"inactive"* ]]; then
      is_max="$(hyprctl activewindow -j 2>/dev/null | jq -r '.fullscreen // 0' 2>/dev/null || echo 0)"
      if [[ "$is_max" == "1" ]]; then
        hyprctl dispatch fullscreen 1 >/dev/null 2>&1 || true
      fi
    fi
    ;;
  *)
    res="$(omarchy-shell carlos.tiempos toggleFullscreen 2>/dev/null || true)"
    if [[ "$res" != *"toggled"* ]]; then
      hyprctl dispatch fullscreen 1 >/dev/null 2>&1 || true
    fi
    ;;
esac
