-- Traffic Driver Styles: far-horizon highway spawning, camera-cone sight shield, forward-runway cut guard,
-- pooled respawn refresh/role scrub, and orphan-cloak recovery (the pure + GE helper part).
local SP = {}

-- Far-horizon spawning & runway thresholds
SP.GUARD_M = 40
SP.AHEAD_MS = 20               -- (45 mph / 72 km/h: town-speed bypass below this so local streets are not over-recycled)
SP.AHEAD_M = { 420, 760 }
SP.UNCLOAK_MIN_M = 360
SP.HORIZON_RUNWAY_MIN_M = 200  -- connected forward highway runway required past a horizon spawn pose
SP.ONCOMING_RUNWAY_MIN_M = 220 -- connected oncoming highway runway required on undivided 2-lane highways
SP.CONT_DOT_MIN = 0.5          -- local road tangent continuity threshold
SP.AHEAD_FULL = 4              -- same-way cars already ahead: do not add another in front
SP.CLEAR_GAP_M = 150           -- open gap between an existing car and a newly placed platoon
SP.PLATOON_GAP_M = 34          -- spacing of a second car placed behind the lead of a platoon
SP.CLOAK_MAX_S = 1.2           -- pre-roll settle budget; still cloaked after this, recycle behind the camera
SP.ORPHAN_GRACE_S = 0.5        -- extra wait before healing an orphaned preRoll vehicle

-- Fast-road / junction / spawn-conflict guards
SP.HIGHWAY_CLEAR_MS = 18       -- road speed limit (m/s, ~40 mph) counting as a fast road
SP.HIGHWAY_JUNC_M = 55
SP.LAUNCH_JUNCTION_M = 20
SP.LAUNCH_ALIGN = 0.94         -- (cos 20 degrees)
SP.LAUNCH_MIN_MS = 8
SP.LAUNCH_SHARE = 0.9
SP.LAUNCH_HEADWAY_S = 1.8
SP.LAUNCH_LANE_M = 3.6
SP.SPAWN_CONFLICT_M = 55
SP.CONFLICT_CACHE_S = 0.2

-- Divided-highway oncoming fallback spot search
SP.ONCOMING_M = { 760, 680, 600, 520, 450, 380, 320 }
SP.ONCOMING_SIDE_M = { 14, 20, 26, 34, 44, 56 }
SP.ONCOMING_ON_M = 6

-- Dead-end cut & halo guards (for BeamNG.Earth streamed graphs)
SP.FAST_HALO_MS = 13.4
SP.HALO_RUNWAY_MIN_M = 180
SP.CUT_M = 95
SP.CUT_S = 4
SP.CUT_FRESH_M = 140
SP.CUT_DECEL = 2.5
SP.CUT_STOP_M = 30
SP.CUT_NEAR_M = 30
SP.CUT_NEAR_MS = 2.5
SP.CUT_TURN_COS = 0.5
SP.FOLLOW_MS = 8
SP.FOLLOW_DOT = 0.7
SP.FOLLOW_FASTER_MS = 2.0
SP.FOLLOW_SLOWER_SHARE = 0.55

-- Camera-cone sight shield
SP.SIGHT_SHIELD_MIN_M = 450
SP.SIGHT_GRACE_S = 2.5         -- brief camera-glance grace so cars don't vanish when looking away momentarily
SP.SIGHT_CLOSE_M = 85          -- surround proximity bubble (mirrors / side windows / bumper)
SP.SIGHT_FOV_TAN = 1.15        -- minimum horizontal FOV half-tangent

-- Pure: point inside box { x0, y0, x1, y1 } shrunk by m (no box: anywhere).
function SP.inside(b, x, y, m)
  return not b or (x >= b[1] + m and x <= b[3] - m and y >= b[2] + m and y <= b[4] - m)
end

-- Pure: read edge endpoints + unit tangent (in -> out) + length from either edge.inPos/outPos or nodes[in/out].pos.
function SP.edgeGeom(e, nodes)
  if type(e) ~= 'table' then return nil end
  local inPos = e.inPos
  local outPos = e.outPos
  if (not inPos or not outPos) and type(nodes) == 'table' then
    local ni = e.inNode and nodes[e.inNode]
    local no = e.outNode and nodes[e.outNode]
    inPos = inPos or (ni and ni.pos)
    outPos = outPos or (no and no.pos)
  end
  if type(inPos) ~= 'table' or type(outPos) ~= 'table' then return nil end
  local ix, iy, iz = inPos.x, inPos.y, inPos.z or 0
  local ox, oy, oz = outPos.x, outPos.y, outPos.z or 0
  if not (type(ix) == 'number' and type(iy) == 'number' and type(ox) == 'number' and type(oy) == 'number') then
    return nil
  end
  local ex, ey = ox - ix, oy - iy
  local el = math.sqrt(ex * ex + ey * ey)
  if el < 0.1 then return nil end
  return ix, iy, iz, ox, oy, oz, ex / el, ey / el, el
end

-- Pure: build a node -> { [otherId] = edge } lookup covering both single-sided (map.reset) and double-sided links.
function SP.incidentLinks(nodes)
  local adj = {}
  if type(nodes) ~= 'table' then return adj end
  for id, nd in pairs(nodes) do
    if type(nd) == 'table' and type(nd.links) == 'table' then
      local row = adj[id]
      if not row then row = {}; adj[id] = row end
      for other, e in pairs(nd.links) do
        row[other] = e
        if type(nodes[other]) == 'table' then
          local orow = adj[other]
          if not orow then orow = {}; adj[other] = orow end
          if orow[id] == nil then orow[id] = e end
        end
      end
    end
  end
  return adj
end

local function highwayEdge(e)
  if type(e) ~= 'table' then return false end
  return (tonumber(e.speedLimit) or 0) >= 18 or (tonumber(e.posted) or 0) >= 18 or e.oneWay == true
end

local function sameWayCount(lanes, along)
  if type(lanes) ~= 'string' then return 0 end
  local want = along and '+' or '-'
  local n = 0
  for i = 1, #lanes do if lanes:sub(i, i) == want then n = n + 1 end end
  return n
end
SP.sameWayCount = sameWayCount

local function travelRankOf(n)
  if n >= 3 then return 2 end
  return 1
end

local function effectiveLanes(e, radius, leftHand)
  if type(e.lanes) == 'string' and e.lanes ~= '' then return e.lanes end
  if not radius or radius <= 2 then return nil end
  if e.oneWay then
    local n = math.max(1, math.min(4, math.floor(2 * radius / 3.5 + 0.5)))
    return string.rep('+', n)
  end
  if radius >= 6 then return leftHand and '++--' or '--++' end
  if radius >= 2.75 then return leftHand and '+-' or '-+' end
  return nil
end

local function forwardReach(px, py, ux, uy, b, margin)
  if not b then return math.huge end
  margin = margin or 0
  local reach = math.huge
  if ux > 1e-6 then reach = math.min(reach, (b[3] - margin - px) / ux)
  elseif ux < -1e-6 then reach = math.min(reach, (b[1] + margin - px) / ux) end
  if uy > 1e-6 then reach = math.min(reach, (b[4] - margin - py) / uy)
  elseif uy < -1e-6 then reach = math.min(reach, (b[2] + margin - py) / uy) end
  if reach ~= reach or reach < 0 then return 0 end
  return reach
end

