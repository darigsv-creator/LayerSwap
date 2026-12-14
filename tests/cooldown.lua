-- Run with Lua 5.1: lua tests/cooldown.lua /path/to/LayerSwap.lua
local f = assert(io.open(assert(arg[1]), 'rb'))
local source = f:read('*a'):gsub('\r\n', '\n'); f:close()
local function part(first, last)
  local a = assert(source:find(first, 1, true))
  local b = assert(source:find(last, a + #first, true))
  return source:sub(a, b - 1)
end
local noop = function() end
local function run(cd)
  local sends, boxes = 0, 0
  local env = setmetatable({
    SWAP_COOLDOWN = cd, SWAP_TTL = 120, STOP_AFTER = 1,
    GetTime = function() return 100 end,
    IsInGroup = function() return false end,
    IsInGuild = function() return true end,
    L = function(s) return s end, LF = function(s) return s end,
    Layer = { instance = function() end, same = function() return false end,
      flying = function() return false end },
    Who = { ttl = function() return 120 end, can = function() return true end,
      ask = function() sends = sends + 1; return true end,
      dead = function() return false end, fightLeft = function() end,
      capLeft = function() return 0 end, capHand = function() end },
    Send = { restricted = function() return true end, joinHub = noop,
      box = function() boxes = boxes + 1 end, offerGeneral = function() return false end },
    Host = {}, stopped = { at = -1000, guildAt = -1000 },
    setNotice = noop, refresh = noop, log = noop,
    askText = function() return 'request' end,
    waitingAsk = function() return false end,
  }, {__index = _G})
  local function compile(body, name)
    local chunk = assert(loadstring(body .. '\nreturn ' .. name))
    setfenv(chunk, env); return chunk()
  end
  local request = compile(part('local function requestSwap(', 'local function waitingAsk('), 'requestSwap')
  local guild = compile(part('local function requestGuild(', 'local function leaveAndAskAgain('), 'requestGuild')
  local state = compile(part('local function swapState(', 'local function paintSwap('), 'swapState')
  -- Active request, a stopped request, and recent player search each used to block.
  local setups = {
    function() env.swap = { at = 99 } end,
    function() env.stopped.at = 99 end,
    function() env.Who.lastAt = 99 end,
    function() env.swap = { at = 100 } end,
  }
  for _, setup in ipairs(setups) do
    env.swap = nil; env.stopped.at = -1000; env.Who.lastAt = nil
    setup()
    local before = sends
    request(nil, 'test')
    assert(sends - before == (cd == 0 and 1 or 0), 'request cooldown')
    local _, ready = state(100)
    assert(ready == (cd == 0), 'button readiness')
  end
  for _, active in ipairs({true, false}) do
    env.swap = active and { at = 99, guildAt = 99 } or nil
    env.stopped.guildAt = active and -1000 or 99
    local before = boxes
    guild('test')
    assert(boxes - before == (cd == 0 and 1 or 0), 'guild cooldown')
  end
  -- A search already in progress must still prevent duplicate searches.
  env.swap = nil; env.stopped.at = -1000; env.Who.lastAt = nil
  env.Who.pending = { at = 99 }
  local before = sends
  request(nil, 'test')
  assert(sends == before, 'pending search guard')
end
run(10) -- Reproduce the baseline behavior.
run(0) -- Verify the patched behavior using the same original functions.
print('PASS: request, stop/retry, search, guild, button, same-tick retry, pending search guard')
