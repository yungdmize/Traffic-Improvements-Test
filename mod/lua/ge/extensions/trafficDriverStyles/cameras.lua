-- Traffic Driver Styles: real speed cameras (OpenStreetMap highway=speed_camera), so traffic slows for them and the
-- player is told of one ahead. The game's Lua makes no network request of its own: the cameras come from CSV files
-- (tab-separated latitude, longitude, maxspeed, direction a line): the ones shipped with the mod (DATA_DIR, made by
-- tools/update_cameras.ps1; data/NOTICE.md: OpenStreetMap, ODbL) and any the player puts in the user folder (USER_DIR),
-- e.g. saved by the download page the window writes, which the player opens in their own browser (downloadPage). Reading is bounded: at most MAX_USER_FILES files there, MAX_FILE_BYTES a file, MAX_ROWS cameras in all,
-- parsed BATCH_LINES lines a frame; a file over a cap or with no camera in it is left out whole, and a new reading
-- replaces the data in use only once it is complete. Tiles of TILE_DEG; only the tiles within NEED_M of the player are
-- held, and the cameras within NEAR_M of it are worked out in game coordinates (BeamNG.Earth's api.toGame: they change
-- when its world's origin moves) every NEAR_S.
local C = {}

C.TILE_DEG = 0.1
C.NEED_M = 3000          -- the tiles any part of which is this close to the player are held
C.NEAR_M = 2000          -- cameras this close to the player are worked out in game coordinates ...
C.NEAR_S = 2             -- ... this often
C.DATA_DIR = '/lua/ge/extensions/trafficDriverStyles/data/'
C.USER_DIR = '/trafficDriverStyles/cameras/'
C.MAX_USER_FILES = 8
C.MAX_FILE_BYTES = 8 * 1024 * 1024
C.MAX_ROWS = 200000
C.BATCH_LINES = 2000

-- Slowing for a camera: a car is "at" one ahead within AHEAD_COS of its way (about 25 degrees) and within its look
-- distance; still at it until AFTER_M past it. Its cap there: the camera's limit (its own maxspeed, else the road's)
-- plus the style's margin (km/h); calm drivers keep to their own cap, which is never over the limit.
C.AHEAD_COS = 0.9
C.AFTER_M = 25
C.SIDE_M = 40            -- at most this far to the side of the car's way (another road's camera is not its)
C.MARGIN_KMH = { normal = 9, reckless = 15 }
-- The player: told once of a camera ahead within WARN_M (and within WARN_COS of the car's way)
C.WARN_M = 500
C.WARN_COS = 0.85

local tiles = {}         -- key -> { list = { { lat, lon, ms, dir } } }: the tiles round the player only
local near = {}          -- { { x, y, ms, key } } in game coordinates, round the player
local nearAt = -1e9
local warned = {}        -- camera key -> true (told the player)
local clock = 0
C.stats = { bundled = 0, cameras = 0, files = 0, skipped = 0, lastSkip = nil, loading = false, reads = 0 }

local function tileOf(lat, lon)
  return math.floor(lat / C.TILE_DEG), math.floor(lon / C.TILE_DEG)
end
function C.tileKey(ty, tx) return string.format('%d_%d', ty, tx) end

-- Pure: the tiles any part of which is within m metres of lat, lon. -> { { ty, tx } }
function C.tilesNear(lat, lon, m)
  local dLat = m / 111320
  local dLon = m / (111320 * math.max(0.05, math.cos(math.rad(lat))))
  local y0, x0 = tileOf(lat - dLat, lon - dLon)
  local y1, x1 = tileOf(lat + dLat, lon + dLon)
  local out = {}
  for ty = y0, y1 do for tx = x0, x1 do out[#out + 1] = { ty, tx } end end
  return out
end

-- maxspeed by a country's road class (OpenStreetMap's implicit values), km/h
C.IMPLICIT_KMH = { ['RU:urban'] = 60, ['RU:rural'] = 90, ['RU:motorway'] = 110, ['RU:living_street'] = 20,
                   ['BY:urban'] = 60, ['BY:rural'] = 90, ['BY:motorway'] = 110, ['UA:urban'] = 50, ['UA:rural'] = 90,
                   ['UA:motorway'] = 130, ['KZ:urban'] = 60, ['KZ:rural'] = 90, ['KZ:motorway'] = 110 }

local function speedOf(m)
  local imp = C.IMPLICIT_KMH[tostring(m or '')]
  if imp then return imp / 3.6 end
  local n = tonumber(tostring(m or ''):match('^%s*(%d+%.?%d*)'))
  if not n then return nil end
  if tostring(m):find('mph') then n = n * 1.609 end
  if n <= 0 or n >= 200 then return nil end
  return n / 3.6
end

-- Pure: one CSV line -> a camera | nil (not one: a header, a blank or a bad line)
function C.parseLine(line)
  local a, b, c, d = tostring(line or ''):match('^([^\t]*)\t([^\t]*)\t?([^\t]*)\t?([^\t]*)')
  local lat, lon = tonumber(a), tonumber(b)
  if lat and lon and math.abs(lat) <= 90 and math.abs(lon) <= 180 then
    return { lat = lat, lon = lon, ms = speedOf(c), dir = tonumber(d) }
  end
  return nil
end

-- Pure: a whole CSV text -> { { lat, lon, ms, dir } } (at most maxRows, default MAX_ROWS; the second value: cut short)
function C.parseCsv(body, maxRows)
  maxRows = maxRows or C.MAX_ROWS
  local list = {}
  for line in tostring(body or ''):gmatch('[^\r\n]+') do
    local cam = C.parseLine(line)
    if cam then
      if #list >= maxRows then return list, true end
      list[#list + 1] = cam
    end
  end
  return list, false
end


------------------------------------------------------------------------------------------------------------------------
-- The files: the shipped ones and the user's, read a batch a frame into a new set of tiles, which replaces the one in
-- use when complete.

local active = nil       -- key -> list (the cameras by tile in use), nil before the first reading is complete
local loading = nil      -- the reading under way: { files, fi, path, text, pos, fileList, data, n, filesRead }

local fileReader = function(path)             -- (tests replace it)
  if readFile then return readFile(path) end
  return nil
end
local fileLister = function(dir)
  if FS and FS.findFiles then
    -- (the user's folder: any file, whatever name a download kept; the lines not of a camera are left out)
    local ok, list = pcall(FS.findFiles, FS, dir, dir == C.USER_DIR and '*' or '*.csv', 0, false, false)
    if ok and type(list) == 'table' then return list end
  end
  return {}
end
local fileSize = function(path)                -- (nil: not known; then the text read is measured instead)
  if FS and FS.stat then
    local ok, st = pcall(FS.stat, FS, path)
    if ok and type(st) == 'table' and tonumber(st.filesize) then return tonumber(st.filesize) end
  end
  return nil
end
function C._setFiles(reader, lister, sizer)
  fileReader, fileLister = reader, lister
  fileSize = sizer or function() return nil end
  active, loading = nil, nil
end

local function skip(path, why)
  C.stats.skipped = C.stats.skipped + 1
  C.stats.lastSkip = tostring(path):match('[^/]*$') .. ': ' .. why
end

-- Pure-ish: the files to read: every CSV shipped, then at most MAX_USER_FILES of the user's (sorted by name)
local function fileList()
  local out = {}
  local shipped = fileLister(C.DATA_DIR) or {}
  table.sort(shipped)
  for _, p in ipairs(shipped) do out[#out + 1] = p end
  local user = fileLister(C.USER_DIR) or {}
  table.sort(user)
  for i, p in ipairs(user) do
    if i > C.MAX_USER_FILES then skip(p, 'over ' .. C.MAX_USER_FILES .. ' files') else out[#out + 1] = p end
  end
  return out
end

local function startLoad()
  C.stats.skipped, C.stats.lastSkip = 0, nil
  loading = { files = fileList(), fi = 0, data = {}, n = 0, filesRead = 0 }
  C.stats.loading = true
end

-- The next file: its text, if within MAX_FILE_BYTES (else left out); nil: no more files
local function nextFile(L)
  while true do
    L.fi = L.fi + 1
    local path = L.files[L.fi]
    if not path then return nil end
    local size = fileSize(path)
    if size and size > C.MAX_FILE_BYTES then
      skip(path, 'over ' .. C.MAX_FILE_BYTES .. ' bytes')
    else
      local ok, text = pcall(fileReader, path)
      if not ok or type(text) ~= 'string' then
        skip(path, 'unreadable')
      elseif #text > C.MAX_FILE_BYTES then
        skip(path, 'over ' .. C.MAX_FILE_BYTES .. ' bytes')
      else
        L.path, L.text, L.pos, L.fileList = path, text, 1, {}
        return true
      end
    end
  end
end

-- A file read to its end: its cameras into the new tiles, unless it had none or took the total over MAX_ROWS
local function fileDone(L)
  local list = L.fileList
  if #list == 0 then
    skip(L.path, 'no cameras')
  elseif L.n + #list > C.MAX_ROWS then
    skip(L.path, 'over ' .. C.MAX_ROWS .. ' cameras in all')
  else
    for _, cam in ipairs(list) do
      local key = C.tileKey(tileOf(cam.lat, cam.lon))
      local t = L.data[key]
      if not t then t = {} L.data[key] = t end
      t[#t + 1] = cam
    end
    L.n = L.n + #list
    L.filesRead = L.filesRead + 1
  end
  L.path, L.text, L.pos, L.fileList = nil, nil, nil, nil
end

-- One frame of reading: at most BATCH_LINES lines. True once the reading is complete (and in use).
function C.loadStep()
  local L = loading
  if not L then return true end
  local lines = 0
  while lines < C.BATCH_LINES do
    if not L.text then
      if not nextFile(L) then
        active, loading = L.data, nil
        C.stats.bundled, C.stats.files, C.stats.loading = L.n, L.filesRead, false
        C.stats.reads = C.stats.reads + 1
        tiles, nearAt = {}, -1e9
        return true
      end
    end
    local text, pos = L.text, L.pos
    local e = text:find('\n', pos, true)
    local line = text:sub(pos, (e or #text + 1) - 1)
    L.pos = e and e + 1 or #text + 1
    lines = lines + 1
    local cam = C.parseLine((line:gsub('\r$', '')))
    if cam then
      if L.n + #L.fileList >= C.MAX_ROWS then
        L.fileList[#L.fileList + 1] = cam      -- (one over: fileDone leaves the file out)
        L.pos = #text + 1
      else
        L.fileList[#L.fileList + 1] = cam
      end
    end
    if L.pos > #text then fileDone(L) end
  end
  return false
end

-- The files read again (the window's "Reload cameras"): the data in use stays until the new reading is complete
function C.reload() startLoad() end

-- A country's cameras, downloaded in the player's browser (the game's own Lua cannot reach the internet, and the game
-- opens no site outside its own domain filter): the same Overpass query as tools/update_cameras.ps1, as GET links on
-- the public Overpass servers (overpass.openstreetmap.fr became white-listed only, a 403 for everyone). Only the
-- country code goes out. Pure: the URL | nil.
C.OVERPASS = {
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
}
local function urlEncode(s)
  return (s:gsub('[^%w%-%._~]', function(ch) return string.format('%%%02X', string.byte(ch)) end))
end
local function countryCode(cc)
  if type(cc) ~= 'string' or not cc:upper():match('^[A-Z][A-Z]$') then return nil end
  return cc:upper()
end
function C.downloadQuery(cc)
  cc = countryCode(cc)
  if not cc then return nil end
  -- (a modest timeout and no maxsize: a busy server turns away the queries that ask for much)
  return '[out:csv(::lat,::lon,maxspeed,direction;false)][timeout:300];'
    .. 'area["ISO3166-1"="' .. cc .. '"][admin_level=2]->.a;node[highway=speed_camera](area.a);out;'
end
function C.downloadUrl(cc, server)
  local q = C.downloadQuery(cc)
  if not q then return nil end
  return (server or C.OVERPASS[1]) .. '?data=' .. urlEncode(q)
end

-- The page the window writes and opens: it tries the servers in turn, waits and tries again while they are busy, and
-- saves the answer as cameras_<CC>.csv through the browser (the servers answer any origin, CORS *). The plain links
-- under it are the fallback. Pure: the HTML | nil.
C.PAGE_WAIT_S = 240      -- (a server that holds the page longer is left for the next one; the query's own limit is 300 s)
function C.downloadPage(cc, folder)
  cc = countryCode(cc)
  if not cc then return nil end
  local urls, links = {}, {}
  for i, server in ipairs(C.OVERPASS) do
    local u = C.downloadUrl(cc, server)
    urls[#urls + 1] = '"' .. u .. '"'
    links[#links + 1] = string.format('<li><a href="%s">%s</a></li>', u, server:match('//([^/]+)') or server)
  end
  local where = folder and ('<code>' .. folder:gsub('&', '&amp;'):gsub('<', '&lt;') .. '</code>') or 'the cameras folder'
  return table.concat({
    '<!doctype html><html><head><meta charset="utf-8"><title>Speed cameras ', cc, '</title>',
    '<style>body{font:15px sans-serif;background:#16181c;color:#ddd;max-width:720px;margin:40px auto;padding:0 16px}',
    'a{color:#8cf}code{background:#2a2d33;padding:1px 5px;border-radius:3px}#st{font-size:18px;margin:18px 0}</style>',
    '</head><body><h2>Speed cameras: ', cc, '</h2><div id="st">Starting...</div>',
    '<p>When the file <b>cameras_', cc, '.csv</b> is saved, move it into ', where,
    ' and press <b>Reload</b> in the Traffic Driver Styles window.</p>',
    '<p>Only the country code is sent, to a public OpenStreetMap Overpass server.',
    ' If this page cannot do it, try a link by hand (the browser saves a file named <code>interpreter</code>):</p><ul>',
    table.concat(links), '</ul><script>',
    'var U=[', table.concat(urls, ','), '],CC="', cc, '",C_WAIT=', tostring(C.PAGE_WAIT_S), ',st=document.getElementById("st");',
    'function say(t){st.textContent=t}',
    'function save(text){var n=text.split("\\n").filter(function(l){return /^-?\\d/.test(l)}).length;',
    'var a=document.createElement("a");a.href=URL.createObjectURL(new Blob([text],{type:"text/csv"}));',
    'a.download="cameras_"+CC+".csv";document.body.appendChild(a);a.click();',
    'say("Done: "+n+" cameras saved as cameras_"+CC+".csv")}',
    'function go(i,tries,wait){var u=U[i%U.length],h=u.split("/")[2];',
    'say("Asking "+h+(tries?" (try "+(tries+1)+")":"")+"... a big country can take a few minutes");',
    'var ac=window.AbortController?new AbortController():null,tm=setTimeout(function(){if(ac)ac.abort()},C_WAIT*1000);',
    'fetch(u,ac?{signal:ac.signal}:{}).then(function(r){clearTimeout(tm);return r.text().then(function(t){',
    'if(r.ok&&!/^\\s*</.test(t))return save(t);throw new Error(r.status+" "+t.slice(0,80))})})',
    '.catch(function(e){clearTimeout(tm);if(e&&e.name=="AbortError")e=new Error("no answer in "+C_WAIT+" s");if(tries>=24){say("All servers are busy, try again later or use a link below. ("+e.message+")");return}',
    'var s=Math.min(wait,60);say(h+" is busy ("+e.message.split("\\n")[0]+"), next server in "+s+" s");',
    'setTimeout(function(){go(i+1,tries+1,(i+1)%U.length?wait:wait*2)},s*1000)})}',
    'go(0,0,5)</script></body></html>',
  })
end

-- Read everything at once (tests): the number of cameras
function C.loadBundled()
  startLoad()
  while not C.loadStep() do end
  return C.stats.bundled
end

------------------------------------------------------------------------------------------------------------------------
-- Each frame: api (BeamNG.Earth's), dt. Reads the files a batch at a time; keeps the tiles round the player, the cameras
-- near it in game coordinates.

function C.update(dt, api)
  clock = clock + (dt or 0)
  if active == nil and loading == nil then startLoad() end
  if loading then C.loadStep() end
  if not (api and api.pose and api.toGame) then return end
  if clock - nearAt < C.NEAR_S then return end
  if api.rebasing and api.rebasing() then return end
  local okP, p = pcall(api.pose)
  if not okP or type(p) ~= 'table' or not p.lat then return end
  nearAt = clock
  -- only the tiles round the player now (the ones left behind dropped)
  local now = {}
  for _, t in ipairs(C.tilesNear(p.lat, p.lon, C.NEED_M)) do
    local key = C.tileKey(t[1], t[2])
    now[key] = tiles[key] or { list = active and active[key] or {} }
  end
  tiles = now
  -- the cameras near the player, in game coordinates now
  local out, n = {}, 0
  local cosLat = math.cos(math.rad(p.lat))
  for _, tile in pairs(tiles) do
    for _, cam in ipairs(tile.list) do
      local dy, dx = (cam.lat - p.lat) * 111320, (cam.lon - p.lon) * 111320 * cosLat
      if dx * dx + dy * dy <= C.NEAR_M * C.NEAR_M then
        local okG, x, y = pcall(api.toGame, cam.lat, cam.lon, 0)
        if okG and tonumber(x) and tonumber(y) then
          n = n + 1
          out[n] = { x = x, y = y, ms = cam.ms, key = string.format('%.6f,%.6f', cam.lat, cam.lon) }
        end
      end
    end
  end
  near = out
  C.stats.cameras = n
end

function C.near() return near end

-- Pure: of the cameras cams, the nearest ahead of a car at (x, y) going (dx, dy) (unit) within look m, or the one it
-- is passing (within AFTER_M behind). -> camera, distance (negative: just past it) | nil
function C.ahead(cams, x, y, dx, dy, look)
  local best, bestD = nil, math.huge
  for _, c in ipairs(cams or {}) do
    local rx, ry = c.x - x, c.y - y
    local along = rx * dx + ry * dy
    local side = math.abs(rx * dy - ry * dx)
    local d = math.sqrt(rx * rx + ry * ry)
    if side <= C.SIDE_M and along >= -C.AFTER_M and along <= look then
      if along < 0 or d < 1 or along / d >= C.AHEAD_COS then
        if along < bestD then best, bestD = c, along end
      end
    end
  end
  return best, best and bestD or nil
end

-- Pure: a driver's cap (m/s) at a camera whose limit is camMs (nil: the road's limit roadMs).
function C.capAt(style, camMs, roadMs)
  local lim = camMs or roadMs
  if not lim then return nil end
  local margin = C.MARGIN_KMH[style]
  if style == 'calm' then return lim end
  return lim + (margin or 9) / 3.6
end

-- The player told of a camera ahead (once per camera, again after it is 1 km away). notify(text).
function C.warnPlayer(x, y, dx, dy, notify)
  for _, c in ipairs(near) do
    local rx, ry = c.x - x, c.y - y
    local d = math.sqrt(rx * rx + ry * ry)
    if d > 1000 then warned[c.key] = nil end
    if not warned[c.key] and d <= C.WARN_M and d > 20 and (rx * dx + ry * dy) / d >= C.WARN_COS then
      warned[c.key] = true
      local text = c.ms and string.format('Камера через %d м · %d км/ч', math.floor(d / 10 + 0.5) * 10, math.floor(c.ms * 3.6 + 0.5))
        or string.format('Камера через %d м', math.floor(d / 10 + 0.5) * 10)
      if notify then pcall(notify, text) end
    end
  end
end

function C.tiles() return tiles end
function C._reset()
  tiles, near, nearAt, warned, clock, active, loading = {}, {}, -1e9, {}, 0, nil, nil
  C.stats.bundled, C.stats.cameras, C.stats.files, C.stats.skipped, C.stats.lastSkip, C.stats.loading = 0, 0, 0, 0, nil, false
  C.stats.reads = 0
end

return C
