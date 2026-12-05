-- Traffic Driver Styles: BeamNG.Earth bridge, rail, tunnel, and road spot reporter.
-- Opened via Ctrl+Alt+B (yields to hwTraffic when active) or the "Report bridge / road issue" button in the O window.
-- Guards against mid-teleport black frames, scrubs OS paths/usernames, detects Bridge Fixes telemetry, attaches a
-- JPEG screenshot, and posts non-blockingly via be:queueJS HTTPS fetch with plain-HTTP http.lua fallback.
local HTTP = require('trafficDriverStyles/http')
local SP = require('trafficDriverStyles/spawning')

local BR = {}

BR.LEVEL_ID = 'beamng_earth'
BR.ADDON_ID = 'traffic-driver-styles'
BR.SOURCE_MOD = 'trafficDriverStyles'
BR.ADDON_VERSION = '1.0.0'
BR.COLLECTOR_URL = 'https://beamng-earth-bridge-rail-fixes.yourlocalpcgamer.workers.dev/report'
BR.HTTP_HOST = 'beamng-earth-bridge-rail-fixes.yourlocalpcgamer.workers.dev'
BR.HTTP_PATH = '/report'
BR.SHOT_DIR = '/trafficDriverStyles/bridge_reports/'
BR.MAX_SUMMARY_CHARS = 200
BR.MAX_NOTE_CHARS = 2000
BR.MAX_SCREENSHOT_BYTES = math.floor(1.5 * 1024 * 1024)
BR.CATEGORIES = {
  { 'bridge', 'Bridge' },
  { 'rail', 'Rail' },
  { 'tunnel', 'Tunnel' },
  { 'road', 'Road' },
}

local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

local win = nil
local reqSeq = 0
local activeHttp = nil
local pendingBrowser = {}
local lastToast = nil
local shotSeq = 0
local socketLib = nil
local jsExecFn = nil

local function notify(msg)
  lastToast = tostring(msg)
  local api = rawget(_G, 'beamngEarth_api')
  if api and type(api.notify) == 'function' then
    local ok = pcall(api.notify, lastToast, 5)
    if ok then return end
  end
  local um = rawget(_G, 'ui_message')
  if type(um) == 'function' then
    pcall(um, lastToast, 5, 'trafficDriverStyles')
  end
end

function BR._lastToast() return lastToast end
function BR._setSocket(s) socketLib = s end
function BR._setExec(fn) jsExecFn = fn end

local function getSocketLib()
  if socketLib == nil then
    local ok, s = pcall(require, 'socket')
    socketLib = ok and s or false
  end
  return socketLib or nil
end

local function execJs(js)
  if jsExecFn then return jsExecFn(js) end
  local beObj = rawget(_G, 'be')
  if beObj and type(beObj.queueJS) == 'function' then
    local ok = pcall(beObj.queueJS, beObj, js)
    if ok then return true end
  end
  if beObj and type(beObj.executeJS) == 'function' then
    local ok = pcall(beObj.executeJS, beObj, js)
    if ok then return true end
  end
  return false
end

-- Pure: sanitize report kind.
function BR.sanitizeKind(v)
  if v == 'bridge' or v == 'rail' or v == 'tunnel' or v == 'road' then return v end
  return 'bridge'
end

