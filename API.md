# Traffic Driver Styles API (version 1)

For another traffic mod that draws and drives its own cars (written for hwTraffic, DeRamp/beamng-earth-traffic), so
the same calm, normal and reckless drivers show up at every distance. Nothing of either mod's code moves into the
other: each one calls the other's functions, guarded, and works the same without it.

The API never takes a car over. The calling mod keeps speed, route, lane changes and respawns; Traffic Driver Styles
gives it a driver and, in its physics cars, the in-car helpers that need no one at the wheel.

```lua
local tds = rawget(_G, 'trafficDriverStyles')
local api = tds and tds.api
if api and api.version >= 1 and api.enabled() then ... end
```

All calls are safe to make through `pcall`. Version 1 functions:

| Call | Returns | What it is |
|---|---|---|
| `api.enabled()` | bool | the mod is switched on (its window) |
| `api.driver(rnd, info)` | driver | a new driver. `rnd()` returns [0, 1) and is the caller's own, so a seeded one keeps its runs repeatable. `info` is the car's configuration data (`Power`, `Weight`, ...) or nil. With the player's "match cars" setting on, a hot car mostly gets a reckless driver and a heavy one a calm driver, as in the game's traffic. |
| `api.model(driver)` | `{ v0f, T, politeness, keepRight }` | the driver in car-following terms (IDM and MOBIL), below |
| `api.equip(vid, driver)` | bool | puts the in-car helpers into a physics car the caller drives. It is not done for one of this mod's own cars. |
| `api.unequip(vid)` | bool | takes them out again. Call this when the car is parked, deleted or driven another way. |
| `api.amount()` | `{ enabled, share }` | BeamNG.Earth's adaptive traffic amount here, as a share (0..1) of the player's own amount. It is `1` with adaptive traffic off or without BeamNG.Earth. |

## The driver

`{ style = 'calm' | 'normal' | 'reckless', aggression, under, overRoad, overTown, keepLeft, lanePref }`

| Field | Meaning |
|---|---|
| `aggression` | the game AI's `ai.setAggression` value for this driver |
| `under` | calm drivers: the share under the limit |
| `overRoad`, `overTown` | normal drivers: m/s over the limit on roads and in town |
| `keepLeft` | a reckless driver who keeps to the inner lane |
| `lanePref` | 0 is the outer lane, 1 the inner one |

## The model's terms

| Field | Meaning | calm | normal | reckless |
|---|---|---|---|---|
| `v0f` | desired speed as a share of the posted limit | 0.94-1.00 | 1.04-1.19 | 1.15-1.30 (by aggression) |
| `T` | factor on the model's own time gap | 1.25 | 1.0 | 0.7 |
| `politeness` | MOBIL politeness | 0.5 | 0.3 | 0.05 |
| `keepRight` | pull toward the outer lane (negative: the inner lane) | 0.3 | 0.1 | 0, keep-left -0.2 |

The numbers live in `styles.lua` (`S.MODEL`) and change with this mod. The caller applies them on top of its own
spread of drivers.

## The in-car helpers

`equip` sends these into the car's own Lua:
- **Traffic lights:** the car stops short of the stop line, 3 m back from the signal position (the stock AI stopped
  2-2.3 m past it). A reckless driver goes through a yellow only when a comfortable stop no longer fits and the line
  is under 3 s away.
- **revGuard:** no reversing into the car behind, no three-point turns on junctions or fast roads.
- **turnLanes:** the lane for a turn ahead, kept through the junction.

`equip` sends no speed, mode, route or aggression commands. The caller sets `ai.setAggression(driver.aggression)`
itself when it starts the car's AI.
