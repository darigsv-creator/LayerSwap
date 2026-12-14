#!/usr/bin/env python3
"""Apply local request unlocks to the known LayerSwap 1.14.84 build."""
import hashlib
import sys
from pathlib import Path

path = Path(sys.argv[1]) if len(sys.argv) == 2 else None
if path is None or not path.is_file():
    raise SystemExit('Usage: python3 apply_patch.py /path/to/LayerSwap/LayerSwap.lua')
original = path.read_bytes()
digest = hashlib.sha256(original).hexdigest()
if digest == 'c3d4334548b41dec1ab45521e25c6114129a34874ec92e1b997b747d2fd3d178':
    raise SystemExit('Already patched; no changes made.')
if digest not in {
    '08132ea4a6171d552c6c1ac4b0110311207f5dab3b1c5fc8a157977cab1b3f97',
    '030544d7361e86705534900b2c9705dbcec44977714ca4f449cb54fcd92fcc1f',
}:
    raise SystemExit('Unknown LayerSwap.lua version; no changes made. Expected CurseForge 1.14.84 or our first patch.')
s = original.decode().replace('\r\n', '\n')
s = s.replace('local SWAP_COOLDOWN = 10\n', 'local SWAP_COOLDOWN = 0 -- Local patch: no shared request cooldown.\n')
def replace_function(name, next_name, body):
    global s
    start = s.index('function ' + name + '(')
    end = s.index('function ' + next_name + '(', start)
    s = s[:start] + body + '\n\n' + s[end:]
replace_function('Who.capLeft', 'Who.capJoined', '''function Who.capLeft()
  -- Local patch: saved zone counts/holds do not block swap requests or invites.
  return 0
end''')
replace_function('Who.fightLeft', 'Who.dead', '''function Who.fightLeft(now)
  -- Local patch: allow requests/invites during combat and immediately after it.
  return nil
end

Who.DEAD_LINE = L("No swap while you are dead - ask again once you are alive.")''')
replace_function('Who.capHand', 'Who.capNote', '''function Who.capHand()
  -- Local patch: do not show a remaining budget for a disabled local limit.
  return nil
end''')
for signature in ('function Who.fightInvite(why)', 'function Who.fightStart(why, line)'):
    s = s.replace(signature, signature + '\n  -- Local patch: combat must not cancel a search or decline a pending invite.\n  if why ~= "dead" then return end')
patched = s.replace('\n', '\r\n').encode()
if hashlib.sha256(patched).hexdigest() != 'c3d4334548b41dec1ab45521e25c6114129a34874ec92e1b997b747d2fd3d178':
    raise SystemExit('Unexpected patch result; no changes made.')
backup = path.with_suffix('.lua.before-local-unlocks')
if backup.exists():
    raise SystemExit('Backup already exists; no changes made.')
with backup.open('xb') as f:
    f.write(original)
try:
    path.write_bytes(patched)
except Exception:
    path.write_bytes(original)
    raise
print('Patched: no shared request cooldown, local zone cap/hold, or combat request block. Backup:', backup)