-- Pure: base64 encode binary string (no bit-lib dependency).
function BR.base64Encode(data)
  if type(data) ~= 'string' or #data == 0 then return '' end
  local out = {}
  local n = #data
  for i = 1, n, 3 do
    local b1 = data:byte(i)
    local b2 = (i + 1 <= n) and data:byte(i + 1) or 0
    local b3 = (i + 2 <= n) and data:byte(i + 2) or 0
    local v = b1 * 65536 + b2 * 256 + b3
    local c1 = math.floor(v / 262144) % 64 + 1
    local c2 = math.floor(v / 4096) % 64 + 1
    local c3 = math.floor(v / 64) % 64 + 1
    local c4 = v % 64 + 1
    out[#out + 1] = B64:sub(c1, c1)
      .. B64:sub(c2, c2)
      .. ((i + 1 <= n) and B64:sub(c3, c3) or '=')
      .. ((i + 2 <= n) and B64:sub(c4, c4) or '=')
  end
  return table.concat(out)
end

-- Pure: scrub OS file paths, URIs, UNC paths, env paths, and active username from strings.
function BR.scrub(s, user)
  if type(s) ~= 'string' then return '' end
  local t = s:gsub('[%z\1-\8\11\12\14-\31]', ' ')
  t = t:gsub('file:///?[^%s"\'`<>%(%)%[%]{},;]+', '<path>')
  t = t:gsub('\\\\[A-Za-z0-9_%.%$%-]+\\[A-Za-z0-9_%.%$%-]+\\?[^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  t = t:gsub('%%[Uu][Ss][Ee][Rr][Pp][Rr][Oo][Ff][Ii][Ll][Ee]%%[\\/][^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  t = t:gsub('%%[Aa][Pp][Pp][Dd][Aa][Tt][Aa]%%[\\/][^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  t = t:gsub('%%[Ll][Oo][Cc][Aa][Ll][Aa][Pp][Pp][Dd][Aa][Tt][Aa]%%[\\/][^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  t = t:gsub('[A-Za-z]:[\\/][^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  for _, root in ipairs({ 'Users', 'home', 'root', 'tmp', 'var/folders', 'private/var' }) do
    t = t:gsub('/' .. root .. '/[^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  end
  t = t:gsub('~[\\/][^%s"\'`<>|%*%?,;%)}%]]*', '<path>')
  if type(user) == 'string' and #user >= 2 then
    local esc = user:gsub('([%(%)%.%%%+%-%*%?%[%]%^%$])', '%%%1')
    t = t:gsub(esc, '<user>')
  end
  return t
end

-- Pure: guard genuine mid-teleport black frames and unrendered world states.
function BR.blackFrameBlocker(core, stStatus)
  if type(stStatus) == 'table' then
    if stStatus.inOurLevel == false or stStatus.active == false then
      return 'Wait for world to activate before reporting'
    end
    if stStatus.terrainRendered == false then
      return 'Wait for terrain rendering before reporting'
    end
    if stStatus.anchorId == nil then
      return 'Wait for world anchor before reporting'
    end
    if stStatus.groundReady == false or stStatus.loading == true then
      return 'Wait for terrain to finish loading before reporting'
    end
  end
  if core then
    if type(core._loadCover) == 'function' then
      local okC, cover = pcall(core._loadCover)
      if okC and cover == true then return 'Wait for teleport loading cover before reporting' end
    end
    if type(core.heldReason) == 'function' then
      local okH, held = pcall(core.heldReason)
      if okH and (held == 'loading' or held == 'ground') then return 'Wait for teleport terrain before reporting' end
    end
    if type(core.groundReady) == 'function' then
      local okG, ready = pcall(core.groundReady)
      if okG and ready == false then return 'Wait for terrain to finish loading before reporting' end
    end
    if type(core._state) == 'function' then
      local okR, rawSt = pcall(core._state)
      if okR and type(rawSt) == 'table' then
        if rawSt.inOurLevel == false or rawSt.active == false then
          return 'Wait for world to activate before reporting'
        end
        local pend = (type(rawSt.pending) == 'table' and rawSt.pending.purpose)
          or (type(stStatus) == 'table' and stStatus.pending)
        if pend == 'teleport' or pend == 'resync' or rawSt.loadingFault ~= nil then
          return 'Wait for teleport terrain before reporting'
        end
        if rawSt.placeFrames ~= nil or rawSt.teleportRetry ~= nil
            or rawSt.floorZ ~= nil or rawSt.randomStart ~= nil
            or rawSt.anchor == nil or rawSt.block == nil then
          return 'Wait for terrain placement before reporting'
        end
        if type(rawSt.clock) == 'number' and type(rawSt.loadingUntil) == 'number'
            and rawSt.clock < rawSt.loadingUntil then
          return 'Wait for teleport loading cover before reporting'
        end
      end
    elseif type(stStatus) == 'table' and (stStatus.pending == 'teleport' or stStatus.pending == 'resync') then
      return 'Wait for teleport terrain before reporting'
    end
  end
  return nil
end

local function cleanVersion(v)
  if type(v) ~= 'string' then return nil end
  return v:match('^v?([0-9]+%.[0-9]+%.[0-9]+[%w%.%-]*)$')
end

-- Deterministic dual-layer Bridge Fixes detection (booleans + version string only; zero local paths).
function BR.detectBridgeFixes()
  local pkg = rawget(_G, 'package')
  local loaded = pkg and type(pkg.loaded) == 'table' and pkg.loaded['beamngEarth/bugreport'] or nil
  local exts = rawget(_G, 'extensions')
  local extMod = type(exts) == 'table' and rawget(exts, 'beamngEarth_bugreport') or nil
  local gMod = rawget(_G, 'beamngEarth_bugreport')
  local br = (type(loaded) == 'table' and loaded)
    or (type(extMod) == 'table' and extMod)
    or (type(gMod) == 'table' and gMod)
    or nil

  local fsObj = rawget(_G, 'FS')
  local filePresent = false
  if fsObj and type(fsObj.fileExists) == 'function' then
    local okF, exists = pcall(fsObj.fileExists, fsObj, '/lua/ge/extensions/beamngEarth/bugreport.lua')
    filePresent = okF and exists == true
  end

  local api = rawget(_G, 'beamngEarth_api')
  local opts = nil
  if type(api) == 'table' and type(api.addonOptions) == 'function' then
    local okO, got = pcall(api.addonOptions, 'beamng-earth-bridge-rail-fixes')
    if okO and type(got) == 'table' then opts = got end
  end

  local installed = (br ~= nil) or filePresent or (opts ~= nil and opts.installed == true)
  local state = 'not_installed'
  if installed then
    if opts and (opts.applyBridgeRailFixes == false or opts.enabled == false) then
      state = 'installed_disabled'
    else
      state = 'active'
    end
  end
  local brVer = br and (br.VERSION or br.ADDON_VERSION) or nil
  local optsVer = opts and (opts.version or opts.addonVersion) or nil
  local version = installed and (cleanVersion(brVer) or cleanVersion(optsVer)) or nil
  return { installed = installed, state = state, version = version }
end

local function round2(v)
  local n = tonumber(v)
  if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
  return math.floor(n * 100 + 0.5) / 100
end

local function userName()
  return os.getenv and (os.getenv('USERNAME') or os.getenv('USER')) or nil
end

-- Pure: construct Cloudflare Worker report payload matching worker.js schema.
function BR.buildPayload(opts, user)
  opts = type(opts) == 'table' and opts or {}
  local lat, lon = tonumber(opts.lat), tonumber(opts.lon)
  if not (lat and lon and lat >= -90 and lat <= 90 and lon >= -180 and lon <= 180) then
    return nil, 'invalid_coords'
  end
  local kind = BR.sanitizeKind(opts.kind)
  local u = user or userName()
  local summary = BR.scrub(opts.summary or string.format('In-game %s report @ %.5f, %.5f', kind, lat, lon), u):sub(1, BR.MAX_SUMMARY_CHARS)
  local note = BR.scrub(opts.note or '', u):sub(1, BR.MAX_NOTE_CHARS)
  if note == '' then note = 'Submitted from Traffic Driver Styles bridge/road reporter.' end

  local bf = opts.bridgeFixes or BR.detectBridgeFixes()
  local payload = {
    lat = lat,
    lon = lon,
    kind = kind,
    summary = summary,
    note = note,
    addonId = BR.ADDON_ID,
    sourceMod = BR.SOURCE_MOD,
    earthVersion = type(opts.earthVersion) == 'string' and opts.earthVersion:sub(1, 64) or nil,
    addonVersion = BR.ADDON_VERSION,
    bridgeFixesInstalled = bf.installed == true,
    bridgeFixesState = bf.state or 'not_installed',
    bridgeFixesVersion = bf.version,
    headingDeg = round2(opts.headingDeg),
    altM = round2(opts.altM),
    speedMs = round2(opts.speedMs),
    anchorId = opts.anchorId and BR.scrub(tostring(opts.anchorId), u):sub(1, 128) or nil,
    camera = opts.camera,
  }
  if type(opts.screenshotB64) == 'string' and #opts.screenshotB64 > 0 then
    payload.screenshot = opts.screenshotB64
  end
  return payload
end

-- Pure: build non-blocking UI browser fetch() JS call.
function BR.jsPost(id, jsonBody, url)
  local encBody = string.format('%q', jsonBody):gsub('\n', '\\n'):gsub('\r', '\\r')
  local encUrl = string.format('%q', url or BR.COLLECTOR_URL)
  return string.format([[(function(){
var ctl=(typeof AbortController!=='undefined')?new AbortController():null;
var tm=setTimeout(function(){if(ctl)ctl.abort();},20000);
function done(ok,msg){try{bngApi.engineLua('if trafficDriverStyles and trafficDriverStyles.onBridgeReportResult then trafficDriverStyles.onBridgeReportResult(%d,'+(ok?'true':'false')+','+bngApi.serializeToLua(String(msg||''))+') end');}catch(e){}}
fetch(%s,{method:'POST',headers:{'Content-Type':'application/json'},body:%s,signal:ctl?ctl.signal:undefined})
.then(function(r){clearTimeout(tm);return r.text().then(function(t){if(!r.ok)throw new Error('HTTP '+r.status+': '+t.slice(0,120));done(true,t);});})
.catch(function(e){clearTimeout(tm);done(false,String(e&&e.message||e).slice(0,160));});
})();]], id, encUrl, encBody)
end

local function readCoreStatus()
  local core = rawget(_G, 'beamngEarth_core')
  if not (core and type(core.status) == 'function') then return core, nil end
  local okS, raw = pcall(core.status)
  if not (okS and type(raw) == 'string') then return core, nil end
  local fn = loadstring('return ' .. raw)
  if not fn then return core, nil end
  local okT, st = pcall(fn)
  return core, (okT and type(st) == 'table') and st or nil
end

local function readShotBase64(shotFile)
  if type(shotFile) ~= 'string' then return nil end
  local rf = rawget(_G, 'readFile')
  local raw = nil
  if type(rf) == 'function' then
    local ok, data = pcall(rf, shotFile)
    if ok and type(data) == 'string' then raw = data end
  end
  if not raw then
    local okF, f = pcall(io.open, shotFile, 'rb')
    if okF and f then raw = f:read('*a'); f:close() end
  end
  if type(raw) == 'string' and #raw > 0 and #raw <= BR.MAX_SCREENSHOT_BYTES then
    return BR.base64Encode(raw)
  end
  return nil
end

function BR.open(fromHotkey)
  if fromHotkey and SP.hwTrafficActive() then
    return false, 'hwTraffic_active'
  end
  local lvlFn = rawget(_G, 'getCurrentLevelIdentifier')
  if type(lvlFn) == 'function' and lvlFn() ~= BR.LEVEL_ID then
    notify('Bridge/road reports are available on BeamNG.Earth only')
    return false, 'not_in_level'
  end

  local core, stStatus = readCoreStatus()
  local lat, lon, altM, anchorId, earthVer = nil, nil, nil, nil, nil
  if stStatus then
    if type(stStatus.player) == 'table' then
      lat, lon = stStatus.player.lat, stStatus.player.lon
      altM = stStatus.player.alt or stStatus.player.altM
    end
    anchorId = stStatus.anchorId
  end
  local api = rawget(_G, 'beamngEarth_api')
  if api and type(api.pose) == 'function' then
    local okP, p = pcall(api.pose)
    if okP and type(p) == 'table' then
      lat, lon, altM = lat or p.lat, lon or p.lon, altM or p.alt
    end
  end
  if api and type(api.earthVersion) == 'function' then
    local okV, ver = pcall(api.earthVersion)
    if okV and type(ver) == 'string' then earthVer = ver end
  end
  if type(lat) ~= 'number' or type(lon) ~= 'number' then
    notify('Wait for BeamNG.Earth coordinates before reporting')
    return false, 'no_coords'
  end

  local blocker = BR.blackFrameBlocker(core, stStatus)
  if blocker then
    notify(blocker)
    return false, blocker
  end

  local headingDeg, speedMs = nil, nil
  local veh = getPlayerVehicle and getPlayerVehicle(0)
  if veh then
    local okV, v = pcall(veh.getVelocity, veh)
    local okD, d = pcall(veh.getDirectionVector, veh)
    if okV and v then speedMs = math.sqrt((v.x or 0) ^ 2 + (v.y or 0) ^ 2 + (v.z or 0) ^ 2) end
    if okD and d then headingDeg = math.deg(math.atan2(d.x or 0, d.y or 0)) % 360 end
  end

  local cam = nil
  local cc = rawget(_G, 'core_camera')
  if cc and cc.getPosition then
    local okC, cp = pcall(cc.getPosition)
    local okF, cf = cc.getForward and pcall(cc.getForward) or false, nil
    if okC and cp then
      cam = {
        pos = { round2(cp.x), round2(cp.y), round2(cp.z) },
        forward = (okF and cf) and { round2(cf.x), round2(cf.y), round2(cf.z) } or nil,
      }
    end
  end

  shotSeq = shotSeq + 1
  local shotFile = nil
  local shotFn = rawget(_G, 'createScreenshot2')
  if type(shotFn) == 'function' then
    if FS and FS.directoryCreate then pcall(FS.directoryCreate, FS, BR.SHOT_DIR, true) end
    local rel = BR.SHOT_DIR .. 'shot_' .. tostring(shotSeq)
    if pcall(shotFn, { filename = rel, writeJPG = true, superSampling = 1 }) then
      shotFile = rel .. '.jpg'
    end
  end

  win = {
    open = true,
    kind = 'bridge',
    note = '',
    lat = lat,
    lon = lon,
    altM = altM,
    headingDeg = headingDeg,
    speedMs = speedMs,
    anchorId = anchorId,
    earthVersion = earthVer or (core and core.MOD_VERSION) or nil,
    camera = cam,
    shotFile = shotFile,
    buf = nil,
  }
  return true
end

function BR.isOpen() return win ~= nil and win.open == true end
function BR.close() win = nil end
function BR._win() return win end

local function startHttpFallback(jsonBody, clock)
  local sock = getSocketLib()
  if not sock then return false, 'no LuaSocket' end
  local h, err = HTTP.start(sock, BR.HTTP_HOST, 80, 'POST', BR.HTTP_PATH, jsonBody, clock, 'application/json',
    'TrafficDriverStyles/' .. BR.ADDON_VERSION .. ' (BeamNG mod)')
  if not h then return false, err end
  activeHttp = { h = h }
  return true
end

function BR.submit(clock)
  local w = win
  if not w then return false, 'not_open' end
  local shotB64 = readShotBase64(w.shotFile)
  local payload, err = BR.buildPayload({
    lat = w.lat,
    lon = w.lon,
    kind = w.kind,
    note = w.note,
    earthVersion = w.earthVersion,
    headingDeg = w.headingDeg,
    altM = w.altM,
    speedMs = w.speedMs,
    anchorId = w.anchorId,
    camera = w.camera,
    screenshotB64 = shotB64,
  })
  if not payload then
    notify('Could not build report: ' .. tostring(err))
    return false, err
  end
  local okEnc, jsonBody = pcall(jsonEncode, payload)
  if not (okEnc and type(jsonBody) == 'string') then
    notify('Could not encode report JSON')
    return false, 'json_encode'
  end

  reqSeq = reqSeq + 1
  local id = reqSeq
  win = nil
  local sentJs = execJs(BR.jsPost(id, jsonBody, BR.COLLECTOR_URL))
  if sentJs then
    pendingBrowser[id] = { jsonBody = jsonBody, started = clock or 0 }
    notify('Sending ' .. payload.kind .. ' report...')
    return true, 'js'
  end
  local okH, errH = startHttpFallback(jsonBody, clock)
  if okH then
    notify('Sending ' .. payload.kind .. ' report (HTTP)...')
    return true, 'http'
  end
  notify('Report failed: ' .. tostring(errH))
  return false, errH
end

function BR.onResult(id, ok, msg, clock)
  local entry = pendingBrowser[id]
  pendingBrowser[id] = nil
  if ok then
    local issueNum = type(msg) == 'string' and msg:match('"issueNumber"%s*:%s*(%d+)')
    if issueNum then
      notify('Bridge/road report sent (#' .. issueNum .. ')')
    else
      notify('Bridge/road report sent')
    end
    return true
  end
  if entry and entry.jsonBody then
    local okH = startHttpFallback(entry.jsonBody, clock)
    if okH then return true end
  end
  notify('Report send failed: ' .. tostring(msg or 'unknown'))
  return false
end

function BR.update(clock)
  if not activeHttp then return end
  local st, status, _body = HTTP.step(activeHttp.h, clock or 0)
  if st == 'pending' then return end
  activeHttp = nil
  if st == 'done' and status and status >= 200 and status < 300 then
    notify('Bridge/road report sent')
  else
    notify('Report send failed (HTTP ' .. tostring(status or 'err') .. ')')
  end
end

function BR.draw(im, clock)
  local w = win
  if not (w and w.open and im) then return end
  local keep = im.BoolPtr(true)
  im.SetNextWindowSize(im.ImVec2(420, 0), im.Cond_Appearing)
  if im.Begin('Report bridge / road issue##tdsBridgeReport', keep, im.WindowFlags_AlwaysAutoResize) then
    im.Text(string.format('Location: %.5f, %.5f', w.lat, w.lon))
    for i, c in ipairs(BR.CATEGORIES) do
      if i > 1 then im.SameLine() end
      local hit = im.Button((w.kind == c[1] and '> ' or '') .. c[2] .. '##tds_br_' .. c[1])
      if hit then w.kind = c[1] end
    end
    if not w.buf and im.ArrayChar then w.buf = im.ArrayChar(BR.MAX_NOTE_CHARS + 1, '') end
    if w.buf and im.InputTextMultiline then
      im.InputTextMultiline('##tdsBridgeNote', w.buf, BR.MAX_NOTE_CHARS + 1, im.ImVec2(-1, 90))
      local okFfi, ffi = pcall(require, 'ffi')
      if okFfi and ffi and ffi.string then w.note = ffi.string(w.buf) end
    end
    im.TextDisabled(w.shotFile and 'Screenshot attached (auto-scrubbed)' or 'No screenshot available')
    if im.Button('Send report##tds_br_send') then
      BR.submit(clock)
    end
    im.SameLine()
    if im.Button('Cancel##tds_br_cancel') then
      BR.close()
    end
  end
  im.End()
  if not keep[0] then BR.close() end
end

return BR
