#!/usr/bin/env python3
"""Apply the single-line patch to a locally installed LayerSwap 1.14.84."""
import hashlib
import sys
from pathlib import Path

path = Path(sys.argv[1]) if len(sys.argv) == 2 else None
if path is None or not path.is_file():
    raise SystemExit('Usage: python3 apply_patch.py /path/to/LayerSwap/LayerSwap.lua')
original = path.read_bytes()
old = b'local SWAP_COOLDOWN = 10\r\n'
new = b'local SWAP_COOLDOWN = 0 -- Local patch: no shared request cooldown.\r\n'
if new in original:
    raise SystemExit('Already patched; no changes made.')
expected = '08132ea4a6171d552c6c1ac4b0110311207f5dab3b1c5fc8a157977cab1b3f97'
if hashlib.sha256(original).hexdigest() != expected:
    raise SystemExit('Unknown LayerSwap.lua version; no changes made. Expected CurseForge 1.14.84.')
if original.count(old) != 1:
    raise SystemExit('Expected exactly one cooldown declaration; no changes made.')
backup = path.with_suffix('.lua.before-no-global-cd')
if backup.exists():
    raise SystemExit('Backup already exists; no changes made.')
with backup.open('xb') as f:
    f.write(original)
try:
    path.write_bytes(original.replace(old, new))
except Exception:
    path.write_bytes(original)
    raise
print('Patched: shared request cooldown 10 -> 0 seconds. Backup:', backup)
