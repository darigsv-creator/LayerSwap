-- Lua 5.1: lua tests/unlocks.lua /path/to/LayerSwap.lua [baseline]
local f = assert(io.open(assert(arg[1]), 'rb'))
local s = f:read('*a'):gsub('\r\n', '\n'); f:close()
local baseline = arg[2] == 'baseline'
local function part(first, last)
  local a = assert(s:find(first, 1, true))
  local b = assert(s:find(last, a + #first, true))
  return s:sub(a, b - 1)
end
local noop = function() end
local now, sends, declines, stops, dead, flying = 10000, 0, 0, 0, false, false
local record = { start = 8800, moves = {}, hold = 12400 }
for i = 1, 10 do record.moves[i] = 8800 + i end
local env = setmetatable({
  FOREVER = true, ADDON = 'LayerSwap',
  time = function() return now end, GetTime = function() return now end,
  IsInGroup = function() return false end,
  UnitIsDeadOrGhost = function() return dead end,
  isSecret = function() return false end,
  L = function(s) return s end, LF = function(s) return s end,
  log = noop, refresh = noop, setNotice = noop, clock = tostring,
  DeclineGroup = noop,
  Host = { fighting = true, combatWatch = noop, popupUp = function() return true end,
    afterAsk = noop },
  Layer = { flying = function() return flying end },
  Send = {},
  requestSwap = function() sends = sends + 1; return 'sent' end,
  requestGuild = function() sends = sends + 1; return 'sent' end,
  Who = { FIGHT_LINE = "In combat", CAP = 10, CAP_FOR = 3600, COMBAT_REST = 6, LIVE_INVITE_FOR = 60,
    capRecord = function() return record end, capZone = function() return "TestZone" end,
    capHour = function(c) return c.start, #c.moves end,
    source = function() return nil end,
    stop = function() stops = stops + 1 end,
    closeInvite = function() declines = declines + 1 end },
}, { __index = _G })
local function exec(body) local c = assert(loadstring(body)); setfenv(c, env); return c() end
exec(part('function Who.capLeft(', 'function Who.capJoined('))
exec(part('function Who.capHand(', 'function Who.capNote('))
exec(part('function Who.fightLeft(', 'Who.SOURCES ='))
exec(part('function Who.fightInvite(', 'function Who.zoneInvite('))
exec(part('function Who.zoneInvite(', 'function Who.fightStart('))
exec(part('function Who.fightStart(', 'function Who.isAsk('))
local Who, Host = env.Who, env.Host
-- A persisted 40-minute hold and a counted ten-move cap are both local gates.
assert(Who.capLeft() == (baseline and 2400 or 0), '40-minute saved hold')
record.hold = nil
assert(Who.capLeft() == (baseline and 2400 or 0), 'ten moves in the current hour')
assert(Who.capHand() == nil, 'no misleading remaining-budget warning')
record.hold = 12400
assert(Who.fightLeft() == (baseline and true or nil), 'in-combat check')
Host.fighting, Host.foughtAt = false, now - 1
if baseline then assert(Who.fightLeft() == 5) else assert(Who.fightLeft() == nil) end
Host.fighting = true
-- Combat events must neither stop ongoing searches nor decline pending invites.
env.swap = { at = now, who = {} }
Who.liveInvite = { at = now, name = 'Host' }
Who.fightStart(); Who.fightInvite('in combat')
assert(stops == (baseline and 1 or 0), 'combat search cancellation')
assert(declines == (baseline and 1 or 0), 'combat invite decline')
Who.liveInvite = { at = now, name = 'Host' }
Who.zoneInvite()
assert(declines == (baseline and 2 or 0), 'zone-cap invite decline')
-- Load the actual request wrappers: normal and guild requests must bypass both gates.
exec(part('do\n  local swapAsk, guildAsk = requestSwap, requestGuild', 'local function statusLine('))
env.requestSwap(); env.requestGuild()
assert(sends == (baseline and 0 or 2), 'wrapped requests in combat with 40-minute hold')
-- Preserve death/flight restrictions and their event handling.
local before = sends
dead = true; env.requestSwap(); env.requestGuild(); assert(sends == before, 'death protection')
Who.liveInvite = { at = now, name = 'Host' }
local oldDeclines, oldStops = declines, stops
Who.fightStart('dead', 'dead'); Who.fightInvite('dead')
assert(stops == oldStops + 1 and declines == oldDeclines + 1, 'death events')
dead, flying = false, true
env.requestSwap(); assert(sends == before, 'flight protection')
print('PASS: '..(baseline and 'baseline gates reproduced' or 'zone cap, 40-minute hold, combat, post-combat, requests and invites unlocked; death/flight preserved'))
