-- lua tests/test_spawning_ext.lua (from the project folder): integration of spawning.lua & spawnMotion.lua
package.path = 'mod/lua/ge/extensions/?.lua;' .. package.path

local passed, failed = 0, 0
local function check(name, ok, info)
  if ok then passed = passed + 1 else failed = failed + 1 print('FAIL ' .. name .. (info and (': ' .. tostring(info)) or '')) end
end

local cmds = {}
local saved = nil
local uiTexts = {}
ui_imgui = setmetatable({
  BoolPtr = function(v) return { [0] = v } end,
  IntPtr = function(v) return { [0] = v } end,
  ImVec2 = function(x, y) return { x = x, y = y } end,
  SetNextWindowSize = function() end,
  Begin = function() return true end,
  End = function() end,
  Separator = function() end,
  SameLine = function() end,
  Text = function(t) uiTexts[#uiTexts + 1] = tostring(t) end,
  TextDisabled = function(t) uiTexts[#uiTexts + 1] = tostring(t) end,
  Checkbox = function(label, p) uiTexts[#uiTexts + 1] = tostring(label); return false end,
  SliderInt = function(label) uiTexts[#uiTexts + 1] = tostring(label); return false end,
  Button = function(label) uiTexts[#uiTexts + 1] = tostring(label); return false end,
  GetIO = function() return { DisplaySize = { x = 1920, y = 1080 } } end,
}, { __index = function() return function() return false end end })
function log() end
function jsonReadFile() return saved end
function jsonWriteFile(_, t) saved = t return true end
function vec3(x, y, z) return { x = x, y = y, z = z } end
function quatFromDir(d) return { dir = d } end

local function P(x, y, z) return { x = x, y = y, z = z or 0 } end
local nodes = {
  n1 = { pos = P(0, 0), radius = 4, links = {} },
  n2 = { pos = P(250, 0), radius = 4, links = {} },
  n3 = { pos = P(550, 0), radius = 4, links = {} },
  n4 = { pos = P(900, 0), radius = 4, links = {} },
}
local function link(a, b, e)
  e.inNode, e.outNode = a, b
  e.inPos, e.outPos = nodes[a].pos, nodes[b].pos
  e.inRadius, e.outRadius = 4, 4
  nodes[a].links[b] = e
  nodes[b].links[a] = e
end
link('n1', 'n2', { speedLimit = 30, lanes = '-+', oneWay = false })
link('n2', 'n3', { speedLimit = 30, lanes = '-+', oneWay = false })
link('n3', 'n4', { speedLimit = 30, lanes = '-+', oneWay = false })

local traffic, vehState = {}, {}
local pPos, pVel = P(10, 0), P(28, 0)
local camPos, camFwd = P(10, 0), P(1, 0)
be = { getPlayerVehicleID = function() return 99 end }
getPlayerVehicle = function()
  return {
    getPosition = function() return pPos end,
    getVelocity = function() return pVel end,
    getDirectionVector = function() return P(1, 0) end,
  }
end
core_camera = {
  getPosition = function() return camPos end,
  getForward = function() return camFwd end,
  getFovDeg = function() return 65 end,
}
map = {
  objects = {},
  getMap = function() return { nodes = nodes } end,
  getRoadRules = function() return { rightHandDrive = false } end,
  findClosestRoad = function(p)
    if p.x < 250 then return 'n1', 'n2', 0 elseif p.x < 550 then return 'n2', 'n3', 0 else return 'n3', 'n4', 0 end
  end,
}

local safeTeleports, origTeleports = {}, {}
spawn = {
  safeTeleport = function(o, pos, rot)
    safeTeleports[#safeTeleports + 1] = { id = o._id, pos = pos, rot = rot }
    traffic[o._id].pos = pos
    return true
  end,
}
gameplay_traffic = {
  getState = function() return 'on' end,
  getTrafficData = function() return traffic end,
  forceTeleport = function(id) origTeleports[#origTeleports + 1] = id; return 'orig' end,
}

function getObjectByID(id)
  if id == 99 then
    return { getPosition = function() return pPos end, getVelocity = function() return pVel end, getDirectionVector = function() return P(1, 0) end }
  end
  local td = traffic[id]
  if not td then return nil end
  vehState[id] = vehState[id] or { active = true, alpha = 1, dir = P(1, 0), vel = P(0, 0) }
  local vs = vehState[id]
  return {
    _id = id,
    getActive = function() return vs.active end,
    getPosition = function() return td.pos end,
    getVelocity = function() return vs.vel end,
    getDirectionVector = function() return vs.dir end,
    setMeshAlpha = function(_, a) vs.alpha = a end,
    queueLuaCommand = function(_, c) cmds[id] = cmds[id] or {}; cmds[id][#cmds[id] + 1] = c end,
  }
end

local M = require('trafficDriverStyles')
M.onExtensionLoaded()
local st = M.getSettings()
check('settings defaults: horizonSpawn=true, sightShield=true',
  st.horizonSpawn == true and st.sightShield == true)

-- 1. Horizon spawn on highway speed (>= 20 m/s): places ahead/oncoming via spawn.safeTeleport, runs onRefresh + role scrub before cloakPreRoll, then settles via onLaunchReport
local refreshed = 0
traffic[1] = {
  isAi = true, state = 'active', respawnCount = 0, speed = 0, pos = P(-250, 0),
  role = { name = 'follow', state = 'follow', actionName = 'follow', resetAction = function(r) r.state = 'none' end },
  onRefresh = function() refreshed = refreshed + 1 end,
  tracking = { n1 = 'n1', n2 = 'n2', pos = P(-250, 0), speedLimit = 30 },
  respawn = { activeRadius = 200, finalRadius = 250 },
}
M.onUpdate(0.1)
gameplay_traffic.forceTeleport(1)
check('highway horizon spawn uses safeTeleport, calls onRefresh + scrubs follow role, cloaks preRoll',
  #safeTeleports == 1 and refreshed == 1 and traffic[1].role.name == 'standard' and traffic[1].state == 'preRoll'
  and traffic[1].alpha == 0 and M._launchWait()[1] ~= nil, tostring(traffic[1].state))

-- Advance launchWait through prep -> impulse -> settle -> onLaunchReport -> fadeIn
M.onUpdate(0.1)
M.onUpdate(0.1)
local hasApplyVel, hasDriveGuard = false, false
for _, c in ipairs(cmds[1] or {}) do
  if c:find('thrusters.applyVelocity', 1, true) then hasApplyVel = true end
  if c:find('grb_mde', 1, true) then hasDriveGuard = true end
end
check('horizon launchWait queues soft thrusters.applyVelocity + minimal Drive guard',
  hasApplyVel and hasDriveGuard)
local w1 = M._launchWait()[1]
local okUncloak = M.onLaunchReport(1, w1.target, w1.target, 0, 0)
check('onLaunchReport uncloaks vehicle to fadeIn once drivetrain settled',
  okUncloak == true and traffic[1].state == 'fadeIn' and M._launchWait()[1] == nil)

-- 2. Town-speed bypass (< 20 m/s): falls back to origTeleport
pVel = P(12, 0)
traffic[2] = {
  isAi = true, state = 'active', respawnCount = 0, speed = 10, pos = P(-200, 0),
  role = { name = 'standard', state = 'none', actionName = 'none' },
  onRefresh = function() end,
  tracking = { n1 = 'n1', n2 = 'n2', pos = P(-200, 0) },
}
gameplay_traffic.forceTeleport(2)
check('town-speed (< 20 m/s) bypasses horizon spawn and uses origTeleport', #origTeleports == 1 and origTeleports[1] == 2)
pVel = P(28, 0)

-- 3. Orphan-cloak automatic recovery
traffic[3] = {
  isAi = true, state = 'preRoll', alpha = 0, respawnCount = 0, speed = 25, pos = P(500, 0),
  role = { name = 'standard', state = 'none', actionName = 'none' },
}
vehState[3] = { active = true, alpha = 0, dir = P(1, 0), vel = P(25, 0) }
for _ = 1, 20 do M.onUpdate(0.1) end
check('orphaned preRoll vehicle automatically uncloaked to fadeIn after 1.7 s', traffic[3].state == 'fadeIn')

-- 4. Immediate recycle of cloaked vehicle reversing across a fast road
traffic[4] = {
  isAi = true, state = 'preRoll', alpha = 0, respawnCount = 0, speed = 3, pos = P(450, 0),
  role = { name = 'standard', state = 'none', actionName = 'none' },
}
vehState[4] = { active = true, alpha = 0, dir = P(1, 0), vel = P(-2, 0) } -- reversing!
origTeleports = {}
M.onUpdate(0.1)
check('cloaked vehicle reversing on fast road immediately recycled behind camera', origTeleports[1] == 4)

-- 5. Sight shield in onUpdate (protects 85 m surround + rescues fadeOut, restores on unload)
traffic[5] = {
  isAi = true, state = 'fadeOut', alpha = 0.2, respawnCount = 0, speed = 20, pos = P(100, 0), focusDist = 250,
  role = { name = 'standard', state = 'none', actionName = 'none' },
  respawn = { activeRadius = 180, finalRadius = 220 },
}
vehState[5] = { active = true, alpha = 0.2, dir = P(1, 0), vel = P(20, 0) }
M.onUpdate(0.05)
check('sight shield protects visible car and rescues fadeOut',
  traffic[5].state == 'active' and traffic[5].respawn.activeRadius >= 450 and vehState[5].alpha == 1)

-- 6. Surgical English UI window renders Sight shield, Far-horizon highway spawns, and Report bridge button
M.toggleWindow()
uiTexts = {}
M.onUpdate(0.05)
local sawShield, sawHorizon, sawReportBtn = false, false, false
for _, t in ipairs(uiTexts) do
  if t:find('Sight shield') then sawShield = true end
  if t:find('Far%-horizon highway spawns') then sawHorizon = true end
  if t:find('Report bridge / road issue') then sawReportBtn = true end
end
check('UI renders Sight shield, Far-horizon highway spawns, and Report bridge / road issue button',
  sawShield and sawHorizon and sawReportBtn)

-- 7. hwTraffic coexistence: yields spawningScan & Ctrl+Alt+B hotkey when hwTraffic is active
package.loaded['hwTraffic/config'] = { get = function() return { enabled = true } end }
package.loaded['hwTraffic/real'] = { taken = true, byVid = { [6] = true }, byTrailer = {} }
traffic[6] = {
  isAi = true, state = 'preRoll', alpha = 0, respawnCount = 0, speed = 25, pos = P(500, 0),
  role = { name = 'standard', state = 'none', actionName = 'none' },
}
vehState[6] = { active = true, alpha = 0, dir = P(1, 0), vel = P(25, 0) }
for _ = 1, 20 do M.onUpdate(0.1) end
local hotkeyBlocked = (M.onReportBridgeHotkey() == false)
check('hwTraffic active yields orphan uncloak and Ctrl+Alt+B hotkey',
  traffic[6].state == 'preRoll' and hotkeyBlocked)
package.loaded['hwTraffic/config'] = nil
package.loaded['hwTraffic/real'] = nil

M.onExtensionUnloaded()
check('onExtensionUnloaded restores shielded respawn radii',
  traffic[5].respawn.activeRadius == 180 and traffic[5].respawn.finalRadius == 220)

print(string.format('%d passed, %d failed', passed, failed))
os.exit(failed == 0 and 0 or 1)
