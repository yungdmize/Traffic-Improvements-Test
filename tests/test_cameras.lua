-- lua tests/test_cameras.lua (from the project folder): real speed cameras, read from CSV files (no request by the game).
package.path = 'mod/lua/ge/extensions/?.lua;' .. package.path

local passed, failed = 0, 0
local function check(name, ok, info)
  if ok then passed = passed + 1 else failed = failed + 1 print('FAIL ' .. name .. (info and (': ' .. tostring(info)) or '')) end
end

local C = require('trafficDriverStyles/cameras')

-- offline only: no network code left in the module, no HTTP client shipped
check('offline: no request functions in the game', C.query == nil and C.js == nil and C.onAnswer == nil
  and C._setExec == nil and C._setSocket == nil and C.ONLINE == nil)
check('offline: no HTTP module', not pcall(require, 'trafficDriverStyles/http'))

-- tiles
local t = C.tilesNear(56.25, 48.23, 3000)
check('tiles near: the player\'s and its neighbours within 3 km', #t >= 1 and #t <= 4, #t)
local hasOwn = false
for _, x in ipairs(t) do if x[1] == 562 and x[2] == 482 then hasOwn = true end end
check('tiles near: includes its own tile', hasOwn)
check('tiles near: one tile in the middle of one', #C.tilesNear(56.25, 48.25, 1000) == 1)

-- parsing
local a = C.parseLine('56.1\t48.2\t60\t90')
check('line: a camera, maxspeed in m/s, direction', a and a.lat == 56.1 and a.lon == 48.2 and math.abs(a.ms - 60 / 3.6) < 1e-9 and a.dir == 90)
check('line: no maxspeed', C.parseLine('56.1\t48.2\t\t').ms == nil)
check('line: RU:rural read as 90 km/h', math.abs(C.parseLine('56.1\t48.2\tRU:rural\t').ms * 3.6 - 90) < 1e-6)
check('line: silly maxspeed dropped', C.parseLine('56.1\t48.2\t500\t').ms == nil)
check('line: not a camera (header, blank, out of range, commas)', C.parseLine('@lat\t@lon\tmaxspeed') == nil
  and C.parseLine('') == nil and C.parseLine('91\t0\t60') == nil and C.parseLine('56.1,48.2,60') == nil and C.parseLine(nil) == nil)
local list, cut = C.parseCsv('@lat\t@lon\n56.1\t48.2\t60\t\r\nbad\n56.2\t48.3\t\t\n')
check('csv: the cameras, the rest left out', #list == 2 and not cut, #list)
list, cut = C.parseCsv('1\t1\n2\t2\n3\t3\n', 2)
check('csv: at most maxRows, cut short told', #list == 2 and cut)

-- the camera ahead of a car
local cams = { { x = 200, y = 0, ms = 60 / 3.6, key = 'a' }, { x = 100, y = 80, key = 'b' }, { x = -50, y = 0, key = 'c' } }
local cam, d = C.ahead(cams, 0, 0, 1, 0, 300)
check('ahead: the one on the car\'s way', cam and cam.key == 'a' and d == 200)
check('ahead: out of look', C.ahead(cams, 0, 0, 1, 0, 150) == nil)
check('ahead: a camera off to the side is not the car\'s', C.ahead({ cams[2] }, 0, 0, 1, 0, 300) == nil)
local cp, dp = C.ahead(cams, 210, 0, 1, 0, 300)
check('ahead: still at it just past it', cp and cp.key == 'a' and dp == -10)
check('ahead: well past it', C.ahead({ cams[1] }, 240, 0, 1, 0, 300) == nil)
check('ahead: the one behind is not', C.ahead({ cams[3] }, 0, 0, 1, 0, 300) == nil)
-- the cap there
check('cap: normal +9 over the camera\'s limit', math.abs(C.capAt('normal', 60 / 3.6, 90 / 3.6) * 3.6 - 69) < 1e-6)
check('cap: reckless +15, road limit when the camera has none', math.abs(C.capAt('reckless', nil, 90 / 3.6) * 3.6 - 105) < 1e-6)
check('cap: calm at the limit', math.abs(C.capAt('calm', 60 / 3.6, 90 / 3.6) * 3.6 - 60) < 1e-6)
check('cap: nothing known', C.capAt('normal', nil, nil) == nil)

-- the files (a stand-in for the game's file system) and BeamNG.Earth's api (1 degree = 111320 m)
local lat0, lon0 = 56.25, 48.25
local camLon = lon0 + 300 / (111320 * math.cos(math.rad(lat0)))
local api = { pose = function() return { lat = lat0, lon = lon0 } end,
  toGame = function(lat, lon) return (lon - lon0) * 111320 * math.cos(math.rad(lat0)), (lat - lat0) * 111320, 0 end,
  rebasing = function() return false end }
local DATA = C.DATA_DIR .. 'cameras_ru.csv'
local files, sizes, reads = {}, {}, {}
local function setFiles()
  C._setFiles(function(p) reads[#reads + 1] = p return files[p] end, function(dir)
    local out = {}
    for p in pairs(files) do if p:sub(1, #dir) == dir and not p:sub(#dir + 1):find('/') then out[#out + 1] = p end end
    return out
  end, function(p) return sizes[p] end)
end
local function reset()
  C._reset()
  files, sizes, reads = {}, {}, {}
  C.BATCH_LINES, C.MAX_USER_FILES, C.MAX_FILE_BYTES, C.MAX_ROWS = 2000, 8, 8 * 1024 * 1024, 200000
  lat0, lon0 = 56.25, 48.25
  setFiles()
end
local function loadAll(api_)
  for _ = 1, 1000 do
    C.update(3, api_)
    if not C.stats.loading then return end
  end
end

-- the shipped data: read on the first frames, the cameras near the player in game coordinates
reset()
files[DATA] = string.format('%.7f\t%.7f\tRU:rural\t\n%.7f\t%.7f\t\t\n10.0\t10.0\t60\t\n', lat0, camLon, lat0 + 0.001, lon0)
C.update(0.1, api)
check('shipped: read', C.stats.bundled == 3 and C.stats.files == 1 and not C.stats.loading, C.stats.bundled)
check('shipped: the cameras near the player', #C.near() == 2, #C.near())
local near300
for _, k in ipairs(C.near()) do if k.ms then near300 = k end end
check('shipped: in game coordinates, its limit', near300 and math.abs(near300.x - 300) < 1 and math.abs(near300.y) < 1
  and math.abs(near300.ms * 3.6 - 90) < 1e-6)
check('shipped: read once', #reads == 1)
C.update(3, api)
check('shipped: not read again each frame', #reads == 1)

-- only the tiles round the player are held
local before = 0
for _ in pairs(C.tiles()) do before = before + 1 end
check('tiles: the player\'s neighbourhood only', before >= 1 and before <= 9 and C.tiles()['562_482'] ~= nil, before)
lat0, lon0 = 50.05, 30.05
C.update(3, api)
check('tiles: the ones left behind dropped', C.tiles()['562_482'] == nil and C.tiles()['500_300'] ~= nil)
check('tiles: no cameras there', #C.near() == 0)
lat0, lon0 = 56.25, 48.25
C.update(3, api)
check('tiles: back again, from the data in memory (no reading)', #C.near() == 2 and #reads == 1)

-- the player told once
local told = {}
C.warnPlayer(0, 0, 1, 0, function(s) told[#told + 1] = s end)
C.warnPlayer(10, 0, 1, 0, function(s) told[#told + 1] = s end)
check('player warned once of the camera ahead', #told == 1 and told[1]:find('300') and told[1]:find('90'), told[1])
C.warnPlayer(0, 0, -1, 0, function(s) told[#told + 1] = s end)
check('not for one behind', #told == 1)

-- bounded batches: BATCH_LINES lines a frame; nothing in use until the reading is complete
reset()
C.BATCH_LINES = 2
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon):rep(5)
C.update(3, api)
check('batches: not complete after one frame', C.stats.loading and #C.near() == 0 and C.stats.bundled == 0)
C.update(3, api)
check('batches: still reading', C.stats.loading)
C.update(3, api)
check('batches: complete on the third frame (5 lines, 2 a frame)', not C.stats.loading and C.stats.bundled == 5 and #C.near() == 5,
  C.stats.bundled)

-- the user's folder, read again by C.reload: the data in use stays until the new reading is complete
reset()
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
loadAll(api)
files[C.USER_DIR .. 'interpreter'] = string.format('%.7f\t%.7f\t50\t\n', lat0 + 0.001, lon0)   -- (any name)
C.update(3, api)
check('reload: nothing new before a reload', #C.near() == 1 and C.stats.bundled == 1)
C.BATCH_LINES = 1
C.reload()
C.update(3, api)
check('reload: the old data in use while reading', C.stats.loading and #C.near() == 1)
loadAll(api)
check('reload: the user\'s file read, swapped in when complete', C.stats.bundled == 2 and C.stats.files == 2 and #C.near() == 2)

-- an invalid user file is left out; the rest still read
reset()
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
files[C.USER_DIR .. 'a_page.html'] = '<!doctype html><p>busy</p>'
loadAll(api)
check('invalid: a file with no cameras left out', C.stats.bundled == 1 and C.stats.files == 1 and C.stats.skipped == 1
  and C.stats.lastSkip:find('a_page.html: no cameras', 1, true), C.stats.lastSkip)
-- an unreadable one
reset()
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
C._setFiles(function(p) if p:find('broken') then error('read error') end return files[p] end, function(dir)
  if dir == C.USER_DIR then return { C.USER_DIR .. 'broken.csv' } end
  return { DATA }
end)
loadAll(api)
check('invalid: an unreadable file left out', C.stats.bundled == 1 and C.stats.skipped == 1 and C.stats.lastSkip:find('unreadable'))

-- caps: files, bytes, rows
reset()
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
for i = 1, 10 do files[string.format('%sf%02d.csv', C.USER_DIR, i)] = string.format('%.7f\t%.7f\t60\t\n', lat0, lon0 + i * 1e-4) end
loadAll(api)
check('cap: at most MAX_USER_FILES of the user\'s', C.stats.files == 1 + 8 and C.stats.skipped == 2 and C.stats.bundled == 9,
  C.stats.files .. ' ' .. C.stats.skipped)
check('cap: the ones over it not even read', #reads == 9, #reads)

reset()
C.MAX_FILE_BYTES = 100
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
files[C.USER_DIR .. 'big_by_size.csv'] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
sizes[C.USER_DIR .. 'big_by_size.csv'] = 101
files[C.USER_DIR .. 'big_by_text.csv'] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon):rep(10)
loadAll(api)
check('cap: a file over MAX_FILE_BYTES (its size) left out, not read', C.stats.bundled == 1 and C.stats.skipped == 2)
local readBig = false
for _, p in ipairs(reads) do if p:find('big_by_size') then readBig = true end end
check('cap: ... the one known too big by its size not read at all', not readBig)

reset()
C.MAX_ROWS = 5
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon):rep(3)
files[C.USER_DIR .. 'more.csv'] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon):rep(3)
files[C.USER_DIR .. 'two.csv'] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon):rep(2)
loadAll(api)
check('cap: a file taking the total over MAX_ROWS left out whole, the others kept', C.stats.bundled == 5
  and C.stats.skipped == 1 and C.stats.lastSkip:find('more.csv', 1, true), C.stats.bundled .. ' ' .. tostring(C.stats.lastSkip))

-- a reading with everything left out: no cameras, nothing breaks
reset()
files[C.USER_DIR .. 'junk'] = 'nothing here'
loadAll(api)
check('nothing valid: no cameras, no error', C.stats.bundled == 0 and #C.near() == 0 and C.stats.skipped == 1)

-- no api (BeamNG.Earth not ready): the files still read, nothing worked out
reset()
files[DATA] = string.format('%.7f\t%.7f\t60\t\n', lat0, camLon)
C.update(0.1, nil)
check('no api: read, no near cameras', C.stats.bundled == 1 and #C.near() == 0)

-- the download link: only the country code goes out, encoded; bad codes give nothing
local url = C.downloadUrl('de')
check('download: overpass url', url and url:sub(1, #C.OVERPASS[1] + 6) == C.OVERPASS[1] .. '?data=')
check('download: not the white-listed-only server', url and not url:find('openstreetmap.fr', 1, true))
check('download: another server', (C.downloadUrl('de', C.OVERPASS[2]) or ''):sub(1, #C.OVERPASS[2]) == C.OVERPASS[2])
local page = C.downloadPage('de', 'C:/Users/x/cameras')
check('page: html', page and page:sub(1, 15) == '<!doctype html>')
local nLinks = 0
for _ in (page or ''):gmatch('<li><a href=') do nLinks = nLinks + 1 end
check('page: a link per server', nLinks == #C.OVERPASS, nLinks)
check('page: every server tried', page and select(2, page:gsub('"https://[^"]+%?data=', '')) == #C.OVERPASS * 2)
check('page: saves cameras_DE.csv', page and page:find('cameras_"+CC+".csv', 1, true) and page:find('CC="DE"', 1, true))
check('page: the folder named', page and page:find('C:/Users/x/cameras', 1, true) ~= nil)
check('page: bad code refused', C.downloadPage('xyz') == nil and C.downloadPage(nil) == nil)
check('download: the country in the query', url and url:find('%%22DE%%22', 1) ~= nil, url)
check('download: speed cameras asked', url and url:find('speed_camera', 1, true) ~= nil)
check('download: no raw spaces or quotes', url and not url:find('[ "%[%]]'))
check('download: bad codes refused', C.downloadUrl('D') == nil and C.downloadUrl('DE1') == nil
  and C.downloadUrl(nil) == nil and C.downloadUrl('1A') == nil)

print(string.format('%d passed, %d failed', passed, failed))
os.exit(failed == 0 and 0 or 1)
