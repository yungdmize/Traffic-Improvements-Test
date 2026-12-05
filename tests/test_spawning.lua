-- lua tests/test_spawning.lua (from the project folder)
package.path = 'mod/lua/ge/extensions/?.lua;' .. package.path
local SP = require('trafficDriverStyles/spawning')

local passed, failed = 0, 0
local function check(name, ok, info)
  if ok then passed = passed + 1 else failed = failed + 1 print('FAIL ' .. name .. (info and (': ' .. tostring(info)) or '')) end
end
local function P(x, y, z) return { x = x, y = y, z = z or 0 } end

-- Build a highway graph helper (single-sided or double-sided)
local function makeNodes(pts, specs, singleSided)
  local nodes = {}
  for id, p in pairs(pts) do nodes[id] = { pos = P(p[1], p[2], p[3] or 0), radius = p[4] or 4, links = {} } end
  for _, s in ipairs(specs) do
    local a, b, opt = s[1], s[2], s[3] or {}
    local e = {
      inNode = a, outNode = b,
      inPos = opt.omitPos and nil or nodes[a].pos,
      outPos = opt.omitPos and nil or nodes[b].pos,
      inRadius = opt.inRadius or nodes[a].radius,
      outRadius = opt.outRadius or nodes[b].radius,
      oneWay = opt.oneWay == true,
      lanes = opt.lanes,
      speedLimit = opt.speedLimit or 28,
      posted = opt.posted,
    }
    nodes[a].links[b] = e
    if not singleSided then nodes[b].links[a] = e end
  end
  return nodes
end

-- 1. Town-speed bypass (< 20 m/s)
do
  local nodes = makeNodes(
    { n1 = {0,0}, n2 = {300,0}, n3 = {600,0}, n4 = {900,0} },
    { {'n1','n2',{oneWay=true, lanes='++'}}, {'n2','n3',{oneWay=true, lanes='++'}}, {'n3','n4',{oneWay=true, lanes='++'}} }
  )
  check('town-speed bypass: 18 m/s returns nil',
    SP.pickHorizonPose(nodes, 10, 0, 0, 18, 0, nil, nil, false, {}, 0, nil, false) == nil)
  local pose = SP.pickHorizonPose(nodes, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, false)
  check('highway speed (30 m/s): returns ahead rolling pose',
    pose ~= nil and pose.x >= 260 and pose.dx > 0.99 and math.abs(pose.dy) < 0.05, pose and pose.x)
end

-- 2. Forward highway runway >= 200 m and tangent continuity (contDot > 0.5)
do
  -- Ends 100 m past 280 m (at 380 m -> not enough runway past 280 m? Actually from 280 to 380 is 100 m < 200 m!)
  local shortNodes = makeNodes(
    { n1 = {0,0}, n2 = {380,0} },
    { {'n1','n2',{oneWay=true, lanes='++'}} }
  )
  check('ahead runway < 200 m rejected',
    SP.pickHorizonPose(shortNodes, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, false) == nil)

  -- Sharp turn > 60 deg (contDot <= 0.5) at n2 breaks runway
  local sharpNodes = makeNodes(
    { n1 = {0,0}, n2 = {350,0}, n3 = {300,300} },
    { {'n1','n2',{oneWay=true, lanes='++'}}, {'n2','n3',{oneWay=true, lanes='++'}} }
  )
  check('sharp bend (contDot <= 0.5) rejected when runway short',
    SP.pickHorizonPose(sharpNodes, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, false) == nil)

  -- Sinuous highway curve with contDot > 0.5 (~25 deg bends) and single-sided links (map.reset style)
  local sinNodes = makeNodes(
    { n1 = {0,0}, n2 = {200,0}, n3 = {420,90}, n4 = {660,120}, n5 = {920,60} },
    { {'n1','n2',{oneWay=true, lanes='++', omitPos=true}},
      {'n2','n3',{oneWay=true, lanes='++', omitPos=true}},
      {'n3','n4',{oneWay=true, lanes='++', omitPos=true}},
      {'n4','n5',{oneWay=true, lanes='++', omitPos=true}} },
    true
  )
  local sinPose = SP.pickHorizonPose(sinNodes, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, false)
  check('sinuous highway with single-sided links + >= 200 m runway succeeds', sinPose ~= nil and sinPose.dist >= 260)
end

