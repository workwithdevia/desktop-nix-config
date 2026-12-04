#!/usr/bin/env bash
if pgrep -x ffmpeg >/dev/null; then
  pkill ffmpeg
else
  # Adjust 'hw:0' or the device for your system using 'arecord -l'.
  ffmpeg -y -f pulse -i 53 ~/$(date +%Y%m%d_%H%M%S).mp3 &
fi
