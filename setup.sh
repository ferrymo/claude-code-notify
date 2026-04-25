#!/usr/bin/env bash
# setup.sh — Pre-install dependencies for macOS/Linux (called at SessionStart)
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ICON_DIR="$HOME/.claude"
ICON_PATH="$ICON_DIR/notify-icon.png"

# Generate icon if missing (same logic as notify.sh)
if [ ! -f "$ICON_PATH" ]; then
  py=$(command -v python3 || command -v python || true)
  if [ -n "$py" ]; then
    "$py" - "$ICON_PATH" << 'PYEOF' 2>/dev/null || true
import struct, zlib, sys, os
size = 64; bg = (45, 45, 45); cx = cy = r = size // 2
pixels = []
for y in range(size):
    row = []
    for x in range(size):
        dx, dy = x - cx, y - cy
        row.append(bg + (255,) if dx*dx + dy*dy <= r*r else (0,0,0,0))
    pixels.append(row)
def chunk(ctype, data):
    c = ctype + data
    return struct.pack('>I', len(data)) + c + struct.pack('>I', zlib.crc32(c) & 0xffffffff)
ihdr = struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0)
filtered = b''
for row in pixels:
    filtered += b'\x00'
    for r,g,b,a in row:
        filtered += struct.pack('BBBB', r, g, b, a)
os.makedirs(os.path.dirname(sys.argv[1]), exist_ok=True)
with open(sys.argv[1], 'wb') as f:
    f.write(b'\x89PNG\r\n\x1a\n')
    f.write(chunk(b'IHDR', ihdr))
    f.write(chunk(b'IDAT', zlib.compress(filtered)))
    f.write(chunk(b'IEND', b''))
PYEOF
  fi
fi

# macOS: check terminal-notifier
if [ "$(uname -s)" = "Darwin" ]; then
  if ! command -v terminal-notifier &>/dev/null; then
    echo "[claude-code-notify] tip: brew install terminal-notifier for icon support"
  fi
fi

# Linux: check notify-send
if [ "$(uname -s)" = "Linux" ]; then
  if ! command -v notify-send &>/dev/null; then
    echo "[claude-code-notify] tip: sudo apt install libnotify-bin"
  fi
fi
