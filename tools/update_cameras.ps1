# Downloads every speed camera (OpenStreetMap highway=speed_camera) of a country into the mod:
#   mod\lua\ge\extensions\trafficDriverStyles\data\cameras_<cc>.csv  (tab-separated: lat, lon, maxspeed, direction)
# The game's Lua cannot reach the internet (BeamNG restricts its sockets and its UI browser), so the data ships with
# the mod; run this now and then to refresh it, or for another country:
#   powershell -File tools\update_cameras.ps1 RU
#   powershell -File tools\update_cameras.ps1 KZ
# Only the country code goes to the server: the public Overpass servers in turn (overpass.openstreetmap.fr is
# white-listed only since late 2026). A busy server is left for the next one, with a growing pause between rounds.
param([string]$Country = 'RU')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$cc = $Country.ToUpper()
if ($cc -notmatch '^[A-Z]{2}$') { throw "a two-letter country code, e.g. RU" }
$dir = Join-Path $root 'mod\lua\ge\extensions\trafficDriverStyles\data'
New-Item -ItemType Directory -Force $dir | Out-Null
$out = Join-Path $dir ("cameras_" + $cc.ToLower() + ".csv")
$q = '[out:csv(::lat,::lon,maxspeed,direction;false)][timeout:300];' +
     "area[`"ISO3166-1`"=`"$cc`"][admin_level=2]->.a;node[highway=speed_camera](area.a);out;"
$tmp = "$out.part"
$servers = @('https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter',
             'https://overpass.private.coffee/api/interpreter')
$lines = @()
$wait = 5
for ($try = 0; $try -lt 24 -and $lines.Count -eq 0; $try++) {
  $uri = $servers[$try % $servers.Count]
  $answered = $false
  try {
    Invoke-WebRequest -UseBasicParsing -Method Post -UserAgent 'TrafficDriverStyles/1.0 (BeamNG mod)' -Body @{ data = $q } `
      -Uri $uri -TimeoutSec 320 -OutFile $tmp
    $answered = $true
  } catch {
    Write-Output "$uri is busy: $($_.Exception.Message)"
  }
  if ($answered) {
    $lines = @(Get-Content $tmp | Where-Object { $_ -match '^-?\d+\.\d+\t-?\d+\.\d+' })
    Remove-Item $tmp
    if ($lines.Count -eq 0) { throw "no cameras came back for $cc (a wrong code?)" }
  } elseif (($try + 1) % $servers.Count -eq 0) {
    Write-Output "all servers busy, next round in $wait s"
    Start-Sleep -Seconds $wait
    $wait = [Math]::Min($wait * 2, 60)
  }
}
if ($lines.Count -eq 0) { throw "all servers are busy, try again later" }
[IO.File]::WriteAllLines($out, $lines, (New-Object Text.UTF8Encoding($false)))
Write-Output "$($lines.Count) cameras for $cc written to $out"