-- 3. Sinuous 2-lane undivided oncoming rolling spawn (>= 220 m oncoming runway, contDot > 0.5)
do
  -- Single-sided links on a 2-lane undivided curved highway (oneWay = false, lanes = '-+')
  local twoWay = makeNodes(
    { n1 = {0,0}, n2 = {220,20}, n3 = {460,80}, n4 = {720,120}, n5 = {980,100} },
    { {'n1','n2',{oneWay=false, lanes='-+'}},
      {'n2','n3',{oneWay=false, lanes='-+'}},
      {'n3','n4',{oneWay=false, lanes='-+'}},
      {'n4','n5',{oneWay=false, lanes='-+'}} },
    true
  )
  local oncPose = SP.pickHorizonPose(twoWay, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, true)
  check('2-lane undivided sinuous oncoming pose found (>= 380 m ahead, >= 220 m oncoming runway)',
    oncPose ~= nil and oncPose.dist >= 380 and oncPose.dx < -0.7, oncPose and (oncPose.dist .. ' dx=' .. oncPose.dx))

  -- If oncoming edge is one-way only, oncoming=true must reject it
  local oneWayOnly = makeNodes(
    { n1 = {0,0}, n2 = {300,0}, n3 = {600,0}, n4 = {900,0} },
    { {'n1','n2',{oneWay=true, lanes='++'}}, {'n2','n3',{oneWay=true, lanes='++'}}, {'n3','n4',{oneWay=true, lanes='++'}} }
  )
  check('oncoming=true rejects one-way highway',
    SP.pickHorizonPose(oneWayOnly, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, true) == nil)

  -- If reverse runway < 220 m (player at x=10, road starts at x=250 -> only 240 m from start, at dist 380 only 380-250=130 m runway? Wait: road from 0 to 900, if start at x=300 and pose at x=450, reverse runway to x=300 is 150 m < 220 m)
  local shortRev = makeNodes(
    { n1 = {0,0}, n2 = {220,0}, n3 = {380,0}, n4 = {550,0} },
    { {'n1','n2',{oneWay=false, lanes='-+'}},
      {'n2','n3',{oneWay=false, lanes='-+', speedLimit=10}}, -- slow town break cuts highway runway!
      {'n3','n4',{oneWay=false, lanes='-+'}} }
  )
  -- At x=400..550 only 170m of highway (< 220m): rejected for oncoming
  check('oncoming=true rejects < 220 m connected oncoming highway runway',
    SP.pickHorizonPose(shortRev, 10, 0, 0, 30, 0, nil, nil, false, {}, 0, nil, true) == nil)
end

-- 4. Corridor fullness & platoon slot
do
  local nodes = makeNodes(
    { n1 = {0,0}, n2 = {300,0}, n3 = {600,0}, n4 = {900,0}, n5 = {1200,0} },
    { {'n1','n2',{oneWay=true, lanes='++'}}, {'n2','n3',{oneWay=true, lanes='++'}},
      {'n3','n4',{oneWay=true, lanes='++'}}, {'n4','n5',{oneWay=true, lanes='++'}} }
  )
  local fourCars = {
    { x = 150, y = -2, vx = 25, vy = 0 },
    { x = 250, y = -2, vx = 25, vy = 0 },
    { x = 350, y = -2, vx = 25, vy = 0 },
    { x = 450, y = -2, vx = 25, vy = 0 },
  }
  check('corridor full (4 same-way cars): returns nil',
    SP.pickHorizonPose(nodes, 10, 0, 0, 30, 0, nil, nil, false, fourCars, 0, nil, false) == nil)
  local slot1 = SP.pickHorizonPose(nodes, 10, 0, 0, 30, 0, nil, nil, false, { { x = 100, y = -2, vx = 25, vy = 0 } }, 1, nil, false)
  check('platoon slot 1 returns valid pose', slot1 ~= nil and slot1.dist >= 260)
end

-- 5. Divided highway oncomingSpot (RHD & LHD)
do
  local xR, yR, dxR, dyR = SP.oncomingSpot(0, 0, 1, 0, { -1000, -1000, 1000, 1000 }, false, function(x, y)
    if math.abs(y - 20) <= 4 then return { dist = 1, dx = -1, dy = 0, oneWay = true } end
    return nil
  end)
  check('oncomingSpot RHD picks left carriageway', xR == 760 and yR == 20 and dxR == -1)
  local xL, yL = SP.oncomingSpot(0, 0, 1, 0, { -1000, -1000, 1000, 1000 }, true, function(x, y)
    if math.abs(y + 20) <= 4 then return { dist = 1, dx = -1, dy = 0, oneWay = true } end
    return nil
  end)
  check('oncomingSpot LHD picks right carriageway', xL == 760 and yL == -20)
