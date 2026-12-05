-- Bridge / rail / road spot reporter unit tests (runs under standalone Lua 5.3 / LuaJIT).
local here = debug.getinfo(1, 'S').source:match('^@(.+)[/\\][^/\\]+$') or '.'
package.path = here .. '/../mod/lua/ge/extensions/?.lua;' .. package.path

local passed, failed = 0, 0
local function check(name, ok, msg)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
    io.stderr:write('FAIL: ' .. name .. (msg and (': ' .. msg) or '') .. '\n')
  end
end

-- Stub minimal vec3 / FS / jsonEncode before requiring bridgereport
vec3 = function(x, y, z) return { x = x or 0, y = y or 0, z = z or 0 } end
FS = { fileExists = function(_, _p) return false end, directoryCreate = function() return true end }
jsonEncode = function(t)
  local parts = {}
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local v = t[k]
    local val
    if type(v) == 'string' then
      val = string.format('%q', v):gsub('\n', '\\n')
    elseif type(v) == 'number' or type(v) == 'boolean' then
      val = tostring(v)
    elseif type(v) == 'table' then
      val = '{}'
    else
      val = 'null'
    end
    parts[#parts + 1] = string.format('%q:%s', k, val)
  end
  return '{' .. table.concat(parts, ',') .. '}'
end

local HTTP = require('trafficDriverStyles/http')
local BR = require('trafficDriverStyles/bridgereport')

-- 1. Pure helpers: sanitizeKind, base64Encode, scrub
do
  check('sanitizeKind preserves valid categories and defaults unknown to bridge',
    BR.sanitizeKind('rail') == 'rail' and BR.sanitizeKind('tunnel') == 'tunnel'
    and BR.sanitizeKind('road') == 'road' and BR.sanitizeKind('unknown') == 'bridge')

  check('base64Encode matches RFC 4648 vectors',
    BR.base64Encode('') == ''
    and BR.base64Encode('f') == 'Zg=='
    and BR.base64Encode('fo') == 'Zm8='
    and BR.base64Encode('foobar') == 'Zm9vYmFy')

  local dirty = [[Fail at C:\Users\alice\Desktop\secret\file.lua and /home/alice/mods/x.zip and \\FILESRV\share\a and file:///C:/bob]]
  local clean = BR.scrub(dirty, 'alice')
  check('scrub strips Windows/Unix/UNC/file:// paths and username',
    not clean:find('Users', 1, true)
    and not clean:find('/home/', 1, true)
    and not clean:find('FILESRV', 1, true)
    and not clean:find('file://', 1, true)
    and not clean:find('alice', 1, true))
end

-- 2. blackFrameBlocker distinguishes active world vs mid-teleport/loading
do
  local okStatus = { inOurLevel = true, active = true, terrainRendered = true, anchorId = 'anc1', groundReady = true, loading = false }
  local readyCore = {
    _loadCover = function() return false end,
    heldReason = function() return nil end,
    groundReady = function() return true end,
    _state = function() return { inOurLevel = true, active = true, anchor = 1, block = 2, clock = 50, loadingUntil = 10 } end,
  }
  check('blackFrameBlocker passes when terrain and anchor are active',
    BR.blackFrameBlocker(readyCore, okStatus) == nil)
  check('blackFrameBlocker blocks loading cover and missing ground',
    BR.blackFrameBlocker({ _loadCover = function() return true end }, okStatus) ~= nil
    and BR.blackFrameBlocker(readyCore, { inOurLevel = true, active = true, terrainRendered = false, anchorId = 'a', groundReady = false }) ~= nil
    and BR.blackFrameBlocker(readyCore, { inOurLevel = true, active = true, terrainRendered = true, anchorId = nil, groundReady = true }) ~= nil)
end

-- 3. detectBridgeFixes across all 3 states without leaking paths
do
  package.loaded['beamngEarth/bugreport'] = nil
  _G.beamngEarth_api = nil
  local bf1 = BR.detectBridgeFixes()
  check('detectBridgeFixes returns not_installed when absent',
    bf1.installed == false and bf1.state == 'not_installed' and bf1.version == nil)

  FS.fileExists = function(_, p) return p == '/lua/ge/extensions/beamngEarth/bugreport.lua' end
  _G.beamngEarth_api = { addonOptions = function() return { installed = true, applyBridgeRailFixes = false, version = '1.2.3' } end }
  local bf2 = BR.detectBridgeFixes()
  check('detectBridgeFixes detects installed_disabled with version',
    bf2.installed == true and bf2.state == 'installed_disabled' and bf2.version == '1.2.3')

  package.loaded['beamngEarth/bugreport'] = { VERSION = 'v1.4.0' }
  _G.beamngEarth_api = { addonOptions = function() return { installed = true, applyBridgeRailFixes = true } end }
  local bf3 = BR.detectBridgeFixes()
  check('detectBridgeFixes detects active with bugreport module version',
    bf3.installed == true and bf3.state == 'active' and bf3.version == '1.4.0')
  FS.fileExists = function() return false end
  package.loaded['beamngEarth/bugreport'] = nil
end

-- 4. buildPayload schema + HTTP requestBytes JSON content-type
do
  local p, err = BR.buildPayload({
    lat = 40.7128, lon = -74.006, kind = 'bridge',
    summary = 'C:\\Users\\testuser\\bad seam', note = 'Gap at abutment /Users/testuser/tmp',
    bridgeFixes = { installed = true, state = 'active', version = '1.4.0' },
    headingDeg = 123.456, altM = 12.349, speedMs = 27.777,
    screenshotB64 = BR.base64Encode('JPEGDATA'),
  }, 'testuser')
  check('buildPayload succeeds with valid worker fields and scrubbed text',
    err == nil and p ~= nil
    and p.addonId == 'traffic-driver-styles'
    and p.sourceMod == 'trafficDriverStyles'
    and p.bridgeFixesInstalled == true and p.bridgeFixesState == 'active' and p.bridgeFixesVersion == '1.4.0'
    and p.headingDeg == 123.46 and p.altM == 12.35 and p.speedMs == 27.78
    and p.screenshot == BR.base64Encode('JPEGDATA')
    and not p.summary:find('testuser', 1, true)
    and not p.note:find('testuser', 1, true))

  local _, badErr = BR.buildPayload({ lat = 999, lon = 0 })
  check('buildPayload rejects out-of-range coords', badErr == 'invalid_coords')

  local req = HTTP.requestBytes('POST', 'example.com', '/report', '{"ok":true}', 'TestAgent/1', 'application/json')
  check('http.requestBytes honors application/json contentType and custom UA',
    req:find('Content-Type: application/json\r\n', 1, true) ~= nil
    and req:find('User-Agent: TestAgent/1\r\n', 1, true) ~= nil)
end

-- 5. open() hwTraffic yield + black-frame block + submit() JS post & HTTP fallback
do
  getCurrentLevelIdentifier = function() return 'beamng_earth' end
  beamngEarth_core = {
    status = function()
      return '{ inOurLevel = true, active = true, terrainRendered = true, groundReady = true, anchorId = "anc", player = { lat = 51.5, lon = -0.12, alt = 25 } }'
    end,
    _loadCover = function() return false end,
    _state = function() return { inOurLevel = true, active = true, anchor = 1, block = 2, clock = 10, loadingUntil = 5 } end,
  }
  getPlayerVehicle = function()
    return {
      getVelocity = function() return vec3(0, 20, 0) end,
      getDirectionVector = function() return vec3(0, 1, 0) end,
    }
  end
  core_camera = {
    getPosition = function() return vec3(1, 2, 3) end,
    getForward = function() return vec3(0, 1, 0) end,
  }
  readFile = function() return 'RAWJPEG' end
  createScreenshot2 = function() return true end

  package.loaded['hwTraffic/config'] = { get = function() return { enabled = true } end }
  package.loaded['hwTraffic/real'] = { taken = true, byVid = {}, byTrailer = {} }
  local okYield, yieldReason = BR.open(true)
  check('open(true) yields hotkey when hwTraffic is active', okYield == false and yieldReason == 'hwTraffic_active')
  package.loaded['hwTraffic/config'] = nil
  package.loaded['hwTraffic/real'] = nil

  local sentJs = {}
  BR._setExec(function(js) sentJs[#sentJs + 1] = js; return true end)
  local okOpen = BR.open(true)
  check('open(true) opens bridge report modal when world is ready', okOpen == true and BR.isOpen() == true)
  local okSub, via = BR.submit(10.0)
  check('submit() dispatches fetch() JS post and closes modal',
    okSub == true and via == 'js' and not BR.isOpen()
    and #sentJs == 1 and sentJs[1]:find('beamng-earth-bridge-rail-fixes.yourlocalpcgamer.workers.dev/report', 1, true) ~= nil)

  -- Simulate JS failure -> automatic HTTP port 80 fallback
  local sentBytes = nil
  BR._setSocket({
    select = function(_, w) return {}, w end,
    tcp = function()
      return {
        settimeout = function() end,
        connect = function() return true end,
        send = function(_, data) sentBytes = data; return #data end,
        receive = function() return "HTTP/1.1 200 OK\r\n\r\n{\"ok\":true}", 'closed', nil end,
        close = function() end,
      }
    end,
  })
  BR.onResult(1, false, 'network error', 11.0)
  BR.update(11.1)
  BR.update(11.2)
  check('onResult JS failure falls back to HTTP port 80 and completes toast',
    sentBytes ~= nil and sentBytes:find('Content-Type: application/json', 1, true) ~= nil
    and BR._lastToast() == 'Bridge/road report sent')

  readFile = nil
  createScreenshot2 = nil
end

print(string.format('%d passed, %d failed', passed, failed))
os.exit(failed == 0 and 0 or 1)
