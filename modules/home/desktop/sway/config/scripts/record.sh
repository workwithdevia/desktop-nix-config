#!/usr/bin/env bash
if pgrep -x wf-recorder >/dev/null; then
  pkill -INT wf-recorder
else
  # Capture the focused monitor.
  output=$(swaymsg -t get_outputs | jq -r ".[] | select(.focused) | .name")

  # Start the recording using the $output variable.
  nohup wf-recorder -o "$output" -f ~/$(date +%Y%m%d_%H%M%S).mp4 >/dev/null 2>&1 &
fi

#testing second screen...