end

-- 6. Sight Shield: FOV cone + 85 m surround bubble + 2.5 s camera-glance grace + fadeOut rescue
do
  local tan16x9 = SP.cameraTanHalfH(65, 1920, 1080)
  local tanWide = SP.cameraTanHalfH(75, 3440, 1440)
  check('cameraTanHalfH scales with aspect & FOV', tan16x9 >= SP.SIGHT_FOV_TAN and tanWide > tan16x9)
  -- 85 m surround proximity bubble behind camera
  check('85 m bubble protects car 80 m behind camera', SP.shieldInSight(false, -80, 0, nil, 0, 0, tan16x9) ~= nil)
  check('car 100 m behind camera and not camVisible is unshielded', SP.shieldInSight(false, -100, 0, nil, 0, 0, tan16x9) == nil)
  -- Wide FOV cone protects car on curve
  check('wide FOV cone protects car at 200 m ahead, 240 m side', SP.shieldInSight(false, 200, 240, nil, 200, 240, tanWide) ~= nil)

  -- Stateful sight shield with 2.5 s glance grace & fadeOut rescue
  local state = { shielded = {}, lastInSight = {}, fadeSaves = 0 }
  local alphaSet = nil
  local td = {
    isAi = true, state = 'fadeOut', alpha = 0.3, focusDist = 250, camVisible = false,
    respawn = { activeRadius = 200, finalRadius = 250, staticVisibility = 0 },
  }
  local obj = {
    getActive = function() return true end,
    getPosition = function() return P(150, 0) end,
    setMeshAlpha = function(_, a) alphaSet = a end,
  }
  local data = { [10] = td }
  local getObj = function(id) return id == 10 and obj or nil end
  SP.shieldVisibleTraffic(state, 10.0, nil, P(0, 0), P(1, 0), tan16x9, data, getObj)
  check('sight shield raises activeRadius/finalRadius & rescues fadeOut',
    td.respawn.activeRadius >= 500 and td.respawn.finalRadius >= 500 and td.state == 'active' and td.alpha == 1 and alphaSet == 1 and state.fadeSaves == 1)

  -- Camera looks away for 1.5 s (< 2.5 s grace): still shielded!
  SP.shieldVisibleTraffic(state, 11.5, nil, P(0, 0), P(-1, 0), tan16x9, data, getObj)
  check('sight shield 2.5 s glance grace holds at 1.5 s', td.respawn.activeRadius >= 500 and state.shielded[10] ~= nil)

  -- Camera looks away for 2.6 s (>= 2.5 s grace): restored cleanly!
  SP.shieldVisibleTraffic(state, 12.6, nil, P(0, 0), P(-1, 0), tan16x9, data, getObj)
  check('sight shield restores original radii past 2.5 s grace',
    td.respawn.activeRadius == 200 and td.respawn.finalRadius == 250 and state.shielded[10] == nil)
end

-- 7. Forward runway check before dead-end cut recycling
do
  local nodes = makeNodes(
    { a = {0,0}, b = {100,0}, c = {250,0} },
    { {'a','b',{oneWay=true, lanes='++'}}, {'b','c',{oneWay=true, lanes='++'}} }
  )
  local cuts = { { 80, 10, false, false } }   -- blind-cone adjacent side-street cut
  local eStart = nodes.a.links.b
  check('connected forward runway (>= 120 m) blocks blind-cone cut recycle',
    not SP.shouldRecycleCut(nodes, cuts, nil, P(20, 0), P(1, 0), 25, nil, nil, 28, eStart, true, false, 0, 0))
  -- Without remaining runway (only 50 m left to dead end at x=70)
  local shortNodes = makeNodes({ a = {0,0}, b = {70,0} }, { {'a','b',{oneWay=true, lanes='++'}} })
  local shortCuts = { { 70, 0, false, true } }
  check('genuine dead-end cut with < 120 m runway is recycled',
    SP.shouldRecycleCut(shortNodes, shortCuts, nil, P(20, 0), P(1, 0), 25, nil, nil, 28, shortNodes.a.links.b, true, false, 0, 0))
end

