# Speed camera data: notice

`cameras_ru.csv`: every speed camera mapped in Russia in OpenStreetMap (`highway=speed_camera` nodes), one snapshot
taken through the Overpass API on 2026-11-29 (about 03:59 UTC), 11750 cameras. Tab-separated, no header, one camera a
line: latitude, longitude, `maxspeed`, `direction` (the tags as mapped; empty where not mapped). Nothing else was
changed or added.

Made with `tools/update_cameras.ps1 RU`, which sends this query:

```text
[out:csv(::lat,::lon,maxspeed,direction;false)][timeout:300];
area["ISO3166-1"="RU"][admin_level=2]->.a;node[highway=speed_camera](area.a);out;
```

© OpenStreetMap contributors. This file is a derived database of OpenStreetMap data and is available under the Open
Database License (ODbL) 1.0: https://opendatacommons.org/licenses/odbl/1-0/. See
https://www.openstreetmap.org/copyright.

The mod reads these files offline; the game requests nothing from OpenStreetMap or Overpass while playing (the window's
download page, opened by the player in their own browser, sends the same query with only the country code).
