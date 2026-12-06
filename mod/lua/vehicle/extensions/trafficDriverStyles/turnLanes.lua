-- Traffic Driver Styles, in the car (a traffic car's own Lua): the right lane for a turn.
-- The stock AI picks each plan node's lane (ai.lua getBestLane) from where the car already is, the way of the lane
-- and a slight liking for the left lanes; the turn ahead does not come into it. An ETK 800 turned right from the far
-- left lane across the others (Moscow, 2026-12-04). The car's sandbox lets no AI local be replaced, so the plan is
-- set right after each AI frame instead (apply, run by revGuard's wrapper): a plan node with a turn at a junction
-- within LOOK_M after it (more than TURN_DEG off straight) is put in the rightmost lane of the car's way for a right
-- turn, the leftmost for a left one. That is the rule everywhere, whichever side the traffic keeps to. Straight on,
-- or with one lane its way, the stock lane stands.
local M = {}

M.LOOK_M = 150        -- how far past the node a turn is looked for (room for a lane change or two)
M.TURN_DEG = 35       -- a turn: the way out this far off the way in
M.SEG_MIN_M = 4       -- the ways in and out measured over this much road at least (short seams point any way)

M.err = nil

local function upv(f, name)
  if type(f) ~= 'function' then return nil end
  for i = 1, 200 do
    local n, v = debug.getupvalue(f, i)
    if not n then return nil end
    if n == name then return v end
  end
end

-- Pure: the number of roads at a node of graph
local function degree(graph, id)
  local n = 0
  for _ in pairs(graph[id] or {}) do n = n + 1 end
  return n
end

-- Pure-ish (positions with .x .y): the way into path[j] (from SEG_MIN_M back at least) and out of it, unit, x y
local function wayAt(path, j, positions, back)
  local p = positions[path[j]]
  local k = j
  local q
  repeat
    k = k + (back and -1 or 1)
    q = positions[path[k]]
  until not q or (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 >= M.SEG_MIN_M ^ 2
  if not q then return nil end
  local dx, dy = q.x - p.x, q.y - p.y
  if back then dx, dy = -dx, -dy end
  local l = math.sqrt(dx * dx + dy * dy)
  if l < 1e-6 then return nil end
  return dx / l, dy / l
end

-- Pure-ish: the first turn at a junction on path from index idx on, within lookM: 1 right, -1 left, nil none.
-- Straight through a junction goes on looking.
function M.turnAhead(path, idx, positions, graph, lookM)
  lookM = lookM or M.LOOK_M
  if not (path and idx and positions[path[idx]]) then return nil end
  local dist = 0
  local cosMax = math.cos(math.rad(M.TURN_DEG))
  for j = idx, #path - 1 do
    if j > idx then
      local a, b = positions[path[j - 1]], positions[path[j]]
      if not (a and b) then return nil end
      dist = dist + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    end
    if dist > lookM then return nil end
    if j > 1 and degree(graph, path[j]) >= 3 then
      local ix, iy = wayAt(path, j, positions, true)
      local ox, oy = wayAt(path, j, positions, false)
      if ix and ox and ix * ox + iy * oy < cosMax then
        return (ix * oy - iy * ox) < 0 and 1 or -1      -- (cross < 0: clockwise, a right turn)
      end
    end
  end
  return nil
end

-- Pure: the lane (1 = leftmost) for turn in laneConfig ('+' its way, '-' the other): the rightmost '+' for a right
-- turn, the leftmost for a left one; nil with fewer than two '+' lanes.
function M.pickLane(laneConfig, turn)
  if not (turn and type(laneConfig) == 'string') then return nil end
  local first, last, n = nil, nil, 0
  for i = 1, #laneConfig do
    if laneConfig:byte(i) == 43 then
      first = first or i
      last = i
      n = n + 1
    end
  end
  if n < 2 then return nil end
  return turn > 0 and last or first
end

-- The lanes of the road into path node id from prev, its way '+' (ai.lua getEdgeLaneConfig, as it flips them)
local function lanesInto(graph, prev, id)
  local e = graph[prev] and graph[prev][id]
  if not (e and type(e.lanes) == 'string') then return nil end
  if e.inNode == prev then return e.lanes end
  local t = {}
  for i = #e.lanes, 1, -1 do
    local b = e.lanes:byte(i)
    t[#t + 1] = b == 43 and '-' or b == 45 and '+' or '0'
  end
  return table.concat(t)
end
M._lanesInto = lanesInto

-- The junction itself: the AI puts a path node with roads of 3 or more on the lane of the narrower of the roads in and
-- out, along the mean of their normals (ai.lua planAhead, "retain the narrowest range"). A right turn from the right lane
-- of a wide road into a narrow two-way one (one lane each way) got its turn point ~3 m left of the right lane, and the
-- car swung into the next lane before the turn, into the car there (Moscow, prospekt Mira, 2026-12-06: a Lansdale and
-- an ETK). Pure-ish (nd: the plan node, with posOrig, normal, lateralXnorm, halfWidth; positions/graph/radius the map's):
-- for a turn at path node idx off a road of two lanes or more its way, the node is kept no further than JUNC_SLACK of a
-- lane across from the lane for the turn (the rightmost for a right turn, the leftmost for a left one), measured across
-- the road in. Returns the turn (1 / -1) when it moved the node.
M.JUNC_SLACK = 0.25
function M.junctionLane(nd, path, idx, positions, graph, radius)
  local id, prev = path[idx], path[idx - 1]
  if not (id and prev and nd and nd.normal and nd.posOrig and nd.halfWidth) then return nil end
  if degree(graph, id) < 3 or not path[idx + 1] then return nil end
  local ix, iy = wayAt(path, idx, positions, true)
  local ox, oy = wayAt(path, idx, positions, false)
  if not (ix and ox) or ix * ox + iy * oy >= math.cos(math.rad(M.TURN_DEG)) then return nil end
  local turn = (ix * oy - iy * ox) < 0 and 1 or -1
  local lanes = lanesInto(graph, prev, id)
  local want = lanes and M.pickLane(lanes, turn)
  if not want then return nil end
  local r = radius and tonumber(radius[prev]) or nil
  if not (r and r > 0) then return nil end
  local w = 2 * r / #lanes
  local target = -r + (want - 0.5) * w                       -- (the turn lane's middle, across the road in: + right)
  local rx, ry = iy, -ix                                     -- (right of the way in)
  local dotN = nd.normal.x * rx + nd.normal.y * ry           -- (the node's normal across the road in)
  if dotN < 0.2 then return nil end
  local across = (nd.lateralXnorm or 0) * dotN
  local lat
  if turn > 0 and across < target - M.JUNC_SLACK * w then lat = (target - M.JUNC_SLACK * w) / dotN
  elseif turn < 0 and across > target + M.JUNC_SLACK * w then lat = (target + M.JUNC_SLACK * w) / dotN end
  if not lat then return nil end
  local hw = nd.halfWidth
  lat = math.max(-hw, math.min(hw, lat))
  nd.tdsFrom = nd.lateralXnorm or 0
  nd.lateralXnorm = lat
  nd.laneLimLeft, nd.laneLimRight = math.max(-hw, lat - 0.5 * w), math.min(hw, lat + 0.5 * w)
  if nd.pos and nd.pos.setAddScaled then nd.pos:setAddScaled(nd.posOrig, nd.normal, lat) end
  return turn
end

-- the AI's current route: through the debug-draw binder, which holds it (read only: the car's sandbox lets no
-- upvalue be set)
local function route()
  local dd = package.loaded.aiDebugDraw
  local binder = dd and upv(dd.setContextBinder, 'bindContext')
  return binder and upv(binder, 'currentRoute')
end

-- Another car in the lane at plan node nd (lateral x, lane width w): BUSY_BACK_M behind it to BUSY_AHEAD_M ahead
M.BUSY_BACK_M = 25
M.BUSY_AHEAD_M = 10
local function laneBusy(nd, x, w, objs)
  local nx, ny = nd.normal.x, nd.normal.y
  for oid, o in pairs(objs) do
    if oid ~= objectId and o.pos and o.active ~= false then
      local rx, ry = o.pos.x - nd.posOrig.x, o.pos.y - nd.posOrig.y
      local along = -rx * ny + ry * nx         -- (the way of travel: the normal, which points right, turned left)
      if along > -M.BUSY_BACK_M and along < M.BUSY_AHEAD_M and math.abs(rx * nx + ry * ny - x) < 0.5 * w + 1 then
        return true
      end
    end
  end
  return false
end
M._laneBusy = laneBusy

-- After each AI frame: the plan nodes ahead (MIN_M off the car at least, or MIN_S at its speed, so no swerve) put in
-- the lane for the turn ahead. The AI picks each new node's lane from the last one's (getBestLane: the lane nearest),
-- so the next nodes keep to it. Only plain road nodes, the same lanes in and out (on a junction the AI works the lanes
-- out from both roads), and the nodes the AI puts in between them. A node is looked at once (its key: path node and
-- place); one whose lane is taken by another car near it (laneBusy) is looked at again on the next frame.
M.MIN_M = 15
M.MIN_S = 2.5
function M.apply()
  if ai.mode ~= 'traffic' then return end
  local r = route()
  local plan, path = r and r.plan, r and r.path
  local md = mapmgr.mapData
  if not (plan and path and md and md.positions and md.graph) then return end
  local c = obj:getPosition()
  local v = obj:getVelocity()
  local minM = math.max(M.MIN_M, M.MIN_S * math.sqrt(v.x * v.x + v.y * v.y))
  local objs
  for k = 2, plan.planCount or #plan do
    local nd = plan[k]
    local idx = nd and nd.pathidx
    local id = idx and path[idx]
    if id and nd.posOrig and nd.normal and nd.halfWidth and nd.pos then
      local key = tostring(id) .. string.format('%.1f', nd.posOrig.x)
      if nd.tdsKey ~= key and (nd.posOrig.x - c.x) ^ 2 + (nd.posOrig.y - c.y) ^ 2 >= minM * minM then
        nd.tdsKey = key
        -- a path node (nextNodeInPath set): a plain road one, the same lanes in and out; one the AI put in between
        -- (its pathidx the next path node): on the road into that one
        if idx > 1 and nd.nextNodeInPath and degree(md.graph, id) > 2 then
          local jt = M.junctionLane(nd, path, idx, md.positions, md.graph, md.radius)
          if jt then
            M.junctions = (M.junctions or 0) + 1
            M.last = string.format('%s junction %s, %.1f -> %.1f m', tostring(id), jt > 0 and 'right' or 'left',
              nd.tdsFrom or 0, nd.lateralXnorm)
          end
        end
        local lanes = idx > 1 and lanesInto(md.graph, path[idx - 1], id)
        if lanes and nd.nextNodeInPath and (degree(md.graph, id) > 2 or not path[idx + 1]
            or lanes ~= lanesInto(md.graph, id, path[idx + 1])) then lanes = nil end
        local turn = lanes and M.turnAhead(path, idx, md.positions, md.graph, M.LOOK_M)
        local want = turn and M.pickLane(lanes, turn)
        if want then
          local n, hw = #lanes, nd.halfWidth
          local w = 2 * hw / n
          local l = -hw + (want - 1) * w
          local x = l + 0.5 * w
          objs = objs or mapmgr.getObjects() or {}
          if math.abs((nd.lateralXnorm or 0) - x) > 0.25 * w and laneBusy(nd, x, w, objs) then
            nd.tdsKey = nil
            M.busy = (M.busy or 0) + 1
          elseif math.abs((nd.lateralXnorm or 0) - x) > 0.25 * w then
            nd.tdsFrom = nd.lateralXnorm or 0
            nd.laneLimLeft, nd.laneLimRight, nd.lateralXnorm = l, l + w, x
            -- (the lane within the range of its way, 0 = leftmost: what the AI averages for the nodes it puts in between)
            if nd.rangeLeft and nd.rangeRight and nd.rangeLaneCount and nd.rangeLaneCount >= 1 then
              local lw = 2 * hw * (nd.rangeRight - nd.rangeLeft) / nd.rangeLaneCount
              if lw > 0 then
                nd.rangeBestLane = math.max(0, math.min(nd.rangeLaneCount - 1,
                  math.floor((l - (2 * nd.rangeLeft - 1) * hw) / lw + 0.5)))
              end
            end
            nd.pos:setAddScaled(nd.posOrig, nd.normal, x)
            M.changed = (M.changed or 0) + 1
            M.last = string.format('%s %s lane %d of %s, %.1f -> %.1f m, %.0f m off', tostring(id),
              turn > 0 and 'right' or 'left', want, lanes, nd.tdsFrom or 0, x, math.sqrt((nd.posOrig.x - c.x) ^ 2 + (nd.posOrig.y - c.y) ^ 2))
          end
        end
      end
    end
  end
end

return M