-- 8. Pooled respawn onRefresh() + post-crash follow/chase role scrub before cloakPreRoll
do
  local calls = {}
  local td = {
    isAi = true, state = 'active', respawnCount = 2, respawnSpeed = 12,
    role = {
      name = 'follow', state = 'follow', actionName = 'follow', keepActionOnRefresh = true,
      resetAction = function(r) calls[#calls + 1] = 'resetAction'; r.state = 'none' end,
    },
    onRefresh = function() calls[#calls + 1] = 'onRefresh' end,
    setRole = function(self, name) calls[#calls + 1] = 'setRole:' .. name; self.role.name = name end,
  }
  local obj = {
    setMeshAlpha = function(_, a) calls[#calls + 1] = 'alpha:' .. a end,
    queueLuaCommand = function(_, c) calls[#calls + 1] = 'lua:' .. c end,
  }
  SP.refreshBeforeCloak(5, td, obj, true)
  check('refreshBeforeCloak runs onRefresh + role scrub BEFORE cloakPreRoll',
    td.state == 'preRoll' and td.alpha == 0 and td.role.name == 'standard' and td.role.state == 'none'
    and td.role.actionName == 'none' and td.role.keepActionOnRefresh == false and td.respawnSpeed == nil
    and calls[1] == 'onRefresh' and calls[#calls] == 'alpha:0', table.concat(calls, ' | '))

  -- Also test chase role scrub
  local td2 = { isAi = true, state = 'active', respawnCount = 1, role = { name = 'chase', state = 'chase', actionName = 'chase' } }
  SP.refreshTrafficState(6, td2, obj, false)
  check('refreshTrafficState scrubs post-crash chase role', td2.role.name == 'standard' and td2.role.state == 'none' and td2.role.actionName == 'none')
end

-- 9. uncloakReady & isBadFastCloak
do
  check('uncloakReady accepts settled drivetrain & brakes off', SP.uncloakReady(400, 360, 27, 28, 27.5, 0, 0) == true)
  check('uncloakReady rejects wheel slip / brake / too close',
    not SP.uncloakReady(300, 360, 27, 28, 27.5, 0, 0)
    and not SP.uncloakReady(400, 360, 27, 28, 20, 0, 0)
    and not SP.uncloakReady(400, 360, 27, 28, 27.5, 0.2, 0)
    and not SP.uncloakReady(400, 360, 27, 28, 27.5, 0, 0.2))
  check('isBadFastCloak flags reversing or sideways on fast road',
    SP.isBadFastCloak(-1.5, 2, 0.9, true, 28, false, false) == true
    and SP.isBadFastCloak(1.0, 2, 0.2, true, 28, false, false) == true
    and SP.isBadFastCloak(25, 25, 0.95, true, 28, false, false) == false
    and SP.isBadFastCloak(1.0, 2, 0.2, true, 10, false, false) == false)
end

-- 10. Drive guard & hwTraffic coexistence helpers
do
  check('DRIVE_GUARD_CMD unfreezes and guards Drive without pickGear/wheel spin',
    type(SP.DRIVE_GUARD_CMD) == 'string'
    and SP.DRIVE_GUARD_CMD:find('setFreeze', 1, true) ~= nil
    and SP.DRIVE_GUARD_CMD:find('grb_mde', 1, true) ~= nil
    and not SP.DRIVE_GUARD_CMD:find('pickGear', 1, true)
    and not SP.DRIVE_GUARD_CMD:find('angularVelocity', 1, true))

  package.loaded['hwTraffic/config'] = { get = function() return { enabled = true } end }
  package.loaded['hwTraffic/real'] = { taken = true, byVid = { [42] = true }, byTrailer = {} }
  check('hwTrafficActive & hwTrafficOwns detect taken hwTraffic vehicles',
    SP.hwTrafficActive() == true and SP.hwTrafficOwns(42) == true and SP.hwTrafficOwns(99) == false)

  local shState = { shielded = {}, lastInSight = {} }
  local ownedObj = {
    getPosition = function() return P(10, 50, 0) end,
    getVelocity = function() return P(0, 25, 0) end,
    setMeshAlpha = function() end,
  }
  local ownedEntry = {
    id = 42, isAi = true, state = 'fadeOut', alpha = 0.2,
    pos = P(10, 50, 0),
    respawn = { active = true, finalRadius = 150, radius = 150 },
    playerDist = 50,
  }
  SP.shieldVisibleTraffic(shState, 50, nil, P(0, 0, 0), P(0, 1, 0), 1.0, { [42] = ownedEntry },
    function(id) return id == 42 and ownedObj or nil end)
  check('shieldVisibleTraffic skips vehicles owned by hwTraffic',
    ownedEntry.state == 'fadeOut' and shState.shielded[42] == nil)

  package.loaded['hwTraffic/config'] = nil
  package.loaded['hwTraffic/real'] = nil
end

print(string.format('%d passed, %d failed', passed, failed))
os.exit(failed == 0 and 0 or 1)