-- Pure: how far ahead a fast player can place a car. nil when the player is slow (< AHEAD_MS, town-speed bypass)
-- or the block / collision mesh has under 280 m of room.
function SP.horizonDistance(playerMps, carMps, boxReachM, collideReachM)
  playerMps = tonumber(playerMps)
  if not playerMps or playerMps < SP.AHEAD_MS then return nil end
  local reach = math.min(boxReachM or math.huge, collideReachM or math.huge)
  if reach < 280 then return nil end
  local other = tonumber(carMps) or (playerMps * 0.85)
  local closing = math.max(0, playerMps - other)
  local want = math.max(SP.AHEAD_M[1], math.min(SP.AHEAD_M[2], SP.AHEAD_M[1] + closing * 14.0))
  return math.min(want, reach)
end

-- Pure: lateral offset (m, +right of the in->out centreline) of travel lane `laneRank` (1 = outer lane).
-- `leftHand` is true in left-hand traffic (rules.rightHandDrive == true).
function SP.laneCenter(radius, lanes, along, laneRank, leftHand)
  radius = tonumber(radius)
  laneRank = tonumber(laneRank) or 1
  if laneRank ~= laneRank then return nil end
  laneRank = math.floor(laneRank)
  if not radius or radius <= 0 or type(lanes) ~= 'string' or #lanes < 1 or laneRank < 1 then return nil end
  local alongWay = along ~= false
  local want = alongWay and '+' or '-'
  local idxs = {}
  for i = 1, #lanes do
    if lanes:sub(i, i) == want then idxs[#idxs + 1] = i end
  end
  local n = #idxs
  if n < 1 then return nil end
  local keepLeft = leftHand == true
  local outerIsRightmost = (not keepLeft and alongWay) or (keepLeft and not alongWay)
  local order = {}
  if outerIsRightmost then
    for i = n, 1, -1 do order[#order + 1] = idxs[i] end
  else
    for i = 1, n do order[#order + 1] = idxs[i] end
  end
  local laneIndex = order[math.min(laneRank, n)]
  local w = 2 * radius / #lanes
  return -radius + (laneIndex - 0.5) * w
end

-- Pure: snap lateral offset `lat` (+ right of in->out centreline) onto the nearest legal lane centre.
function SP.snapLaneOffset(lat, radius, lanes, along)
  radius = tonumber(radius)
  if not lat or not radius or radius <= 0 or type(lanes) ~= 'string' or #lanes < 1 then return lat end
  local n = #lanes
  local w = 2 * radius / n
  local want = along and '+' or '-'
  local best, bestD = nil, math.huge
  for i = 1, n do
    if lanes:sub(i, i) == want then
      local c = -radius + (i - 0.5) * w
      local d = math.abs(lat - c)
      if d < bestD then best, bestD = c, d end
    end
  end
  return best or lat
end

local function sampleXYZ(s)
  if type(s) ~= 'table' then return nil end
  local x = s.x or s[1]
  local y = s.y or s[2]
  local z = s.z or s[3] or 0
  if not (type(x) == 'number' and type(y) == 'number') then return nil end
  return x, y, z
end

-- Pure: true when the corridor bends >= 12 deg before 75% of its length, or an intermediate sample crests 2.2 m
-- above the line of sight from the player to the spot.
function SP.isOccludedSpot(samples, playerX, playerY, playerZ, dirX, dirY)
  if type(samples) ~= 'table' or #samples < 2 then return false end
  playerX, playerY = tonumber(playerX), tonumber(playerY)
  playerZ = tonumber(playerZ) or 0
  dirX, dirY = tonumber(dirX) or 0, tonumber(dirY) or 0
  local dl = math.sqrt(dirX * dirX + dirY * dirY)
  if not playerX or not playerY or dl < 1e-6 then return false end
  dirX, dirY = dirX / dl, dirY / dl
  local sx, sy, sz = sampleXYZ(samples[#samples])
  if not sx then return false end
  local cum = { 0 }
  local total = 0
  for i = 2, #samples do
    local x1, y1 = sampleXYZ(samples[i - 1])
    local x2, y2 = sampleXYZ(samples[i])
    if not (x1 and x2) then return false end
    total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    cum[i] = total
  end
  local limit = total * 0.75
  for i = 2, #samples do
    if cum[i - 1] < limit then
      local x1, y1 = sampleXYZ(samples[i - 1])
      local x2, y2 = sampleXYZ(samples[i])
      local seg = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
      if seg > 1 then
        local dot = (x2 - x1) / seg * dirX + (y2 - y1) / seg * dirY
        if dot <= 0.978 then return true end
      end
    end
  end
  local chord2 = (sx - playerX) ^ 2 + (sy - playerY) ^ 2
  if chord2 < 1 then return false end
  for i = 2, #samples - 1 do
    local x, y, z = sampleXYZ(samples[i])
    local t = ((x - playerX) * (sx - playerX) + (y - playerY) * (sy - playerY)) / chord2
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local chordZ = (playerZ + 1.2) + t * ((sz + 1.0) - (playerZ + 1.2))
    if z >= chordZ + 2.2 then return true end
  end
  return false
end

-- Pure: same-way cars strictly ahead of (px, py) out to maxAheadM and within halfBandM to the side.
function SP.aheadCorridorState(cars, px, py, ux, uy, maxAheadM, halfBandM)
  px, py = tonumber(px), tonumber(py)
  ux, uy = tonumber(ux) or 0, tonumber(uy) or 0
  local ul = math.sqrt(ux * ux + uy * uy)
  if not px or not py or ul < 1e-6 then return 0, nil, nil end
  ux, uy = ux / ul, uy / ul
  maxAheadM = tonumber(maxAheadM) or 600
  halfBandM = tonumber(halfBandM) or 40
  local count, minA, maxA = 0, nil, nil
  for _, c in ipairs(cars or {}) do
    if type(c) == 'table' and tonumber(c.x) and tonumber(c.y) then
      local dx, dy = c.x - px, c.y - py
      local ahead = dx * ux + dy * uy
      local side = math.abs(-dx * uy + dy * ux)
      local same = true
      local vx, vy = tonumber(c.vx), tonumber(c.vy)
      if vx and vy then
        local sp = math.sqrt(vx * vx + vy * vy)
        same = sp > 1.5 and (vx * ux + vy * uy) / sp > 0.5
      elseif tonumber(c.dx) and tonumber(c.dy) then
        same = c.dx * ux + c.dy * uy > 0.5
      end
      if same and ahead > 0 and ahead <= maxAheadM and side <= halfBandM then
        count = count + 1
        minA = minA and math.min(minA, ahead) or ahead
        maxA = maxA and math.max(maxA, ahead) or ahead
      end
    end
  end
  return count, minA, maxA
end

-- Pure: dead-end cut helpers.
function SP.stopReach(sp)
  return (sp or 0) ^ 2 / (2 * SP.CUT_DECEL) + SP.CUT_STOP_M
end

function SP.cutReach(sp, fresh, lag)
  return math.max(fresh and SP.CUT_FRESH_M or math.max(SP.CUT_M, (sp or 0) * SP.CUT_S), SP.stopReach(sp)) + (lag or 0) * (sp or 0)
end

function SP.nearCut(px, py, list, m, hardOnly)
  for _, c in ipairs(list or {}) do
    if not (hardOnly and c[3] == true) then
      if (c[1] - px) ^ 2 + (c[2] - py) ^ 2 <= m * m then return true end
    end
  end
  return false
end

function SP.headingToCut(px, py, dx, dy, list, reach, hardOnly, fastOnly)
  for _, c in ipairs(list or {}) do
    if not (hardOnly and c[3] == true) and not (fastOnly and c[4] == false) then
      local vx, vy = c[1] - px, c[2] - py
      local d = math.sqrt(vx * vx + vy * vy)
      if d <= reach and (d < 1 or (vx * dx + vy * dy) >= 0.7071 * d) then return true end
    end
  end
  return false
end

function SP.cutStopped(sp, fwd, roadDot, oneWay, facingCut)
  local turned = roadDot ~= nil
    and (math.abs(roadDot) < SP.CUT_TURN_COS or (oneWay and roadDot < -SP.CUT_TURN_COS)) or false
  if sp < SP.CUT_NEAR_MS then
    return facingCut or turned
  end
  return fwd < 0 or turned
end

function SP.followsPlayer(p, dir, pp, pu, car_sp)
  if not (p and dir and pp and pu) then return false end
  local ps = math.sqrt(pu.x * pu.x + pu.y * pu.y)
  local dl = math.sqrt(dir.x * dir.x + dir.y * dir.y)
  if ps < SP.FOLLOW_MS or dl < 1e-6 then return false end
  if car_sp and (car_sp > ps + SP.FOLLOW_FASTER_MS or car_sp < ps * SP.FOLLOW_SLOWER_SHARE) then return false end
  local ux, uy = pu.x / ps, pu.y / ps
  if (dir.x * ux + dir.y * uy) / dl < SP.FOLLOW_DOT then return false end
  return (p.x - pp.x) * ux + (p.y - pp.y) * uy > 0
end

function SP.skipFastHaloCut(roadLimit, carSpeed, b, x, y, fastHaloM)
  if (fastHaloM or 0) <= 0 then return false end
  if (tonumber(roadLimit) or 0) < SP.FAST_HALO_MS or (tonumber(carSpeed) or 0) < 8.0 then return false end
  return SP.inside(b, x, y, SP.GUARD_M + 25)
end

-- Pure: true when at least `minRunwayM` of connected highway edges continue from `(cx, cy)` on
-- `startEdge` along `alongOut` with local tangent continuity `contDot > 0.5` and no hard dead-end cut within 180 m.
function SP.hasHighwayRunway(nodes, startEdge, cx, cy, alongOut, minRunwayM, cutsList, adj)
  minRunwayM = tonumber(minRunwayM) or SP.HORIZON_RUNWAY_MIN_M
  if minRunwayM <= 0 then return true end
  if type(nodes) ~= 'table' or type(startEdge) ~= 'table' then return false end
  if startEdge.oneWay and not alongOut then return false end
  if type(startEdge.lanes) == 'string' and startEdge.lanes ~= '' and sameWayCount(startEdge.lanes, alongOut) < 1 then
    return false
  end
  local ix, iy, _iz, ox, oy, _oz, ex, ey = SP.edgeGeom(startEdge, nodes)
  if not ix then return false end
  local destx, desty, curHx, curHy, destName
  if alongOut then
    destx, desty, curHx, curHy, destName = ox, oy, ex, ey, startEdge.outNode
  else
    destx, desty, curHx, curHy, destName = ix, iy, -ex, -ey, startEdge.inNode
  end
  local cutCheckM = math.min(180, minRunwayM)
  if type(cutsList) == 'table' and SP.headingToCut(cx, cy, curHx, curHy, cutsList, cutCheckM, true) then
    return false
  end
  local acc = math.sqrt((destx - cx) ^ 2 + (desty - cy) ^ 2)
  if acc >= minRunwayM then return true end
  adj = adj or SP.incidentLinks(nodes)
  local visited = { [startEdge] = true }
  local curX, curY = destx, desty
  local steps = 0
  while destName and acc < minRunwayM and steps < 24 do
    steps = steps + 1
    local links = adj[destName] or (nodes[destName] and nodes[destName].links)
    if type(links) ~= 'table' then break end
    local bestE, bestDot, bestLen, bestNx, bestNy, bestHx, bestHy, bestDest = nil, SP.CONT_DOT_MIN, 0, 0, 0, 0, 0, nil
    for otherId, e2 in pairs(links) do
      if not visited[e2] and highwayEdge(e2) then
        local nix, niy, _niz, nox, noy, _noz, nex, ney, nel = SP.edgeGeom(e2, nodes)
        if nix then
          local toward2 = (e2.inNode and e2.inNode == destName) or (not e2.inNode and otherId ~= destName)
          if not (e2.oneWay and not toward2)
              and (type(e2.lanes) ~= 'string' or e2.lanes == '' or sameWayCount(e2.lanes, toward2) >= 1) then
            local hx2, hy2 = nex, ney
            if not toward2 then hx2, hy2 = -nex, -ney end
            local cdot = hx2 * curHx + hy2 * curHy
            if cdot > bestDot and not (type(cutsList) == 'table'
                and SP.headingToCut(curX, curY, hx2, hy2, cutsList, cutCheckM, true)) then
              bestE, bestDot, bestLen = e2, cdot, nel
              bestHx, bestHy = hx2, hy2
              if toward2 then
                bestNx, bestNy, bestDest = nox, noy, e2.outNode or otherId
              else
                bestNx, bestNy, bestDest = nix, niy, e2.inNode or otherId
              end
            end
          end
        end
      end
    end
    if not bestE then break end
    visited[bestE] = true
    acc = acc + bestLen
    curX, curY, curHx, curHy, destName = bestNx, bestNy, bestHx, bestHy, bestDest
  end
  return acc >= minRunwayM
end

-- Pure: true when at least `minRunwayM` of connected drivable edges (any road class) continue forward from `(cx, cy)`
-- along `startEdge` in direction `alongOut`. Prevents blind-cone cuts on adjacent side-streets from yanking a flowing car.
function SP.hasForwardRunway(nodes, startEdge, cx, cy, alongOut, minRunwayM, adj)
  minRunwayM = tonumber(minRunwayM) or 120
  if minRunwayM <= 0 then return true end
  if type(nodes) ~= 'table' or type(startEdge) ~= 'table' then return false end
  if startEdge.oneWay and not alongOut then return false end
  if type(startEdge.lanes) == 'string' and startEdge.lanes ~= '' and sameWayCount(startEdge.lanes, alongOut) < 1 then
    return false
  end
  local ix, iy, _iz, ox, oy, _oz, ex, ey = SP.edgeGeom(startEdge, nodes)
  if not ix then return false end
  local destx, desty, curHx, curHy, destName
  if alongOut then
    destx, desty, curHx, curHy, destName = ox, oy, ex, ey, startEdge.outNode
  else
    destx, desty, curHx, curHy, destName = ix, iy, -ex, -ey, startEdge.inNode
  end
  local acc = math.sqrt((destx - cx) ^ 2 + (desty - cy) ^ 2)
  if acc >= minRunwayM then return true end
  adj = adj or SP.incidentLinks(nodes)
  local visited = { [startEdge] = true }
  local steps = 0
  while destName and acc < minRunwayM and steps < 24 do
    steps = steps + 1
    local links = adj[destName] or (nodes[destName] and nodes[destName].links)
    if type(links) ~= 'table' then break end
    local bestE, bestDot, bestLen, bestHx, bestHy, bestDest = nil, 0.35, 0, 0, 0, nil
    for otherId, e2 in pairs(links) do
      if not visited[e2] then
        local nix, niy, _niz, _nox, _noy, _noz, nex, ney, nel = SP.edgeGeom(e2, nodes)
        if nix then
          local toward2 = (e2.inNode and e2.inNode == destName) or (not e2.inNode and otherId ~= destName)
          if not (e2.oneWay and not toward2)
              and (type(e2.lanes) ~= 'string' or e2.lanes == '' or sameWayCount(e2.lanes, toward2) >= 1) then
            local hx2, hy2 = nex, ney
            if not toward2 then hx2, hy2 = -nex, -ney end
            local cdot = hx2 * curHx + hy2 * curHy
            if cdot > bestDot then
              bestE, bestDot, bestLen = e2, cdot, nel
              bestHx, bestHy = hx2, hy2
              bestDest = toward2 and (e2.outNode or otherId) or (e2.inNode or otherId)
            end
          end
        end
      end
    end
    if not bestE then break end
    visited[bestE] = true
    acc = acc + bestLen
    curHx, curHy, destName = bestHx, bestHy, bestDest
  end
  return acc >= minRunwayM
end

-- Pure: decide whether a car heading toward a dead-end cut should be recycled, after checking player-following,
-- fast-halo bypass, and connected forward runway.
function SP.shouldRecycleCut(nodes, cutsList, b, p, dir, sp, pp, pu, roadLimit, startEdge, alongOut, fresh, lag, fastHaloM)
  if not (p and dir and type(cutsList) == 'table' and #cutsList > 0) then return false end
  local dl = math.sqrt(dir.x * dir.x + dir.y * dir.y)
  if dl <= 1e-6 then return false end
  local dx, dy = dir.x / dl, dir.y / dl
  local reach = SP.cutReach(sp, fresh, lag)
  if not SP.headingToCut(p.x, p.y, dx, dy, cutsList, reach) then return false end
  if pp and pu and SP.followsPlayer(p, dir, pp, pu, sp) then return false end
  if (fastHaloM or 0) > 0 and (sp or 0) >= 8.0 and SP.skipFastHaloCut(roadLimit or 0, sp, b, p.x, p.y, fastHaloM) then
    if not SP.headingToCut(p.x, p.y, dx, dy, cutsList, reach, true, true) then return false end
  end
  if startEdge and SP.inside(b, p.x, p.y, SP.GUARD_M + 10)
      and SP.hasForwardRunway(nodes, startEdge, p.x, p.y, alongOut, math.max(120, SP.stopReach(sp))) then
    return false
  end
  return true
end

-- Pure: pick a lane-centred pose on the highway ahead of the player (or oncoming on an undivided 2-lane highway
-- when `oncoming` is true), requiring verified connected runway (`>= 200 m` ahead / `>= 220 m` oncoming) and local
-- road tangent continuity (`contDot > 0.5`). Returns nil at town speeds (`< AHEAD_MS`), when corridor is full,
-- when block/collision reach is too short, or when no valid spot exists.
function SP.pickHorizonPose(nodes, px, py, pz, vx, vy, b, collideReachM, leftHand, existingCars, platoonSlot, cutsList, oncoming)
  if type(nodes) ~= 'table' then return nil end
  px, py = tonumber(px), tonumber(py)
  pz = tonumber(pz) or 0
  vx, vy = tonumber(vx) or 0, tonumber(vy) or 0
  if not px or not py then return nil end
  local playerMps = math.sqrt(vx * vx + vy * vy)
  if playerMps < SP.AHEAD_MS then return nil end
  local ux, uy = vx / playerMps, vy / playerMps
  local boxReach = forwardReach(px, py, ux, uy, b, SP.GUARD_M + 25)
  collideReachM = tonumber(collideReachM)
  local target = SP.horizonDistance(playerMps, nil, boxReach, collideReachM)
  if not target then return nil end
  local isOncoming = oncoming == true
  local minRawDist = isOncoming and 380 or 260
  local minWalkDist = isOncoming and 380 or 280
  local searchMax = math.min(boxReach, collideReachM or math.huge)
  if searchMax < minWalkDist then return nil end
  local cars = existingCars or {}
  if not isOncoming then
    local count = SP.aheadCorridorState(cars, px, py, ux, uy, math.max(600, SP.AHEAD_M[2] + 90), 40)
    if count >= SP.AHEAD_FULL then return nil end
  else
    local oncCount = 0
    local maxCorr = math.max(600, SP.AHEAD_M[2] + 90)
    for _, c in ipairs(cars) do
      if type(c) == 'table' and tonumber(c.x) and tonumber(c.y) then
        local dxC, dyC = c.x - px, c.y - py
        local aheadC = dxC * ux + dyC * uy
        local sideC = math.abs(-dxC * uy + dyC * ux)
        local vxC, vyC = tonumber(c.vx), tonumber(c.vy)
        if aheadC > 0 and aheadC <= maxCorr and sideC <= 40 and vxC and vyC then
          local spC = math.sqrt(vxC * vxC + vyC * vyC)
          if spC > 1.5 and (vxC * ux + vyC * uy) / spC < -0.5 then oncCount = oncCount + 1 end
        end
      end
    end
    if oncCount >= SP.AHEAD_FULL then return nil end
  end
  local slot = isOncoming and 0 or (tonumber(platoonSlot) or 0)
  if slot < 0 then slot = 0 end

  local adj = SP.incidentLinks(nodes)

  local bad = {}
  for id, nd in pairs(nodes) do
    if type(nd) == 'table' and nd.pos and type(adj[id]) == 'table' then
      local nLinks, highwayOnly, unique = 0, true, {}
      for _, e in pairs(adj[id]) do
        if not unique[e] then
          unique[e] = true
          nLinks = nLinks + 1
          if not ((tonumber(e.speedLimit) or 0) >= 18 and e.oneWay == true) then highwayOnly = false end
        end
      end
      if nLinks >= 3 and not highwayOnly then
        bad[#bad + 1] = { x = nd.pos.x, y = nd.pos.y }
      end
    end
  end

  local seen, start, startD = {}, nil, 30 * 30
  for _, nd in pairs(nodes) do
    if type(nd) == 'table' and type(nd.links) == 'table' then
      for _, e in pairs(nd.links) do
        if not seen[e] and highwayEdge(e) then
          seen[e] = true
          local ix, iy, iz, ox, oy, oz, ex, ey, el = SP.edgeGeom(e, nodes)
          if ix then
            local t = math.max(0, math.min(1, ((px - ix) * ex + (py - iy) * ey) / el))
            local qx = ix + ex * el * t
            local qy = iy + ey * el * t
            local qz = iz + (oz - iz) * t
            local d2 = (px - qx) ^ 2 + (py - qy) ^ 2
            local dot = ex * ux + ey * uy
            local towardOut = dot >= 0
            if not towardOut then dot = -dot end
            if not (e.oneWay and not towardOut) and dot > 0.7 and d2 < startD then
              startD = d2
              start = { e = e, x = qx, y = qy, z = qz, towardOut = towardOut }
            end
          end
        end
      end
    end
  end
  if not start then return nil end

  local poly = { { x = start.x, y = start.y, z = start.z, dist = 0 } }
  local line = {}
  local raw = {}

  local function surfaceBelow(x, y, z)
    local beObj = rawget(_G, 'be')
    if not (beObj and type(beObj.getSurfaceHeightBelow) == 'function' and type(vec3) == 'function') then return nil end
    local ok, h = pcall(beObj.getSurfaceHeightBelow, beObj, vec3(x, y, z + 2.0))
    h = ok and tonumber(h) or nil
    if h and h == h and h > -1e5 and h < 1e5 then return h end
    return nil
  end

  local function terrainAt(e, t, x, y, z, dist)
    local a, bnode = nodes[e.inNode], nodes[e.outNode]
    local za = a and tonumber(a.terrainZ or a.groundZ)
    local zb = bnode and tonumber(bnode.terrainZ or bnode.groundZ)
    if not za and not zb then
      if collideReachM and dist > collideReachM - 25 then return surfaceBelow(x, y, z) end
      return nil
    end
    za, zb = za or zb, zb or za
    return za + (zb - za) * t
  end

  local function edgeRadius(e, t)
    local ir = tonumber(e.inRadius)
    local orad = tonumber(e.outRadius) or ir
    if ir and ir > 0.5 then return ir + (orad - ir) * t end
    local na, nb = nodes[e.inNode], nodes[e.outNode]
    local ra = na and tonumber(na.radius)
    local rb = nb and tonumber(nb.radius) or ra
    if ra and ra > 0.5 then return ra + (rb - ra) * t end
    return 0
  end

  local function pushRaw(cx, cy, cz, dist, iox, ioy, alongOut, e, onRamp, extra)
    if dist < minRawDist or dist > searchMax then return nil end
    if (cx - px) * ux + (cy - py) * uy < 180 then return nil end
    if isOncoming and (e.oneWay ~= false or onRamp) then return nil end
    local ix, iy, _iz, _ox, _oy, _oz, ex, ey, el = SP.edgeGeom(e, nodes)
    if not ix then return nil end
    local t = math.max(0, math.min(1, ((cx - ix) * ex + (cy - iy) * ey) / el))
    local radius = edgeRadius(e, t)
    if radius <= 0.5 then return nil end
    local lanes = effectiveLanes(e, radius, leftHand)
    if type(lanes) ~= 'string' then return nil end
    local carAlong = alongOut and true or false
    if isOncoming then carAlong = not carAlong end
    local nLanes = sameWayCount(lanes, carAlong)
    if nLanes < 1 then return nil end
    local needRunway = isOncoming and SP.ONCOMING_RUNWAY_MIN_M or SP.HORIZON_RUNWAY_MIN_M
    if not SP.hasHighwayRunway(nodes, e, cx, cy, carAlong, needRunway, cutsList, adj) then return nil end
    local samples = {}
    for i = 1, #poly do
      if poly[i].dist <= dist + 0.5 then samples[#samples + 1] = poly[i] end
    end
    samples[#samples + 1] = extra or { x = cx, y = cy, z = cz, dist = dist }
    local hx, hy = iox, ioy
    if not carAlong then hx, hy = -iox, -ioy end
    raw[#raw + 1] = {
      cx = cx, cy = cy, cz = cz, dist = dist, iox = iox, ioy = ioy, hx = hx, hy = hy,
      alongOut = carAlong, lanes = lanes, radius = radius, nLanes = nLanes,
      travelRank = travelRankOf(nLanes), onRamp = onRamp and true or false,
      occluded = SP.isOccludedSpot(samples, px, py, pz, ux, uy),
      terrainZ = terrainAt(e, t, cx, cy, cz, dist),
    }
    return raw[#raw]
  end

  local edge, towardOut = start.e, start.towardOut
  local cx, cy, cz = start.x, start.y, start.z
  local travelled, guard, visited = 0, 0, {}
  while edge and travelled < searchMax + 5 and guard < 48 do
    guard = guard + 1
    visited[edge] = true
    local ix, iy, iz, ox, oy, oz, ex, ey = SP.edgeGeom(edge, nodes)
    if not ix then break end
    local destx, desty, destz, dirx, diry
    if towardOut then
      destx, desty, destz, dirx, diry = ox, oy, oz, ex, ey
    else
      destx, desty, destz, dirx, diry = ix, iy, iz, -ex, -ey
    end
    local remain = math.sqrt((destx - cx) ^ 2 + (desty - cy) ^ 2)
    local base = travelled
    local walked = 0
    while walked + 0.05 < remain and base + walked < searchMax + 20 do
      local step = math.min(20, remain - walked)
      walked = walked + step
      local u = walked / math.max(remain, 0.001)
      local x = cx + (destx - cx) * u
      local y = cy + (desty - cy) * u
      local z = cz + (destz - cz) * u
      local dist = base + walked
      poly[#poly + 1] = { x = x, y = y, z = z, dist = dist }
      line[#line + 1] = {
        x = x, y = y, z = z, dist = dist, iox = ex, ioy = ey, alongOut = towardOut, e = edge,
      }
      if dist >= minWalkDist and dist <= searchMax then
        pushRaw(x, y, z, dist, ex, ey, towardOut, edge, false)
      end
    end
    travelled = base + remain
    local destName = towardOut and edge.outNode or edge.inNode
    local links = destName and adj[destName]
    if not isOncoming and type(links) == 'table' and travelled >= 260 and travelled <= searchMax + 40 then
      for _, e2 in pairs(links) do
        if e2 ~= edge and highwayEdge(e2) and e2.outNode == destName then
          local rix, riy, riz, rox, roy, roz, rex, rey, rel = SP.edgeGeom(e2, nodes)
          if rix and rel > 18 then
            local back = math.min(30, rel * 0.45)
            local x = rox - rex * back
            local y = roy - rey * back
            local z = roz - (roz - riz) * (back / rel)
            pushRaw(x, y, z, travelled - back, rex, rey, true, e2, true, { x = x, y = y, z = z })
          end
        end
      end
    end
    local curR2 = (destx - px) ^ 2 + (desty - py) ^ 2
    local nextE, nextDot, nextToward = nil, SP.CONT_DOT_MIN, true
    if type(links) == 'table' then
      for otherId, e2 in pairs(links) do
        if e2 ~= edge and not visited[e2] and highwayEdge(e2) then
          local nix, niy, _niz, nox, noy, _noz, nex, ney = SP.edgeGeom(e2, nodes)
          if nix then
            local toward = (e2.inNode and e2.inNode == destName) or (not e2.inNode and otherId ~= destName)
            if not (e2.oneWay and not toward) then
              local hx, hy = nex, ney
              if not toward then hx, hy = -nex, -ney end
              local nDestX = toward and nox or nix
              local nDestY = toward and noy or niy
              local nxtR2 = (nDestX - px) ^ 2 + (nDestY - py) ^ 2
              local fwdProj = (nDestX - px) * ux + (nDestY - py) * uy
              local minFwd = (travelled >= 200) and 180 or 1
              local contDot = hx * dirx + hy * diry
              if nxtR2 > curR2 and fwdProj >= minFwd and contDot > nextDot then
                nextE, nextDot, nextToward = e2, contDot, toward
              end
            end
          end
        end
      end
    end
    cx, cy, cz = destx, desty, destz
    edge, towardOut = nextE, nextToward
  end

  if slot >= 1 then
    for idx, car in ipairs(cars) do
      local vxC, vyC = tonumber(car.vx) or 0, tonumber(car.vy) or 0
      local sp = math.sqrt(vxC * vxC + vyC * vyC)
      if sp < playerMps * 0.9 and tonumber(car.x) and tonumber(car.y) then
        local ahead = (car.x - px) * ux + (car.y - py) * uy
        local want = ahead - 25
        if want >= 260 and want <= searchMax and (ahead - want) >= 18 and (ahead - want) <= 32 then
          local nearest, bestGap = nil, 12
          for i = 1, #line do
            local gap = math.abs(line[i].dist - ahead)
            if gap < bestGap then nearest, bestGap = line[i], gap end
          end
          local before, after = nil, nil
          for i = 1, #line do
            local row = line[i]
            if row.dist <= want and (not before or row.dist > before.dist) then before = row end
            if row.dist >= want and (not after or row.dist < after.dist) then after = row end
          end
          local spot = before or after
          if before and after and after.dist > before.dist then
            local u = (want - before.dist) / (after.dist - before.dist)
            spot = {
              x = before.x + (after.x - before.x) * u,
              y = before.y + (after.y - before.y) * u,
              z = before.z + (after.z - before.z) * u,
              dist = want, iox = before.iox, ioy = before.ioy,
              alongOut = before.alongOut, e = before.e,
            }
          end
          if nearest and spot and nearest.e and spot.e then
            local nrad = edgeRadius(nearest.e, 0.5)
            local nlanes = effectiveLanes(nearest.e, nrad, leftHand)
            local lat = nlanes and SP.laneCenter(nrad, nlanes, nearest.alongOut, travelRankOf(sameWayCount(nlanes, nearest.alongOut)), leftHand)
            if lat then
              local rx, ry = nearest.ioy, -nearest.iox
              local latCar = (car.x - nearest.x) * rx + (car.y - nearest.y) * ry
              if math.abs(latCar - lat) <= 2.5 then
                local srad = edgeRadius(spot.e, 0.5)
                local slanes = effectiveLanes(spot.e, srad, leftHand)
                local nLanes = slanes and sameWayCount(slanes, spot.alongOut) or 0
                local inner = travelRankOf(nLanes) + 1
                if inner <= nLanes then
                  local rec = pushRaw(spot.x, spot.y, spot.z, spot.dist, spot.iox, spot.ioy, spot.alongOut, spot.e, false)
                  if rec then
                    rec.pair = true
                    rec.exempt = idx
                    rec.forceRank = inner
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  local function blocked(x, y, dist, exempt, minClearGap)
    if b and not SP.inside(b, x, y, SP.GUARD_M + 25) then return true end
    local min2d = exempt and (22 * 22) or (48 * 48)
    local gapM = minClearGap or SP.CLEAR_GAP_M
    for i, car in ipairs(cars) do
      if tonumber(car.x) and tonumber(car.y) then
        local dx, dy = x - car.x, y - car.y
        if dx * dx + dy * dy < min2d then return true end
        if i ~= exempt then
          if dx * dx + dy * dy < 48 * 48 then return true end
          local ahead = (car.x - px) * ux + (car.y - py) * uy
          local side = math.abs(-(car.x - px) * uy + (car.y - py) * ux)
          if side <= 40 and math.abs(ahead - dist) < gapM then return true end
        end
      end
    end
    for i = 1, #bad do
      if (x - bad[i].x) ^ 2 + (y - bad[i].y) ^ 2 < SP.LAUNCH_JUNCTION_M * SP.LAUNCH_JUNCTION_M then
        return true
      end
    end
    return false
  end

  local function emit(c, rank, exempt)
    local lat = SP.laneCenter(c.radius, c.lanes, c.alongOut, rank, leftHand)
    if not lat then return nil end
    local rx, ry = c.ioy, -c.iox
    local x, y = c.cx + rx * lat, c.cy + ry * lat
    if c.terrainZ and collideReachM and c.dist > collideReachM - 25 and (c.cz - c.terrainZ) > 2.0 then
      return nil
    end
    if blocked(x, y, c.dist, exempt) then return nil end
    local bonus = (c.onRamp and 800 or 0) + (c.occluded and 400 or 0) + (c.pair and 250 or 0)
    return {
      x = x, y = y, z = c.cz, dx = c.hx, dy = c.hy, dist = c.dist,
      laneRank = rank, lateral = lat, occluded = c.occluded, onRamp = c.onRamp,
      score = -math.abs(c.dist - target) + bonus,
    }
  end

  local best = nil
  for i = 1, #raw do
    local c = raw[i]
    if slot >= 1 and c.pair then
      local pose = emit(c, c.forceRank or (c.travelRank + 1), c.exempt)
      if pose and (not best or pose.score > best.score) then best = pose end
    elseif slot < 1 and not c.pair then
      local pose = emit(c, c.travelRank, nil)
      if pose and (not best or pose.score > best.score) then best = pose end
    end
  end
  if slot >= 1 then
    local lead = nil
    for i = 1, #raw do
      local c = raw[i]
      if not c.pair then
        local pose = emit(c, c.travelRank, nil)
        if pose and (not lead or pose.score > lead.score) then lead = pose end
      end
    end
    if lead then
      local back = slot * SP.PLATOON_GAP_M
      local dist = lead.dist - back
      if dist >= 260 then
        local pose = {
          x = lead.x - lead.dx * back, y = lead.y - lead.dy * back, z = lead.z,
          dx = lead.dx, dy = lead.dy, dist = dist, laneRank = lead.laneRank,
          lateral = lead.lateral, occluded = lead.occluded, onRamp = lead.onRamp,
          score = -math.abs(dist - target),
        }
        if not blocked(pose.x, pose.y, pose.dist, nil) and (not best or pose.score > best.score) then best = pose end
      end
    end
  end
  if not best then return nil end
  best.score = nil
  return best
end

-- Pure but for closest: a spot on the other carriageway ahead of a player at (px, py) heading (dx, dy) (unit),
-- inside box b by GUARD_M + 20, for a car driving towards the player.
function SP.oncomingSpot(px, py, dx, dy, b, leftHand, closest, maxAheadM)
  local sx, sy = -dy, dx
  if leftHand then sx, sy = dy, -dx end
  maxAheadM = tonumber(maxAheadM)
  for _, ahead in ipairs(SP.ONCOMING_M) do
    if not maxAheadM or ahead <= maxAheadM then
      for _, side in ipairs(SP.ONCOMING_SIDE_M) do
        local x, y = px + dx * ahead + sx * side, py + dy * ahead + sy * side
        if SP.inside(b, x, y, SP.GUARD_M + 20) then
          local r = closest(x, y)
          if r and r.oneWay and r.dist <= SP.ONCOMING_ON_M and (r.dx * dx + r.dy * dy) < -0.8 then
            return x, y, r.dx, r.dy
          end
        end
      end
    end
  end
  return nil
end

-- Pure: compute camera horizontal FOV half-tangent from vertical FOV (deg) and display dimensions.
function SP.cameraTanHalfH(fovDeg, dispW, dispH)
  local fov = tonumber(fovDeg) or 65
  if fov ~= fov or fov < 20 or fov > 160 then fov = 65 end
  local aspect = 16 / 9
  local w, h = tonumber(dispW), tonumber(dispH)
  if w and h and h > 0 then
    aspect = math.max(1.2, math.min(3.5, w / h))
  end
  local t = math.tan(math.rad(fov) * 0.5) * aspect * 1.15
  return math.max(SP.SIGHT_FOV_TAN, t)
end

-- Pure: minimum activeRadius (m) to hold on an AI car visible in the camera view cone, within the 85 m surround
-- proximity bubble (mirrors/bumper), or line-of-sight ahead inside the terrain block guard; nil once behind and
-- out of sight (or reaching the block's guard edge).
function SP.shieldInSight(camVisible, aheadM, sideM, b, x, y, tanHalfH)
  if not SP.inside(b, x, y, SP.GUARD_M) then return nil end
  local ahead = tonumber(aheadM) or -math.huge
  local side = math.abs(tonumber(sideM) or 0)
  local dist = math.sqrt(ahead * ahead + side * side)
  local maxDist = SP.AHEAD_M[2] + 100
  local halfTan = tonumber(tanHalfH) or SP.SIGHT_FOV_TAN
  if halfTan < SP.SIGHT_FOV_TAN then halfTan = SP.SIGHT_FOV_TAN end
  local inClose = dist <= SP.SIGHT_CLOSE_M
  local inCone = ahead > -15 and dist <= maxDist and side <= math.max(90, ahead * halfTan)
  local inRay = camVisible == true and ahead > -60 and dist <= maxDist
  if inClose or inCone or inRay then
    return math.max(SP.SIGHT_SHIELD_MIN_M, dist + 200)
  end
  return nil
end

-- Pure: raise a traffic car's stock respawn radii to `need` (never lowering a larger one) and return the record
-- needed to restore them; with need == nil, restore only radii this shield set and stock hasn't changed since.
function SP.shieldApply(respawn, saved, need)
  if type(respawn) ~= 'table' then return nil end
  if need then
    local active, final = tonumber(respawn.activeRadius) or 0, tonumber(respawn.finalRadius) or 0
    if active < need or final < need then
      saved = saved or { active = respawn.activeRadius, final = respawn.finalRadius }
      if active < need then respawn.activeRadius, saved.setActive = need, need end
      if final < need then respawn.finalRadius, saved.setFinal = need, need end
    end
    return saved
  end
  if saved then
    if saved.setActive and respawn.activeRadius == saved.setActive then respawn.activeRadius = saved.active end
    if saved.setFinal and respawn.finalRadius == saved.setFinal then respawn.finalRadius = saved.final end
  end
  return nil
end

-- Pure: a cloaked pre-roll may fade in only once far enough ahead, body near target speed, wheels settled,
-- and both brakes released.
function SP.uncloakReady(aheadM, minAheadM, bodyMps, targetMps, wheelMps, parkingBrake, brake)
  if minAheadM then
    aheadM, minAheadM = tonumber(aheadM), tonumber(minAheadM)
    if not aheadM or not minAheadM or aheadM < minAheadM then return false end
  end
  bodyMps, targetMps, wheelMps = tonumber(bodyMps), tonumber(targetMps), tonumber(wheelMps)
  if not bodyMps or not targetMps or not wheelMps then return false end
  if math.abs(bodyMps - targetMps) > math.max(2.5, 0.18 * targetMps) then return false end
  if math.abs(wheelMps - bodyMps) > 2.5 then return false end
  if (tonumber(parkingBrake) or 0) >= 0.05 then return false end
  if (tonumber(brake) or 0) >= 0.08 then return false end
  return true
end

-- Pure: true when a cloaked vehicle on a fast road (away from junctions) is reversing or turned across the road
-- and must be recycled behind the camera immediately rather than uncloaking across live traffic.
function SP.isBadFastCloak(bodyFwdMps, speedMps, roadDot, oneWay, roadLimit, nearJunction, uncloaking)
  bodyFwdMps = tonumber(bodyFwdMps) or 0
  if uncloaking and bodyFwdMps < -0.25 then return true end
  if not uncloaking and bodyFwdMps < -1.0 then return true end
  if (tonumber(roadLimit) or 0) < SP.HIGHWAY_CLEAR_MS or nearJunction then return false end
  if roadDot ~= nil then
    if uncloaking then
      local roadAlign = oneWay and roadDot or math.abs(roadDot)
      if roadAlign < 0.7 then return true end
    elseif (tonumber(speedMps) or 0) < 6.0 and math.abs(roadDot) < 0.5 then
      return true
    end
  end
  return false
end

-- Pure: evaluate evalFn(id) at most once per ttl seconds per car.
function SP.cachedConflict(cache, id, now, ttl, evalFn)
  local c = cache[id]
  if c and now - c.at < ttl then return c.v end
  local v = evalFn(id) and true or false
  if c then c.at, c.v = now, v else cache[id] = { at = now, v = v } end
  return v
end

-- Pure: cloak a vehicle in preRoll (invisible until rolling launch settles).
function SP.cloakPreRoll(td, obj)
  if type(td) == 'table' then
    td.alpha = 0
    td.state = 'preRoll'
  end
  if obj and obj.setMeshAlpha then pcall(obj.setMeshAlpha, obj, 0, '') end
end

-- Pure/GE: refresh pooled traffic vehicle state (veh:onRefresh()) and scrub stale post-crash follow/chase roles
-- before cloaking or resetting. Stock gameplay/traffic.lua only calls onRefresh() when state == 'reset', so
-- cloaking into 'preRoll' without this leaves stale AI routes and permanent post-crash roles.
function SP.refreshTrafficState(_id, td, obj, force)
  if type(td) ~= 'table' then return false end
  local r = type(td.role) == 'table' and td.role or nil
  local roleName = r and r.name
  local roleState = r and r.state
  local roleAction = r and r.actionName
  local badRole = roleName == 'follow' or roleName == 'chase'
  local dirtyState = r and roleState ~= nil and roleState ~= 'none'
  local dirtyAction = r and roleAction ~= nil and roleAction ~= 'none'
  local roleDirty = badRole or dirtyState or dirtyAction
  if roleDirty and r then
    r.keepActionOnRefresh = false
  end
  local wasReset = td.state == 'reset'
  local rcNow = tonumber(td.respawnCount)
  local alreadyRefreshed = rcNow ~= nil and td._tdsRefreshedRc == rcNow and not wasReset and not roleDirty
  local resetRefreshed = wasReset and td._tdsResetRc == (rcNow or -1)
  local didRefresh = false
  if (force or (wasReset and not resetRefreshed)) and not alreadyRefreshed then
    if type(td.onRefresh) == 'function' then pcall(td.onRefresh, td) end
    td._tdsRefreshedRc = tonumber(td.respawnCount) or rcNow
    if wasReset then td._tdsResetRc = td._tdsRefreshedRc or -1 end
    didRefresh = true
  elseif not wasReset then
    td._tdsResetRc = nil
  end
  if r and (badRole or (r.state ~= nil and r.state ~= 'none') or (r.actionName ~= nil and r.actionName ~= 'none')) then
    roleDirty = true
    if type(r.resetAction) == 'function' then pcall(r.resetAction, r) end
    r.state = 'none'
    r.actionName = 'none'
    if badRole then
      if type(td.setRole) == 'function' then pcall(td.setRole, td, 'standard') end
      r.name = 'standard'
    end
  end
  td.respawnSpeed = nil
  if td.isAi ~= false and obj and type(obj.queueLuaCommand) == 'function'
      and (didRefresh or roleDirty) then
    pcall(obj.queueLuaCommand, obj, 'if ai then ai.setMode("traffic"); ai.driveInLane("on"); ai.reset() end')
  end
  return didRefresh or roleDirty
end

function SP.refreshBeforeCloak(id, td, obj, force)
  local changed = SP.refreshTrafficState(id, td, obj, force)
  SP.cloakPreRoll(td, obj)
  return changed
end

function SP.uncloakFade(id, td, launchWait)
  if type(td) == 'table' then
    td.alpha = 0
    td.state = 'fadeIn'
  end
  if type(launchWait) == 'table' and id ~= nil then
    launchWait[id] = nil
  end
end

-- hwTraffic coexistence guard: yield when hwTraffic is enabled and managing traffic (real.taken == true),
-- and always skip individual vehicle IDs owned by real.byVid or real.byTrailer.
function SP.hwTrafficActive()
  local real = package.loaded['hwTraffic/real']
  local cfg = package.loaded['hwTraffic/config']
  if type(real) == 'table' and real.taken == true then
    if type(cfg) == 'table' and cfg.on == false then return false end
    return true
  end
  return false
end

function SP.hwTrafficOwns(id)
  local real = package.loaded['hwTraffic/real']
  if type(real) ~= 'table' or id == nil then return false end
  return (type(real.byVid) == 'table' and real.byVid[id] ~= nil)
    or (type(real.byTrailer) == 'table' and real.byTrailer[id] ~= nil)
end

-- Minimal vehicle-Lua Drive/unfreeze guard for rolling launches: unfreezes mainController, releases brakes,
-- shifts out of N/P/R into D (never overriding an already-selected forward gear or touching pickGear/wheel spin),
-- and ensures electric motors are in forward drive mode.
SP.DRIVE_GUARD_CMD = table.concat({
  'if controller and controller.mainController then ',
  'local _mc=controller.mainController; ',
  'if type(_mc.setFreeze)=="function" then pcall(_mc.setFreeze,0) end; ',
  'if type(_mc.getState)=="function" and type(_mc.setState)=="function" then ',
  'local _ok,_st=pcall(_mc.getState); ',
  'if _ok and type(_st)=="table" and (_st.grb_mde=="N" or _st.grb_mde=="P" or _st.grb_mde=="R") then ',
  'pcall(_mc.setState,{grb_mde="D"}) end end end; ',
  'if powertrain and type(powertrain.getDevicesByType)=="function" then ',
  'local _ms=powertrain.getDevicesByType("electricMotor"); ',
  'if type(_ms)=="table" then for _,_m in pairs(_ms) do ',
  'if type(_m)=="table" and _m.motorDirection~=nil and _m.motorDirection~=1 then ',
  'pcall(function() _m.motorDirection=1 end) end end end end; ',
  'if electrics and type(electrics.values)=="table" then ',
  'electrics.values.parkingbrake=0; electrics.values.brake=0 end',
})

function SP.prepReleaseCmd()
  return 'if electrics and type(electrics.values)=="table" then electrics.values.parkingbrake=0; electrics.values.brake=0 end; '
    .. 'if input and type(input.event)=="function" then pcall(input.event,"parkingbrake",0,"FILTER_DIRECT"); pcall(input.event,"brake",0,"FILTER_DIRECT") end'
end

function SP.probeSettleCmd(id)
  return string.format(
    'local _d=obj:getDirectionVector(); local _v=obj:getVelocity(); local _b=0; '
    .. 'if _d and _v then local _dl=math.sqrt(_d.x*_d.x+_d.y*_d.y+_d.z*_d.z); if _dl>1e-6 then _b=(_v.x*_d.x+_v.y*_d.y+_v.z*_d.z)/_dl end end; '
    .. 'local _ev=electrics and electrics.values or {}; '
    .. 'obj:queueGameEngineLua(string.format("local _t=trafficDriverStyles or (extensions and extensions.trafficDriverStyles); '
    .. 'if _t and _t.onLaunchReport then _t.onLaunchReport(%d,%%.4f,%%.4f,%%.4f,%%.4f) end",'
    .. '_b,_b,tonumber(_ev.parkingbrake) or 0,tonumber(_ev.brake) or 0))',
    tonumber(id) or -1)
end

-- Update the camera-cone + 85 m surround + 2.5 s glance grace sight shield across active traffic vehicles.
-- state: { shielded = {}, lastInSight = {}, fadeSaves = 0 }
function SP.shieldVisibleTraffic(state, now, b, cp, cf, tanHalfH, data, getObj, isPlayerVeh)
  if not (state and cp and cf and type(data) == 'table' and getObj) then return end
  local fx, fy = cf.x, cf.y
  local fl = math.sqrt(fx * fx + fy * fy)
  if fl < 1e-6 then return end
  fx, fy = fx / fl, fy / fl
  local shielded, lastInSight = state.shielded, state.lastInSight
  for id, t in pairs(data) do
    local o = getObj(id)
    local active = o and (not o.getActive or o:getActive())
    if type(t) == 'table' and t.isAi ~= false and t.state ~= 'reset' and t.state ~= 'preRoll'
        and active and not (isPlayerVeh and isPlayerVeh(id)) and not SP.hwTrafficOwns(id) then
      local p = o.getPosition and o:getPosition() or t.pos
      if p then
        local dx, dy = p.x - cp.x, p.y - cp.y
        local ahead = dx * fx + dy * fy
        local side = -dx * fy + dy * fx
        local r = SP.shieldInSight(t.camVisible, ahead, side, b, p.x, p.y, tanHalfH)
        local holdNeed = nil
        if r then
          lastInSight[id] = { at = now, need = r }
          holdNeed = r
        else
          local prev = lastInSight[id]
          if prev and (now - prev.at) < SP.SIGHT_GRACE_S and SP.inside(b, p.x, p.y, SP.GUARD_M) then
            holdNeed = prev.need
          else
            lastInSight[id] = nil
          end
        end
        if holdNeed and type(t.respawn) == 'table' then
          local need = math.max(holdNeed, (tonumber(t.focusDist) or 0) + 250)
          shielded[id] = SP.shieldApply(t.respawn, shielded[id], need)
          t.respawn.staticVisibility = 1
          if t.state == 'fadeOut' then
            t.state = 'active'
            t.alpha = 1
            if o.setMeshAlpha then pcall(o.setMeshAlpha, o, 1, '') end
            state.fadeSaves = (state.fadeSaves or 0) + 1
          end
        elseif shielded[id] then
          shielded[id] = SP.shieldApply(t.respawn, shielded[id], nil)
        end
      end
    else
      lastInSight[id] = nil
    end
  end
  for id in pairs(shielded) do
    if not data[id] or SP.hwTrafficOwns(id) then shielded[id] = nil end
  end
  for id in pairs(lastInSight) do
    if not data[id] or SP.hwTrafficOwns(id) then lastInSight[id] = nil end
  end
end

function SP.restoreAllShields(state, data)
  if not state then return end
  for id, saved in pairs(state.shielded or {}) do
    local t = data and data[id]
    if type(t) == 'table' and type(t.respawn) == 'table' then
      SP.shieldApply(t.respawn, saved, nil)
    end
  end
  state.shielded = {}
  state.lastInSight = {}
end

return SP
