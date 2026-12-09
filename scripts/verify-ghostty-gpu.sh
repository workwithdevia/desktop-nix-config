#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

for cmd in ghostty python3 tee date; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "ERROR: missing command: $cmd" >&2; exit 1
  }
done

LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ghostty-gpu-check"
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/ghostty-egl-$(date -u +%Y%m%dT%H%M%SZ).log"

echo "Ghostty: $(ghostty --version | head -n1)"
echo "A separate Ghostty window will open. Close that window to finish the test."
echo "The launch log will be captured at: $LOG_FILE"
echo
echo "Starting Ghostty with GHOSTTY_LOG=stderr ..."
set +e
GHOSTTY_LOG=stderr ghostty --gtk-single-instance=false 2>&1 | tee "$LOG_FILE"
status=${PIPESTATUS[0]}
set -e

python3 - "$LOG_FILE" "$status" <<'PY'
from pathlib import Path
import re
import sys

log = Path(sys.argv[1]).read_text(encoding='utf-8', errors='replace')
status = int(sys.argv[2])
gpu_ok = False
software_renderer = False
inconclusive = False
print('\n========== GHOSTTY GPU VERIFICATION ==========')
if status != 0:
    print(f'Ghostty process exited with status {status}.')

renderer = re.search(r'(?im)^.*renderer=.*OpenGL.*$', log)
if renderer:
    print(f'OpenGL renderer: {renderer.group(0).strip()}')
else:
    print('OpenGL renderer line not found in this build log.')

egl_vendor = re.search(r'(?im)^.*EGL vendor=([^\r\n]+)', log)
if egl_vendor:
    print(f'EGL vendor: {egl_vendor.group(1).strip()}')

device_match = re.search(r'(?i)Device:\s*(/dev/dri/renderD\d+)', log)
if not device_match:
    device_match = re.search(r'(?i)(/dev/dri/renderD\d+)', log)
if device_match:
    node = Path(device_match.group(1))
    print(f'EGL DRM render node: {node}')
    sysfs = Path('/sys/class/drm') / node.name / 'device'
    vendor_file = sysfs / 'vendor'
    device_file = sysfs / 'device'
    if vendor_file.exists():
        vendor = vendor_file.read_text().strip().lower()
        device = device_file.read_text().strip().lower() if device_file.exists() else 'unknown'
        print(f'PCI vendor/device: {vendor}:{device}')
        if vendor == '0x8086':
            if device == '0x3e92':
                print('RESULT: PASS — Ghostty EGL is bound to Intel UHD Graphics 630 (hardware GPU).')
                gpu_ok = True
            else:
                print('RESULT: PASS — Ghostty EGL is bound to an Intel GPU (hardware acceleration).')
                gpu_ok = True
        elif vendor in {'0x10de', '0x1002'}:
            print('RESULT: PASS — Ghostty EGL is bound to a discrete AMD/NVIDIA GPU (hardware acceleration).')
            gpu_ok = True
        else:
            print('RESULT: EGL selected a DRM render device; inspect the PCI ID above to identify it.')
            inconclusive = True
    else:
        print('Could not map the EGL render node to a PCI device through sysfs.')
        inconclusive = True
else:
    print('EGL render-node path was not present in the log.')
    inconclusive = True

if re.search(r'(?i)llvmpipe|softpipe|swrast|software rasterizer', log):
    print('RESULT: WARNING — software rasterizer signature found; GPU acceleration is not confirmed.')
    software_renderer = True
elif not device_match:
    print('RESULT: INCONCLUSIVE — no EGL DRM render node was logged. Keep this log for diagnosis.')
    inconclusive = True

print('\nUseful context:')
for line in log.splitlines():
    if re.search(r'(?i)EGL API version|EGL vendor=|renderer=|DMABUF|renderD\d+|llvmpipe|softpipe|swrast', line):
        print('  ' + line.strip())
if software_renderer:
    sys.exit(1)
if not gpu_ok:
    sys.exit(2 if inconclusive else 1)
PY

if command -v wl-copy >/dev/null 2>&1; then
  wl-copy <"$LOG_FILE" 2>/dev/null || true
  echo "\nFull GPU diagnostic log copied to Wayland clipboard."
fi
