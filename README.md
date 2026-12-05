# Traffic Improvements (test)

A traffic mod for BeamNG.drive, made for **BeamNG.Earth** (most of it also works on stock maps). Every traffic driver gets a style instead of everyone driving at exactly the speed limit, and the traffic keeps to its lanes, overtakes, signals, moves over for you and starts sensibly after a respawn. In game it is called **Traffic driver styles**.

> ⚠️ **Test version.** Made and tested on **BeamNG.Earth 1.10.1-beta** only. It is meant to be built into BeamNG.Earth itself ([PR #1620](https://github.com/TecnaGamer/BeamNG.Earth/pull/1620)); this add-on is for testing until then and will be retired after that.

## Install

**BeamNG.Earth Add-ons page:** Settings → Add-ons → **Add from GitHub** → paste `yungdmize/Traffic-Improvements-Test` → Install. Earth saves it as `traffic-improvements-test.zip`. If you installed it by hand before, delete `traffic_driver_styles.zip` from the mods folder so that two copies don't load.

**By hand:** download `traffic_driver_styles.zip` from the [latest release](../../releases/latest) and drop it, still zipped, into the `mods` folder of your BeamNG user folder (`%LOCALAPPDATA%\BeamNG\BeamNG.drive\current\mods`).

In game press **O** for the settings window.

## Driver styles

| Style | Default share | How it drives |
|---|---|---|
| **calm** | 30 % | At the limit or a little under it (down to −6 %). Gentle acceleration and braking. Slows down early before a sign with a lower limit. |
| **normal** | 55 % | +4…+19 km/h on fast roads, +3…+12 km/h in town (limit under 60). Brakes later before a lower limit. |
| **reckless** | 15 % | No speed cap: as fast as the car, the bends and the traffic ahead allow. AI aggression 0.55–0.72 (the share of tyre grip the game's AI is allowed to use): accelerates hard and takes bends fast. |

A new style is drawn every time the game creates a traffic car anew.

- **The style by the car** (*Pick the style by the car*, on by default). The style is picked for the car the game already gave the traffic, not the other way round (changing the car would mean reloading it). From the configuration's power, weight and 0–100 time the mod works out how "hot" the car is: 0 below 90 hp/t and 10 s to 100, 1 from 200 hp/t or 5 s. A hot car (e.g. a 420 hp Bolide) gets a reckless driver about 6 times in 10 and rarely a calm one; an ordinary one (Covet, 89 hp per 1051 kg) about 3 in 100; heavy vans and trucks (from 2.5 t) are reckless less often and calm more often. The shares in the window stay the base, so the final mix depends on the cars BeamNG.Earth gives the traffic in that region.
- **Where the limit comes from.** On BeamNG.Earth it is the posted limit of the road (OpenStreetMap `maxspeed`). On other maps it is the limit of the game's road graph, the one the traffic keeps to without the mod.
- **What the mod controls.** The speed cap, the aggression and lane moves. Braking for bends, junctions, traffic lights and cars ahead stays with the game's AI.
- **Cars it leaves alone.** The police, chases, cars fleeing after a crash and the player's car.
- **Weather** (BeamNG.Earth). Calm and normal drivers are up to 15 % slower in rain and up to 30 % in snow.
- **Lower limit ahead.** Drivers slow down before a sign with a lower limit, not after it.
- **BeamNG.Earth's own speeding.** While the mod is on, Earth's own traffic speeding (at most +18 %) and its highway overtaking are switched off so the two don't fight over the same cars; they come back when the mod is switched off.
- **Police.** The game's police may chase a traffic driver who is clearly speeding (over 1.2× the limit and over 60 km/h), so reckless drivers get caught now and then.
- **Yellow lights** (*Reckless drivers run yellow lights*). Reckless drivers go through on yellow instead of braking for it. Only their view of the signal is changed; red lights and stop signs they still keep to.
- **Left-hand traffic.** The driving side is read from the map's road rules (BeamNG.Earth sets it by country) and everything is mirrored: the lane by style, passing on the inner lane and on the oncoming lane, who is "outside" when driving side by side, the lane on respawn, and lanes guessed for roads without lane data.
- **Pause.** While the game is paused (or physics stands still) the mod's clock stops too: it sends nothing to the cars and logs nothing.

## Lanes and overtaking

### Roads with two or more lanes each way (*Two lanes one way*)

- **Lane by style.** On two lanes everyone keeps right, reckless drivers too: they move left only to overtake. About 30 % of reckless drivers (decided for every new driver) stay in the left lane the whole way, for realism (`reckless (left)` on the label). On three or more lanes each driver has a place across the road: calm 0–0.3, normal 0.15–0.6, reckless 0.4–0.8 (0 = rightmost, 1 = leftmost). With the default mix, right to left: 3 lanes 52 % / 40 % / 8 %; 4 lanes 37 / 38 / 19 / 6 %; 5 lanes 26 / 34 / 30 / 5 / 5 %. The leftmost lane is left to overtaking and the left-lane reckless drivers.
- **Respawned straight into their lane.** The game puts a respawned car in a random lane (half of them ended up on the left). The mod picks the lane by style, both for BeamNG.Earth's respawns and the stock traffic's. If the spot is taken (another car within 15 m in that lane, or one heading there that arrives within 3 s), the nearest free lane is used; if all are taken, the game decides.
- **Overtaking.** A reckless driver stuck behind a slower car for more than 2 s moves into the free lane on the left and back right after passing. Normal and calm drivers overtake too when stuck behind a car slower than 85 % of what they want (a truck): normal after 4 s, calm after 6 s.
- **The other side.** If there is no lane on the left (already leftmost) or it is busy, the stuck driver passes on the right, if the right lane is free (30 m behind, 50 m ahead) and has nobody slower than the car holding it up within 120 m.
- **Reckless drivers cut in closer.** When passing on a multi-lane road, a reckless driver moves over with 12 m free behind in the new lane instead of 30 (more if the car behind is faster).
- **Pause after a pass:** 5 s on multi-lane roads (10 s on the oncoming lane).
- **Only on straight road.** Any lane move needs the road to turn no more than 8° over the next 4 s of driving (at least 150 m). The move itself is spread over 4 s of driving, at least 60 m. Moves back to the style's lane also need no junction or fork within 400 m (the AI takes its lane for the turn early).
- **Not right after a spawn.** No lane changes for the first 6 s after a car appears, nor while its speed changes by more than 2 m/s up or 3.5 m/s down in a second.
- **When a lane is free.** 30 m behind (plus 5 s of closing on a faster car: at 200 km/h against 90 that is ~180 m) and 50–60 m ahead, no junction within 100 m, and nobody moved into that lane nearby in the last 5 s.
- **Watching the target lane.** During the move the car checks the target lane every half second. If someone turns up beside it (6 m behind to 8 m ahead) or will be beside it within 2.5 s, and it is not past the middle yet, it goes back.
- **Not hanging on the lane line.** After a move the mod checks where the car ended up. If it is stuck between lanes, it gets one extra nudge to the centre of the nearest lane.
- **Not arguing with the route.** If a car moves back by itself within 90 s of a successful move, it needs that lane for its route: it is left alone for 45 s, then 90, then 180 (at most 240).
- **Road graph reloads mid-move.** BeamNG.Earth rebuilds the road graph now and then, and the AI then replans into the lane nearest to the car, which undid half-finished moves (weaving). The mod re-sends the rest of the move 0.3 s after a reload, once, if the target lane is still free; otherwise the move is dropped.
- **Moves that do nothing.** If a lane change has no effect, the next try is after 10 s, then 20 s; after three failures in a row the car is left alone for 4 minutes. Never more often than every 12 s.
- **Not cutting in front of the player.** While someone is closing fast from behind in the car's lane, it doesn't change lanes either way: the faster car will go round. For the player there is a zone from 15 m ahead to 40 m behind (more when closing) in the car's lane, the target lane and between them. A player slowly ahead in the same lane can be overtaken.
- **The player just following.** If the player follows in the car's own lane without closing (under 1.5 m/s difference) and in the middle of the lane, the player doesn't block the car's lane moves (overtaking, dodging, going back to its lane).
- **Not driving side by side.** If two cars run next to each other in neighbouring lanes for 4 s (within 12 m, under 7 km/h difference), the right one slows by 7 km/h for 8 s and the left one speeds up as much, so they separate.

### Turn signals

The game's AI only signals before turns at junctions, so the mod switches the indicator on itself, towards the lane change: calm drivers about 2 s before the move, normal about 1 s, reckless with the move. If the lane gets busy meanwhile, the move is cancelled and the signal goes off. It switches off a second after the move ends. Signals are also used when dodging an obstacle, when a move is aborted (the other way), and when pulling out onto the oncoming lane and back. Not for small nudges under 1 m and not over the hazard lights; the AI's own junction signals are left alone.

### You and the traffic

- **Honk or flash and they move over.** The mod watches the horn and the high beams of your car. Honk or flash, and any car (any style) ahead of you in your lane within 70 m moves one lane to the right (left in left-hand traffic), with the indicator. The signal is remembered for 10 s: if the right lane is busy now, the car moves as soon as it clears. It may pull in front of a car in that lane that is 12 m behind (more if faster). Straight road only. The car then stays there for 20 s. No lane on the right: nothing happens.
- **Push a reckless driver and it speeds up.** If a reckless driver is tailgated in its lane (closer than 18 m or 1 s, the car behind keeping up) for more than 1.5 s, and its lane ahead is clear (80 m or 3 s) on a straight road, it drives harder: +0.2 aggression, at most 0.92, for another 6 s after you back off. A car appearing ahead ends it at once. Speed limits from cameras and the edge of the loaded ground still apply.

### Roads with one lane each way (*One lane each way*)

A reckless driver overtakes a slow car on the oncoming lane when it is clear:

- **When.** The slow car is within 45 m, slower than the reckless driver wants (1.5× the limit, at least limit + 29 km/h) and no faster than 1.25× the limit + 7 km/h, for 2 s.
- **Normal drivers too.** A normal driver overtakes on the oncoming lane when the car ahead has been slower than the limit and slower than 90 % of what it wants for 5 s, with a smaller speed margin (+8 m/s instead of +11) and twice the clear distance (120 m instead of 60). Its cap while passing: the passed car's speed + 12 m/s, at most 1.3× the limit. Calm drivers never use the oncoming lane.
- **The plan.** The pass must take at most 9 s; the road must be straight for the whole manoeuvre (no more than 10° of turn), with no junction. The speed margin comes from the car's power (hp per tonne ÷ 12, from 4 m/s up to the style's margin) and the time includes its acceleration (hp/t ÷ 35, 1–3.5 m/s²), so weak cars don't start hopeless passes.
- **Oncoming lane clear.** It must be free for `time × (own speed + oncoming speed) + 60 m`. An oncoming car out of sight is assumed to come at the limit, at least 90 km/h. Parked cars count as obstacles on the oncoming lane.
- **The lane already in use.** No pass when another car going our way is already on the oncoming lane (someone else overtaking), from 40 m behind (plus 4 s if faster) to 60 m ahead.
- **Not with a faster car behind.** If a faster car is closing in the same lane (15 km/h or more, within 30 m plus 6 s of closing), the driver doesn't pull out: that one is about to overtake.
- **The whole queue.** All cars ahead in its lane with gaps under 35 m are overtaken together; the plan runs to the last of them.
- **The end.** 12 m ahead of the last car of the queue it moves back into its lane, smoothly over 4 s of driving (at least 60 m).
- **Aborting.** An oncoming car less than 3.5 s away, or any car on the oncoming lane closer than 40 m: back into its lane and drop back behind the queue for 4 s. If it is already 8+ m ahead of the last car it just pulls in ahead without braking. No progress of 3 m along the queue in 7 s: back at once, next try in 25 s, after it is back in lane, first letting the passed car get 8 m ahead (at most 6 s). A pass is also given up after 14 s. Every abort in a row doubles the wait before the next try (10 → 20 → 40 s, at most 120).
- **Roads without lane data.** Lanes are guessed from the width: two-way from 5.5 m one lane each way, from 12 m two; one-way one lane per 3.5 m (1–4).
- **U-turns in a jam.** The stock AI turns round after standing 4 s facing another car, sometimes across the road in several moves. The mod sets the wait to 10 s, and the longest wait at a busy junction to 5 s instead of 2 (a free junction: it goes at once).

## Respawns

- **Not taken away in sight.** BeamNG.Earth respawns cars at the edge of the loaded ground and before dead ends. The mod doesn't let it take away a car you can see: closer than 350 m, within ±70° of the camera's view and not behind a building (closer than 80 m to the camera or 60 m to your car it always counts as seen: side window, mirror). Such a car is kept while it is more than 15 m from the edge of the ground (at most 8 s if the edge is unknown). The same goes for the stock traffic's own respawns.
- **Slowing at the edge.** A seen car within 150 m of you heading for the edge of the ground less than 90 m away slows below your speed (not under 60 % of the limit): you catch up, the ground moves on, and it needn't be taken away.
- **The car pool.** When BeamNG.Earth lowers the number of active cars, the game's pool hides the first cars on its list wherever they are. The mod reorders the list first: unseen and far cars go first.
- **Already transparent cars** are not held: holding one left it driving around invisible.
- **Sight shield** (*Sight shield: FOV cone + 85 m bubble + 2.5 s glance grace*, on by default). Raises the stock traffic respawn/fade radii on any car inside the horizontal camera FOV cone, within an 85 m surround proximity bubble, or seen by raycast, and holds it through a 2.5 s camera-glance grace so cars do not fade out on curves, crests, brief camera turns, or streaming hitches. Checks connected forward road runway (`>= 120 m`) before recycling a car at an adjacent dead-end cut.
- **Far-horizon highway spawns** (*Far-horizon highway spawns (ahead & oncoming)*, on by default). At highway speeds (`>= 20 m/s` / `72 km/h`; bypassed at town speeds so local streets are not over-recycled), places recycled traffic on verified ahead (`>= 200 m` connected runway) and 2-lane undivided oncoming (`>= 220 m` connected runway, local tangent continuity `> 0.5`) rolling poses cloaked in `preRoll`. Before cloaking, calls `veh:onRefresh()` and scrubs stale post-crash `follow`/`chase` roles; heals any orphaned `preRoll` cars after 1.7 s and immediately recycles cloaked cars reversing or turning across fast roads.
- **Rolling-launch powertrain guard & soft push.** Respawned cars get a minimal Drive/unfreeze guard (`setFreeze(0)`, `automaticGearbox` `N`/`P`/`R -> D` shift without overriding an already-selected forward gear, `electricMotor` forward mode, brake release) paired with soft `thrusters.applyVelocity` (at least 0.5 s, clamped for `modcars.lua` vehicles), avoiding duplicate gear-picking or instant wheel spin.
- **Bridge / rail / road reporting & hwTraffic coexistence.** Press `Ctrl+Alt+B` or click **Report bridge / road issue** in the **O** window to file an offline/online BeamNG.Earth bridge, rail, tunnel, or road report (sanitized screenshot + coordinates/speed/installed-state telemetry). Automatically yields all horizon spawning, shield overrides, and `Ctrl+Alt+B` handling whenever `hwTraffic` is enabled and active (`hwTraffic/real.taken == true` or per-vehicle ownership).
- **Starting at speed** (*Respawned cars start at their speed*). Earth pushes a respawned car to 90 % of the road's AI speed. The mod takes it on to its style's cap, at most the limit + 10 % (reckless: limit + 15 %, at most 162 km/h; beyond that it speeds up by itself). Within 20 m of a junction it is pushed softly to 30 km/h, and before a bend over 20° within 150 m to 54 km/h (a 20° bend) down to 30 km/h (90° and sharper), instead of being left to crawl off from a standstill (BeamNG.Earth itself doesn't launch near junctions at all). Never faster than a car ahead in its lane. Every push, Earth's included, is spread over at least 0.5 s and the wheels are not spun up in one step: a one-frame push set cars swaying.
- **No faster than the car ahead allows.** Earth's own launch (0.4 s after a respawn) looks at no car ahead. When it put a mod car (pushed to 14 m/s at most) and a stock car 20 m behind it in the same second, the one behind was at 31 m/s a second later and ran into it. Now, for the first second after a respawn, the mod finds the car ahead in the lane (within 100 m) and caps the push at that car's speed plus the gap beyond 12 m closed in 4 s. Under 3 m/s: no push at all, the car drives off by itself.
- **Away from a car closing in.** If a car is put on the road with another closing fast behind it in its lane (arriving within 4 s, at least 15 m away), it is pushed at once (0.15 s) to that car's speed, at most 130 km/h. Weak cars (under 100 hp/t: vans, pickups) only get their usual start speed; "closing speeds" over 90 m/s are ignored (a just-teleported car reports its jump as speed).

## BeamNG.Earth fixes

- **Longer AI road graph, farther respawns** (*BeamNG.Earth: longer AI road graph, respawns farther*, on by default). Earth's AI graph ends with the loaded ground (~450 m): at the edge the AI sees a dead end, brakes and turns round across the road, so Earth respawns cars every 10–30 s near the player. The mod changes:

  | What | Earth | With the mod |
  |---|---|---|
  | AI planning graph past the loaded ground ("halo"), town | 0 m | 300 m |
  | The same on highways | 0 m | 650 m |
  | Respawn behind | 60–300 m | 120–300 m |
  | Respawn ahead | 100–200 m | 180–300 m; if you are faster than the traffic, 7–11 s of closing (at 236 km/h ≈ 290–450 m) |
  | Oncoming cars ahead | 170–290 m | 270–370 m |

  The halo is Earth's own fix for this (its authors switched it off for 4–5 % fps). If fps drops noticeably, untick it.
- **Invisible obstacles on the road** (*Invisible obstacles on the road*, on by default). Earth's trees only change their collision when collision is rebuilt, so a removed tree stays solid until then, and Earth delays rebuilds (up to 30 s below 90 km/h). Traffic cars within 320 m of you look ahead with rays (4 s of driving, 15–150 m, centre at two heights and both front corners). Something on the road and over 0.35 m high with no visible tree near it is an invisible obstacle: the mod asks Earth to rebuild collision there. A car you don't see is moved elsewhere; one you see moves to a free neighbouring lane if there is one, otherwise brakes smoothly (3 m/s²) and stops 20 m before it, until you look away (then it is moved) or for 20 s at most.
- **Visible objects in the lane.** The game's AI only avoids cars, not static objects. Earth sometimes puts an OpenStreetMap building or concrete blocks on the road, and terrain sometimes sticks up through it. Anything in the car's path counts as an obstacle now, visible or not, handled the same way.
- **Pits.** Where the ground caves in across the road, the mod checks the ground ahead every 4 m; a drop of 1.2 m between points (or no ground at all) is a pit: the car is moved, or stops 20 m before the edge, and Earth is asked to rebuild there.
- **Removed trees rebuilt at once.** Every 0.5 s the mod compares Earth's solid trees with the last time; if one disappeared within 400 m of you, it asks for a collision rebuild and shortens Earth's rebuild interval (6 s → 1 s) until it is done.
- **Far tree clumps not solid.** Earth's "far clumps" (one stand-in model for a whole forest square) had collision as big as the square, road included. The mod makes them non-solid; the single trees they replace up close stay solid. In a forest this took crashes from about 13 in 4 minutes to one.

## Mod cars in traffic

*Mod cars in traffic*, off by default. BeamNG.Earth's traffic is only the game's simplified cars (`simple_traffic`). With this on, your installed mod cars (cars and trucks, no police configurations) join the traffic, at most *Mod cars at most* of them (1–8, default 3).

- One at a time, 20 s apart, out of sight, then they drive and respawn like any traffic car. Every model is equally likely however many configurations it has; models not on the road yet go first. Your own saved configurations are not used.
- **The cost.** A mod car is a full, heavy model: the first spawn of each model hitches the game for a second or two, and each one costs fps.
- **Soft launch.** Earth's respawn push is spread over at least 0.5 s for them, without spinning the wheels up, and capped at 50 km/h (a 75 hp rear-drive car pushed to 87 km/h spun out). They take it from there themselves.
- **Models that "crash" on spawn are dropped.** If a mod car twice registers a crash below 8 m/s in its first 4 s, its model is taken out of the traffic for good (listed in the window with *Allow them again*).
- **Stuck ones are removed.** A mod car standing for 12 s by itself (40 m clear ahead, no junction) is respawned, even if you are looking.
- **No invisible cars.** If the traffic made a mod car transparent and couldn't take it away, the mod moves it elsewhere after 2 s and makes it visible again 2 s later.
- **Style.** From the power and weight in the mod's `info_*.json` (or the nearest configuration by name, or the brand and model name: Lamborghini, Ferrari, Porsche, AMG… count as hot).
- They are removed when the option is turned off, the number is lowered, traffic is switched off or the mod is unloaded.

## Speed cameras

*Real speed cameras (OpenStreetMap): traffic slows for them*.

- **Data.** Real cameras from OpenStreetMap (`highway=speed_camera`) ship with the mod: `data/cameras_ru.csv`, 11,750 cameras in Russia. The game's Lua can't reach the internet, so other countries are downloaded outside the game.
- **Your country.** On BeamNG.Earth the window has *Download cameras: XX* (the country you are driving in): it saves a page `trafficDriverStyles/download_cameras_XX.html` in your user folder and shows it in Explorer. Open it: it asks the public Overpass servers in turn and saves `cameras_XX.csv` to your downloads. Only the country code is sent. Put the file into `trafficDriverStyles/cameras/` (*Open the folder*) and press *Reload*. Or run `powershell -File tools\update_cameras.ps1 DE` from this repository.
- **Traffic.** Cars brake for a camera in advance and speed up again 25 m after it: calm drivers to the camera's limit, normal up to +9 km/h, reckless up to +15 km/h. The limit is the camera's `maxspeed`, else the road's.
- **You.** 500 m before a camera on your way: "Camera in 300 m · 60 km/h" (*Tell me of a camera ahead*). With labels on, a yellow CAMERA tag hangs over each camera.
- BeamNG.Earth only (it needs Earth's latitude/longitude to game coordinates).

## Speed limit sign on screen

*Speed limit sign on the screen*, on by default. The limit of the road you are on, in km/h (in mph in countries with miles, rounded to 5), drawn as in the country you are in: US and Puerto Rico white SPEED LIMIT plate, Canada MAXIMUM, Sweden/Finland/Iceland yellow circle, Japan blue digits, elsewhere the white circle with a red ring. A camera within 1.5 km ahead shows as `CAM 350 m` under it. Drag it with the mouse to move it.

## The window (O)

Rebind it in Options → Controls → Gameplay → "Traffic driver styles: open the window", or open it from the console (`~`): `extensions.trafficDriverStyles.toggleWindow()`. In it you can switch the mod on or off, set the style shares, give every car a new driver (*New drivers for every car*), turn on labels over the cars (style, cap / limit, speed) and every option named above. Settings are saved in `settings/trafficDriverStyles.json` in the game's user folder.

## Logs and bug reports

The add-on logs the traffic by default for testing (*Traffic log*): `%LOCALAPPDATA%\BeamNG\BeamNG.drive\current\trafficDriverStyles\log_*.jsonl`, one file per session. If something odd happens, note roughly when, and send the latest log with a description.

BeamMP: the main target is single player; with BeamMP the traffic is shared between players and that is not properly tested yet.

## Build and tests

```
powershell -File build.ps1          # dist/traffic_driver_styles.zip
lua5.3 tests/test_styles.lua        # from the project folder; every tests/test_*.lua the same way
```

---

# Русская версия

Подробное описание на русском (с историей правок и случаями из логов).

## Установка

**Через BeamNG.Earth:** Настройки → Add-ons → **Add from GitHub** → вставить `yungdmize/Traffic-Improvements-Test` → Install. Earth кладёт мод как `traffic-improvements-test.zip`. Если раньше ставил руками, удали `traffic_driver_styles.zip` из папки mods, иначе загрузятся две копии.

**Руками:** скачать `traffic_driver_styles.zip` из [последнего релиза](../../releases/latest) и положить, не распаковывая, в `%LOCALAPPDATA%\BeamNG\BeamNG.drive\current\mods`.

В игре окно настроек открывается клавишей **O**.

Мод для одиночной игры BeamNG.drive. Каждый водитель трафика ездит в своём стиле, а не ровно по ограничению.

| Стиль | Доля по умолчанию | Как едет |
|---|---|---|
| calm (спокойный) | 30% | По ограничению или чуть ниже (до −6%). Мягко разгоняется и тормозит. Перед знаком с меньшим ограничением сбрасывает скорость заранее. |
| normal (обычный) | 55% | На трассе +4…+19 км/ч, в городе (ограничение меньше 60) +3…+12 км/ч. Перед знаком тормозит позже. |
| reckless (похуист) | 15% | Без ограничения: едет так быстро, как позволяют машина, повороты и трафик впереди. Агрессивность 0,55–0,72: активно разгоняется и быстро проходит повороты. ИИ игры понимает её как долю сцепления шин, которую можно использовать. С 1,0 манёвры уклонения получались слишком резкими. При 0,65–0,85 (до 30.11) 464-сильный ETK с 0,72 тормозил в повороте и пошёл боком. |

Стиль выбирается заново каждый раз, когда игра пересоздаёт машину трафика.

**Стиль по машине** (галочка «Pick the style by the car», включена по умолчанию). Стиль подбирается под машину, которую игра уже выдала трафику, а не наоборот: смена машины означала бы её перезагрузку. Мод берёт из данных конфигурации мощность, массу и разгон до 100 и считает «заряженность»: 0 до 90 л.с./т и 10 с до 100, 1 от 200 л.с./т или 5 с.

| Машина | Похуист | Спокойный |
|---|---|---|
| Заряженная (например, Bolide 420 л.с.) | ~6 из 10 | редко |
| Обычная (Covet 89 л.с. на 1051 кг) | ~3 из 100 | как в долях из окна |
| Тяжёлая (фургоны и грузовики от 2,5 т) | реже | чаще |

Доли из окна остаются базой, поэтому итоговое соотношение стилей зависит от того, какие машины Earth выдаёт трафику в этом регионе.

**Модовые машины в трафике** (галочка «Mod cars in traffic», по умолчанию выключена). Трафик BeamNG.Earth состоит только из упрощённых машин игры (simple_traffic). С этой галочкой к нему добавляются установленные модовые машины: легковые и грузовые, без полицейских комплектаций. Их не больше заданного числа (ползунок «Mod cars at most», 1–8, по умолчанию 3).
- **Как появляются.** По одной, с паузой 20 с. Каждая появляется высоко над игроком, вне поля зрения, попадает в штатный трафик игры и сразу переносится в незаметное место на дороге. Дальше она ездит и перерождается как обычная машина трафика. Пул активных машин её не прячет.
- **Какие.** Каждая модель выпадает с одинаковым шансом, сколько бы у неё ни было комплектаций. Сначала берутся модели, которых ещё нет на дороге.
- **Цена.** Модовая машина — полноценная тяжёлая модель. Первое появление каждой модели подвисает игру на секунду-другую (загрузка), а каждая такая машина на дороге ест FPS.
- **Без невидимок.** Модовые машины не входят в пул активных машин, и игра их через пул не перебирает. Если трафик сделал такую машину прозрачной, а убрать не смог, через 2 с мод сам переносит её в другое место, а ещё через 2 с, если она всё ещё здесь, делает видимой обратно. Раньше прозрачный W126 больше минуты ездил рядом с игроком, и игрок в него врезался.
- **Мягкий разгон после перерождения.** Earth разгоняет перерождённую машину через `thrusters.applyVelocity` без времени, то есть за один кадр, и тянет при этом кузов без колёс. Вдобавок модуль `beamngEarth_spawnMotion` за один шаг физики раскручивает колёса. Упрощённые машины это переживают. Модовые Audi A7 и Soarer после каждого перерождения получали 90–330 повреждений и вставали посреди полосы, иногда на 45 с, и в них въезжали. В модовых машинах разгон растянут минимум на 0,5 с (сама игра в штатном трафике разгоняет за 0,25 с), а раскрутка колёс отключена. Своего дополнительного разгона мод модовым машинам не даёт. Толчок Earth для модовой машины ещё и ограничен 50 км/ч (`MC.PUSH_MAX_MS`): 30.11 в 23:20 ВАЗ 2106 (75 л.с., задний привод) после толчка до ~87 км/ч оставался на первой передаче, двигатель тормозил задние колёса, машину разворачивало, и дважды за 15 с она встала поперёк полосы игрока. Дальше модовая машина разгоняется сама.
- **Модели, которые «разбиваются» при появлении, исключаются.** Штатный трафик считает аварией скачок повреждений больше 1000 за такт. На это машина останавливается, а все машины трафика рядом прижимаются к обочине. Модовый Passat B5 при каждом появлении «оседал» на ~2600–3000 повреждений, просто стоя на месте, через 0,2–0,4 с после появления. После каждой перестановки он вставал в полосе, машины вокруг резко тормозили, и 01.12 в 13:42 игрок въехал в него на 165 км/ч. Теперь если модовая машина дважды «разбивается» медленнее 8 м/с в первые 4 с после появления, её модель убирается из трафика насовсем (`modCarsBad` в настройках). В окне под ползунком модовых машин виден список исключённых и кнопка «Allow them again».
- **Встала — убирается.** Если модовая машина 12 с стоит сама по себе (впереди 40 м свободно, перекрёстка рядом нет), мод перерождает её, даже если на неё смотрят.
- **Только комплектации мода.** Свои сохранённые комплектации игрока (источник Custom, например «test handling») в трафик не берутся.
- **Когда исчезают.** Галочку сняли, число уменьшили, трафик выключили или мод выгрузили: модовые машины убираются из трафика и удаляются. Машина, которой не нашлось места на дороге после трёх попыток, тоже удаляется.
- **Стиль для модовой машины.** Мод берёт мощность и массу из файла `info_*.json` мода. Если у комплектации их нет, берётся ближайшая по названию комплектация той же модели. Если цифр нет вообще, мод смотрит на название, марку и модель (Lamborghini, Ferrari, Porsche, AMG, RS6 и т. п.: заряженная). В остальных случаях стиль выбирается просто по долям из окна.

- **Откуда берётся ограничение.** В BeamNG.Earth это знак с дороги (maxspeed из OpenStreetMap). На обычных картах это ограничение дорожного графа игры, то есть то же, по которому трафик едет без мода.
- **Чем управляет мод.** Только потолком скорости и агрессивностью. Торможение перед поворотами, перекрёстками, светофорами и машинами впереди остаётся за ИИ игры.
- **Какие машины мод не трогает.** Полицию, погони, бегство после аварий и машину игрока.
- **Погода.** В BeamNG.Earth спокойные и обычные водители в дождь едут до 15% медленнее, в снег до 30%.
- **BeamNG.Earth.** Пока мод включён, его собственная «превышалка» трафика (не больше +18%) выключена. Иначе два мода перебивали бы друг друга. Когда мод выключают, она включается обратно.
- **Полиция.** Полиция игры может погнаться за водителем трафика, который заметно превышает: больше 1,2× ограничения и быстрее 60 км/ч. Так что лихачей иногда будут ловить.

## Развороты и остановки поперёк дороги в BeamNG.Earth

По логу от 29.11.2026 это проблема Earth, а не стилей.

- **Тупики на краю графа.** Дорожный граф для ИИ у Earth есть только в пределах загруженного куска земли, примерно 450 м. На краю ИИ видит тупик, тормозит и разворачивается поперёк дороги.
- **Частые перерождения.** Earth борется с этим, перерождая машины каждые 10–30 с в 130–250 м от игрока. Встречные появляются прямо впереди и сразу едут на ~75 км/ч.

Галочка **«BeamNG.Earth: longer AI road graph, respawns farther»** (включена по умолчанию) меняет так:

| Что | Earth сама | С модом |
|---|---|---|
| Граф для планирования ИИ дальше куска земли («halo»), в городе | 0 м | 300 м |
| То же на трассах | 0 м | 650 м |
| Перерождение сзади | 60–300 м | 120–300 м |
| Перерождение впереди | 100–200 м | 180–300 м, а если ты быстрее потока — 7–11 с сближения (на 236 км/ч ≈ 290–450 м) |
| Встречные впереди | 170–290 м | 270–370 м |

**Почему впереди дальше на скорости.** 30.11 в 22:48 Earth поставила похуиста на ETK в 258 м впереди игрока, который ехал 236 км/ч. Машину тут же разогнали до ~120 км/ч перед поворотом, она тормозила в нём до 36 км/ч и пошла боком, а игрок через 5 с въехал в неё. Теперь расстояние впереди считается от того, насколько игрок быстрее потока (25 м/с): 7–11 с сближения, но не меньше 180–300 м. Дальний край Earth сама ограничивает загруженной землёй, а если места нет, ставит машину сзади.

«Halo» — штатное исправление Earth для этой проблемы (GitHub #279, #855). Сами авторы Earth выключили его ради 4–5% FPS. Если FPS просядет заметно, галочку можно снять.

## Не убирать машины на глазах и разгон после перерождения

- **Не убирать на глазах.** BeamNG.Earth перерождает машины у края загруженной земли (квадрат ~1 км со сдвигом по 512 м) и перед тупиками графа. Мод не даёт ей убрать машину, которую видно: ближе 350 м, в пределах ±70° от взгляда камеры, не за зданием. Ближе 80 м машина видна всегда, а «за зданием» засчитывается, только если перекрыты лучи и к низу, и к крыше. Такую машину мод держит, пока до края земли больше 15 м. Если границы земли неизвестны, держит не дольше 8 с.
- **Замедление у края.** Видимая машина ближе 150 м к тебе, которая едет к краю земли и до него меньше 90 м, сбрасывает скорость ниже твоей, но не ниже 60% ограничения дороги. Ты её догоняешь, земля сдвигается вперёд, и убирать машину не нужно. Более дальние машины у края убираются как обычно. Раньше замедление действовало на любом расстоянии и до почти полной остановки, и 29.11 в 11:31 машины в 160–200 м впереди ползли 17–47 км/ч по дороге «100», собрав за собой пробку в левой полосе.
- **Рядом — значит видно.** Машина ближе 80 м к камере или ближе 60 м к твоей машине считается видимой при любом угле: сбоку её видно в боковое окно, сзади в зеркало.
- **Пул машин.** Когда Earth уменьшает число активных машин, пул BeamNG прячет первые машины своего списка, где бы они ни были. Мод перед этим переставляет список: первыми прячутся невидимые и дальние.
- **Ещё и стандартный трафик.** Не только Earth: стандартный трафик BeamNG тоже убирает машины, отъехавшие дальше «активного радиуса» (`tryRespawn`). Это правило действует и для него.
- **Разгон после перерождения.** Earth разгоняет перерождённую машину до 90% «скорости ИИ» дороги. Мод дотягивает её до потолка стиля, но не выше ограничения дороги +10%. Похуиста мод разгоняет до ограничения +15% (115 на сотке), но не выше 162 км/ч; дальше он разгоняется сам. При +35% (до 30.11) два ETK после двойного толчка (сначала Earth, потом мод) раскачались: один пошёл боком в повороте, другой влетел в отбойник, и игрок въехал в оба. Толчок мода растянут на 0,5 с и без раскрутки колёс, а разгон самой Earth в каждой машине трафика тоже смягчён так же (`thrusters.applyVelocity` не короче 0,5 с, без `beamngEarth_spawnMotion`). Раньше так было только у модовых машин. Раньше его тоже стартовали со 110, и до следующего перерождения (в среднем через 13 с) он не успевал набрать больше 100–110. Заодно разгон самой Earth поднят до 100% скорости дороги. Толчок мгновенный и идёт мимо планировщика ИИ: похуиста, вытолкнутого на 135 км/ч, вынесло в ближайшем повороте. У перекрёстка ближе 20 м машину разгоняют мягко, до 30 км/ч, а если в 150 м впереди поворот больше 20° — до 54 км/ч (поворот 20°) и до 30 км/ч (90° и круче). Раньше в этих местах разгона не было совсем (Earth у перекрёстков тоже не разгоняет), и в городе 11% машин после респавна трогались с места до 25–30 км/ч: тестер написал «cars don't spawn at road speed» (03.12). В логе у такого разгона `soft = junction` или `bend`. Если впереди на полосе есть машина, разгон не быстрее неё.

**Прозрачные машины.** Машину, которую трафик уже сделал прозрачной перед перерождением, мод не удерживает, даже если на неё смотрят: её всё равно не видно, а если удержать, она так и ездит невидимкой, и в неё врезаются.
- **Защита видимых машин (Sight shield)** (галочка «Sight shield», включена по умолчанию). Поднимает штатные радиусы скрытия/перерождения у машин в горизонтальном конусе обзора камеры, в радиусе 85 м вокруг (боковые окна и зеркала) и с 2,5 с задержкой при отведении камеры — машины не пропадают на дугах, перегибах и при фризах подгрузки. Проверяет связный путь вперёд (`>= 120 м`) перед перерождением у боковых срезов графа.
- **Дальние спавны на трассе** (галочка «Far-horizon highway spawns», включена по умолчанию). На скорости от 72 км/ч (20 м/с; в городе отключается, чтобы не дёргать локальный трафик) ставит перерождённые машины на проверенный участок впереди (`>= 200 м` связного пути) и навстречу по двухполосной трассе (`>= 220 м` связного пути, плавность касательной `> 0,5`) под маскировкой `preRoll`. Перед маскировкой вызывает `veh:onRefresh()` и очищает зависшие после аварий роли `follow`/`chase`, автоматически раскрывает застрявшие `preRoll` машины и сразу убирает замаскированные машины, едущие задом или поперёк быстрой дороги.
- **Защита коробки при разгоне и плавный толчок.** Перерождённые машины получают минимальную защиту передвижения (`setFreeze(0)`, перевод `automaticGearbox` из `N`/`P`/`R` в `'D'` без вмешательства в уже выбранную переднюю передачу, режим `'drive'` для `electricMotor`, отпуск тормозов) вместе с мягким `thrusters.applyVelocity` (не короче 0,5 с, с ограничением для машин из `modcars.lua`), без дублирующего `pickGear` и мгновенной раскрутки колёс.
- **Репорты по мостам/дорогам и совместимость с hwTraffic.** Горячая клавиша `Ctrl+Alt+B` или кнопка **Report bridge / road issue** в окне **O** отправляют репорт о проблеме на мосту, путях, в тоннеле или на дороге (скриншот + координаты/скорость/состояние модов без персональных путей). Если активен `hwTraffic` (`hwTraffic/real.taken == true` или машина принадлежит `hwTraffic`), модификация автоматически уступает управление спавнами, щитом и `Ctrl+Alt+B`.

## Полосы и обгоны

**Две полосы и больше в одну сторону** (галочка «Two lanes one way»):
- **Обгон похуистом.** Похуист, застрявший за медленным дольше 2 с, уходит в свободную полосу левее (`ai.laneChange`), а обогнав, возвращается вправо. Если его в его же полосе догоняет кто-то быстрее (на 15 км/ч и больше, ближе 30 м плюс 6 с сближения), он не выходит: тот сейчас сам пойдёт на обгон. 30.11 в 16:48 похуист за медленной машиной вышел влево ровно тогда, когда игрок на 183 км/ч, шедший за ним в той же полосе, тоже вышел влево, и они столкнулись. Это же правило действует для обгона по встречке.
- **Объезд с другой стороны (с 02.12).** Если левее полосы нет (машина уже в крайней левой) или она занята, застрявший объезжает медленного справа. Правая полоса должна быть свободна (30 м сзади, 50 м впереди), и в ней на 120 м вперёд не должно быть никого медленнее того, кто держит (запас 2 м/с). Только на прямой: 29.11 в 11:00 похуиста на 112 км/ч сдвинули вправо в правом повороте, он вылетел с дороги и встал поперёк перед игроком, поэтому тогда объезд справа убрали совсем. Так же уходят вправо обычные, застрявшие за медленным. 02.12 Интегра DC5 после обгона в левой полосе 17 с тащилась за спокойной машиной, которую Earth заспавнила прямо перед ней, а правая полоса рядом ехала быстрее.
- **Похуист вклинивается ближе (с 02.12).** Обгоняя на дороге в несколько полос, похуист перестраивается, если сзади в новой полосе свободно 12 м, а не 30, как у остальных. Когда задний быстрее, запас растёт, как и раньше. 02.12 та же Интегра на 120 км/ч обошла справа машину в левой полосе на 105 км/ч и упёрлась в колонну в правой. Влево уйти не могла: обойдённая машина была в 8–20 м сзади, а требовались 30 м.
- **Пауза после обгона на многополосной дороге — 5 с** (на встречке по-прежнему 10 с). С 10 с машина, только что ушедшая влево, ничего не могла сделать, когда перед ней появлялся медленный.
- **Только на прямой.** Любое перестроение (и удержание полосы, и обгон) разрешено, только если дорога на 4 с пути вперёд (не меньше 150 м) поворачивает не больше чем на 8°. Само перестроение растянуто на 4 с пути, не меньше 60 м.
- **Сразу в своей полосе.** На дороге с двумя и больше полосами в одну сторону мод сам выбирает, в какую полосу поставить перерождённую машину (и при перерождениях Earth, и у штатного трафика). Сама игра ставит в случайную полосу, и половина машин оказывалась слева. На двух полосах все появляются справа; на трёх и больше по тем же местам поперёк дороги, что и при езде (см. «Полосы по скорости»). Если место в выбранной полосе занято (другая машина ближе 15 м вдоль дороги в той же полосе или едет к этому месту и будет там быстрее чем через 3 с; 01.12 в 14:13 Фаэтон поставили в 17 м перед только что разогнанным до 25 м/с Wendover, и через секунду они столкнулись), берётся ближайшая свободная полоса, а если заняты все, полосу выбирает игра. Игра проверяет место только по оси дороги: 30.11 в 17:00 Audi A7 поставили прямо на Audi S5 в правой полосе, A7 сломалась и встала, S5 прижалась к обочине, а Фаэтон и игрок за ними едва не собрали кучу.
- **Не сразу после спавна.** Первые 6 с после появления машина полосу не меняет. Не меняет и тогда, когда скорость за секунду выросла больше чем на 2 м/с (разгон после спавна) или упала больше чем на 3,5 м/с (резкое торможение). До 02.12 торможение тоже ограничивалось 2 м/с, и машина, плавно тормозившая за медленным (2–3 м/с за секунду), считалась «нестабильной» и из-за него не выходила. Раньше машина начинала перестраиваться через полсекунды после спавна, на 30 км/ч. BeamNG.Earth в этот момент разгонял её до 95 км/ч, её мотало по дороге, и в конце концов она вставала поперёк.
- **Когда полоса считается свободной.** 30 м сзади (больше при быстром догоне) и 50 м впереди, в 100 м нет перекрёстка, и за последние 5 с в эту полосу рядом никто не перестраивался.
- **Возврат.** Через несколько секунд ИИ сам возвращается в свою полосу. Для обгона это как раз нужное поведение.
- **Обгон остальных.** Обычные и спокойные тоже обгоняют, если застряли за машиной, которая едет медленнее 85% от скорости, которую хочет водитель (фура). Обычный обгоняет через 4 с, спокойный через 6 с, с теми же проверками, что и похуист. Свой модуль обгона BeamNG.Earth (`overtake`) мод на это время выключает (галочка «Switch BeamNG.Earth's own speeding off» вместе с «Two lanes one way»), а потом включает обратно. Если работали оба, два сдвига складывались, а обгон Earth и возврат вправо от мода спорили друг с другом. Машина виляла в полосе.
- **Не висеть на разметке.** После перестроения мод смотрит, где машина. Это происходит через столько времени, сколько само перестроение занимает на её скорости (не меньше 4 с). В полосе считается, если машина ближе четверти ширины полосы к её центру. Если машина застряла посередине (ИИ сдвинул план только частично), она один раз получает добавочный сдвиг к центру ближайшей полосы. 30.11 в 19:30 похуист на W126 после перестроения шёл в 1,2 м от центра полосы, по разметке.
- **Пауза.** На паузе (и когда физика стоит) часы мода тоже стоят, мод ничего не шлёт машинам и не пишет лог. 30.11 машины 110 минут стояли на паузе, а часы мода шли: Фаэтон за это время 197 раз «начинал обгон» и бросал его.
- **Результат 29.11 в 10:56.** Из 27 перестроений 17 удались. В остальных 10 ИИ сдвиг полностью проигнорировал: машина осталась на месте с точностью до сантиметров. Значит, дело не в том, что мод неверно определяет полосу. Почему ИИ иногда не принимает `laneChange`, пока не ясно.
- **Полосы по скорости.** На двух полосах все держатся правой, похуисты тоже: в левую уходят только обгонять. Раньше похуисты ехали в левой, и в потоке их было видно сразу. Но примерно 30% похуистов (решается при каждом новом водителе) едут в левой всю дорогу, как раньше все, для реализма. На подписи над машиной у таких стоит `reckless (left)`, в логе `left: true`. Перерождённые такие сразу появляются в левой полосе. На трёх полосах и больше (с 02.12) у каждого водителя своё место поперёк дороги (`S.LANE_PREF`, от 0 = крайняя правая до 1 = крайняя левая). Спокойные получают 0–0,3, обычные 0,15–0,6, похуисты 0,4–0,8; доля полос на дороге — это его полоса. На трёх полосах спокойные все в правой, обычные 40% в правой и 60% в средней, похуисты 2/3 в средней и 1/3 в левой. На четырёх и больше так же растягиваются. Крайняя левая остаётся тем 30% похуистов, что держатся левой, и обгонам. При среднем составе (30/55/15) справа налево получается: 3 полосы — 52% / 40% / 8%; 4 полосы — 37% / 38% / 19% / 6%; 5 полос — 26% / 34% / 30% / 5% / 5%. Раньше все обычные и похуисты занимали вторую справа, а полосы левее на 4–5-полосных дорогах стояли пустыми.
- **Как и когда.** Перестроение идёт по одной полосе через `ai.laneChange`. Только если соседняя полоса свободна (30 м сзади, 60 м впереди), в 400 м нет перекрёстка или развилки (ИИ заранее занимает полосу под поворот), и обычные не перестраиваются перед медленной машиной в той полосе.
- **Не спорить с маршрутом.** Если машина после удачного перестроения сама вернулась меньше чем через 90 с, ей эта полоса нужна по маршруту. Мод оставляет её в покое на 45 с, при следующем возврате на 90, потом на 180 (не больше 240). Без этого 29.11 в 11:39 одну машину переводили вправо 7 раз за 8 минут: туда-сюда.
- **Перезагрузка дорог посреди перестроения (с 01.12).** BeamNG.Earth то и дело пересобирает дорожный граф (в логе `reload`). ИИ при этом выбрасывает свой маршрут (`currentRoute = nil` в ai.lua) и строит новый от того места, где стоит машина, в ближайшую к ней полосу. Если машина не прошла и половины перестроения, её уводило обратно, и получалось виляние влево-вправо. Так вилял Гранд Маршал: перестраивался на 130 км/ч, а через 3 с граф пересобрался. По логам за шесть сессий перестроения по стилю срывались в 57% случаев, если в них попадала перезагрузка, и в 30% без неё. Обгонные не срывались ни разу. Теперь через 0,3 с после перезагрузки мод заново отправляет машине остаток сдвига, один раз на каждую перезагрузку (`laneReload` в логе), но только если целевая полоса всё ещё свободна. Если она занята, перестроение отменяется, и машина остаётся в полосе, которую выбрал сам ИИ (`laneReload` с `dropped`). В первой версии (01.12) остаток отправлялся не глядя: reckless дослал перестроение в полосу, где за 3,6 с успели оказаться Гольф и ещё одна машина, и зацепил Гольф (02.12).
- **Отмена перестроения считается от маршрута ИИ (с 02.12).** `ai.laneChange` сдвигает не машину, а маршрут ИИ. Отмена раньше считала сдвиг назад от того места, где физически стоит машина. Машина, ещё не успевшая сдвинуться, получала почти нулевой сдвиг, и маршрут оставался в чужой полосе: отмена ничего не делала. Так и вышло с Гольфом: отмена из-за машины рядом сработала в 374,1 с, а reckless всё равно доехал в полосу Гольфа. Теперь мод запоминает, где маршрут (в целевой полосе после команды, в ближайшей к машине после перезагрузки графа), и возвращает его оттуда на всю ширину полосы.
- **Проверка.** После перестроения мод проверяет, сменилась ли полоса. Если нет (`laneNoEffect` в логе вместе с геометрией дороги), следующая попытка через 10 с, потом через 20, а после третьей неудачи подряд машину он не трогает 4 минуты. В любом случае не чаще раза в 12 с. Раньше неудачные попытки повторялись каждые ~15 с бесконечно, и машина дёргалась в полосе: «непонятно, перестраивается или нет» (30.11).
- **Почему не обёртка.** Подменить внутренний выбор полосы ИИ (`getBestLane`) не вышло: песочница Lua машин в BeamNG запрещает `debug.setupvalue` («function not allowed by sandbox», 29.11 9:46).
- **Не лезть под игрока (с 01.12).** Пока кто-то быстро догоняет машину сзади в её же полосе, она не перестраивается ни внутрь, ни наружу: догоняющий объедет с любой стороны. Раньше запрещалось только перестроение внутрь, и машины уходили в ту полосу, куда как раз выруливал игрок. В логе так было три раза за вечер: игрок в 16–35 м сзади в той же полосе, догоняет на 5–18 м/с, а машина уходит в соседнюю.
  - Отдельно для игрока: машина не перестраивается, если он в её полосе, в целевой или между ними, от 15 м впереди до 40 м сзади. Если игрок догоняет, зона сзади растёт на 4 с сближения. Ограничение действует при любой его скорости, потому что игрок может в любой момент добавить газу. Если игрок едет медленно впереди в той же полосе, это не мешает: машина может выйти и обогнать его. Обгоняющая машина, которая уже едет в соседней полосе, тоже не перестраивается, ей ничего не мешает. Вернуться перед игроком она сможет, только уйдя от него на 15 м вперёд, и только если он не догоняет быстро. Если игрок едет вровень с машиной, которую ИИ хочет обогнать, ИИ ждёт, пока игрок проедет вперёд или отстанет больше чем на 40 м.
  - **Игрок просто едет следом (с 02.12).** Если машина хочет перестроиться (застряла за медленным, объезжает препятствие или возвращается в свою полосу по стилю), а игрок едет за ней в её же полосе, не догоняя (меньше 1,5 м/с разницы) и посередине полосы (не смещён в сторону перестроения больше чем на 0,2 ширины полосы), игрок не мешает. 02.12 похуист на Фаэтоне стоял в правой за медленной машиной при пустой левой, игрок шёл за ним в 30 м на 106 км/ч против его 103, и Фаэтон так и не вышел. Так же объяснялось «всё чаще спокойные и обычные едут по левой»: игрок видит как раз тех, кто рядом с ним, а возвращаться вправо при игроке сзади им было нельзя. Если игрок догоняет или уже выруливает, правило прежнее.
- **Поворотники (с 02.12).** `ai.laneChange` поворотник не включает (ИИ BeamNG сам мигает только перед поворотами на перекрёстках), поэтому мод включает его сам, в сторону перестроения. Спокойные включают за ~2 с до манёвра, обычные за ~1 с, похуисты прямо с началом. Если за это время полоса занялась, перестроение отменяется и поворотник гаснет (`signalDrop` в логе). Выключается через секунду после конца перестроения (оно идёт 4 с пути). Так же поворотник горит при объезде препятствия, при отмене перестроения (в обратную сторону), на обгоне по встречке: при выезде (спокойные и обычные сначала мигают, потом выезжают) и при возврате. На сдвиги меньше 1 м (доводка к центру полосы) поворотник не включается, поверх аварийки тоже. Гасит мод только тот поворотник, который включил сам; сигналы ИИ на перекрёстках он не трогает. Команда всегда «выключить и сразу включить»: в игре у машин трафика просто «включить» иногда не зажигало сигнал (значение в электрике оставалось 0 с первого кадра), а так он загорался и держался.
- **Поджали похуиста — он газует (с 02.12).** Если похуиста в его полосе поджимают сзади (ближе 18 м или меньше 1 с до него при его скорости, и задний не отстаёт больше чем на 1 м/с) дольше 1,5 с, а впереди в его полосе свободно (80 м или 3 с хода) и дорога прямая, он едет агрессивнее: +0,2 к агрессии ИИ, не выше 0,92. Это держится ещё 6 с после того, как поджимать перестали. Появилась машина впереди — сразу обычная агрессия. Ограничения скорости (камеры, край загруженной земли) остаются. В логе `pushed`.
- **Посигналь или моргни — уступят (с 02.12).** Мод следит за гудком и дальним светом машины игрока (`core_vehicleBridge`, каждый кадр, чтобы не пропустить короткое моргание). Нажал гудок или включил дальний (моргнул) — любая машина (любой стиль), которая едет впереди в его полосе не дальше 70 м, уходит в полосу правее (в левостороннем движении левее), с поворотником. Сигнал помнится 10 с: если справа сейчас занято, машина уйдёт, как только освободится. Встать перед попутной в той полосе можно, если та в 12 м позади (больше, если она быстрее), а не в 30, как при обычном перестроении. Дорога должна быть прямой. После этого машина 20 с остаётся там: не возвращается и не обгоняет. Если правее полосы нет, ничего не происходит. В логе `playerCue` (сигнал игрока), `yield` (кто уступил) и `yieldNo` (почему не уступил: `lane busy`, `bend`, `no lane to the right`). В первой версии сигнал действовал 3 с, а нужно было 30 м свободных сзади. 02.12 «Пассат» (simple_traffic), которому игрок моргнул пять раз за 25 с, ушёл вправо только после пятого: рядом с игроком в правой шла машина в 14–35 м позади него с той же скоростью.
- **Смотреть в полосу, куда перестраиваешься.** Перед перестроением целевая полоса должна быть свободна: сзади на 30 м плюс 5 с сближения с тем, кто догоняет быстрее (раньше 3 с). Например, при 200 км/ч против 90 это ~180 м. Пока перестроение идёт, машина каждые полсекунды смотрит в целевую полосу. Если там кто-то оказался рядом (от 6 м сзади до 8 м впереди) или догоняет так, что будет рядом в пределах 2,5 с, а машина ещё не переехала за середину, она возвращается обратно.
- **Не ехать бок о бок.** Если машина 4 с идёт рядом с другой в соседней полосе (ближе 12 м вдоль дороги, разница скоростей меньше 7 км/ч), та, что правее, на 8 с сбавляет на 7 км/ч, а левая прибавляет столько же. Так они расходятся. Похуист сбавляет на 7 км/ч от скорости, которая была в начале, один раз. Раньше планка каждые полсекунды опускалась ниже текущей скорости, и похуист рядом с игроком сползал с 93 до 22 км/ч на пустой дороге.

**Одна полоса в каждую сторону** (галочка «One lane each way»). Похуист обгоняет того, кто тупит перед ним по встречке:
- **Обычные тоже (с 01.12).** Обычный водитель обгоняет по встречке, если машина впереди едет медленнее ограничения и медленнее 90% его желаемой скорости уже 5 с. Перевес у него +8 м/с вместо +11, запас встречки 120 м вместо 60, скорость на обгоне — его обычный потолок. Спокойные по встречке не обгоняют.
- **Скорость на обгоне (с 01.12).** Пока обычный обгоняет, его потолок поднимается до скорости обгоняемого +12 м/с, но не выше 1,3 ограничения (и никогда не ниже его собственного потолка). Похуист и так без ограничения.
- **Уйти от того, кто догоняет, сразу после респавна (с 01.12).** Если машину поставили на дорогу, а сзади в её полосе её быстро догоняет другая (доедет быстрее чем за 4 с сближения, но не меньше 15 м), мод сразу (через 0,15 с) разгоняет её до скорости догоняющего, максимум 130 км/ч. Свежие респавны мод проверяет каждый кадр, а не раз в 0,5 с, как остальное. Раньше BeamNG.Earth поставил машину в 26 м перед только что разогнанной до 85 км/ч, и через 0,6 с та въехала ей в зад: мод заметил респавн с опозданием до 0,5 с и разгонял ещё через 0,6 с.
  - **Ложные догоняющие и слабые машины (с 02.12).** Скорость «догоняющего» больше 90 м/с (324 км/ч) не считается: у машины, которую Earth только что переставил, в данных трафика скорость равна её скачку, и в логах были «догоняющие» на 37 000–149 000 км/ч. Из-за них машины разгонялись зря. Слабые машины (меньше 100 л.с./т: фургоны, пикапы, Lansdale, Covet) от догоняющего разгоняются только до своей обычной стартовой скорости, не до его. 02.12 в 22:14 H-Series (2,4 т, 82 л.с./т) поставили в 200 м перед игроком на 190 км/ч, мод толкнул его к 130, он набрал 84, его начало водить на ±12° по полосам, и игрок в него въехал. После разгона так «водит» 2,5% машин против 0,7% без него, чаще всего тяжёлые и слабые.
  - **Разгон после респавна смотрит на машину впереди (с 03.12).** Earth сам разгоняет каждую переставленную машину через 0,4 с до 90% ограничения и не смотрит, кто перед ней. Мод-машины (ВАЗ, Фаэтон, SLS) он толкает только до 14 м/с, чтобы их не крутило. Когда Earth переставлял мод-машину и обычную в одну секунду в 20 м друг за другом, задняя через секунду шла 31 м/с, передняя 12, и задняя въезжала в неё. В логе 03.12 так случились 33 аварии из 49, а мод-машины из-за этого респавнились ~240 раз против ~97 у обычных: авария → респавн → снова авария. Теперь мод каждый кадр, пока машина только что поставлена (1 с), ищет машину впереди в её полосе (до 100 м, сбоку не дальше 2,2 м, в ту же сторону) и ограничивает толчок: скорость передней (у только что поставленной мод-машины — её будущие 14 м/с) плюс расстояние сверх 12 м, делённое на 4 с. Если выходит меньше 3 м/с, толчка нет: машина трогается сама. Две обычные машины, поставленные вместе, не ограничиваются: Earth разгоняет их одинаково. Ограничение снимается через 3 с после респавна; в логе событие `pushCap`.
- **Левостороннее движение.** Сторону движения мод каждый тик берёт из правил карты (`rightHandDrive`, BeamNG.Earth ставит его по стране). По ней зеркалятся: полоса по стилю (спокойные держатся левой), обгон внутренней полосой и по встречке справа, «кто снаружи» при езде бок о бок, полоса при респавне. С 01.12 так же зеркалятся и угаданные полосы дорог без данных о полосах. Раньше для них всегда бралась правосторонняя схема, и в Англии или Японии мод мог принять свою полосу за встречную.
- **Развороты при затыке (с 01.12).** Штатный ИИ BeamNG, простояв 4 с с машиной, повёрнутой к нему (2 × `trafficWaitTime` = 2 с), строит маршрут в обратную сторону и разворачивается, иногда в несколько приёмов поперёк дороги. Так D-Series застрял в середине левого поворота, пока шли встречные, и развернулся в три приёма перед игроком, задев машину сзади. Мод ставит `trafficWaitTime` = 5 с (отправляется вместе с каждой командой скорости): разворот только после 10 с затыка. Дольше стало и максимальное ожидание на перекрёстке, если рядом другие машины: 5 с вместо 2. Если перекрёсток свободен, машина едет сразу.
- **Плавный возврат (с 01.12).** Обогнав (или бросив обгон как «застрял» / по времени), машина возвращается в свою полосу сдвигом за 4 с пути (не меньше 60 м), и только потом мод включает `driveInLane("on")` с `ai.reset()`. Раньше `ai.reset()` сразу перестраивал маршрут в свою полосу, и машина дёргалась туда на нескольких метрах. При отмене из-за встречной возврат по-прежнему сразу; если во время плавного возврата встречная оказывается близко, тоже сразу.
- **Когда.** Медленная машина впереди ближе 45 м, едет медленнее, чем хочет похуист (он хочет 1,5 ограничения, но не меньше ограничения +29 км/ч: на «семидесятке» ~105; до 01.12 было ограничение ×1,3, и обычный на 83 км/ч не считался медленным), и не быстрее 1,25 ограничения +7 км/ч, держит его уже 2 с. При ограничении +7 км/ч (до 01.12) обычный на 78 км/ч по дороге «70» три минуты держал за собой похуиста на Фаэтоне.
- **Режим скорости во время обгона.** `ai.reset()` в начале и в конце обгона перезапускает ИИ, и трафик игры после этого сам возвращает режим «по правилам» (`legal`, до ограничения дороги), уже после команды мода. 01.12 Фаэтон обгонял на 70 км/ч машину, ехавшую 83, и за 6 с не продвинулся ни на метр. Теперь мод весь обгон и 2 с после каждого `ai.reset()` повторяет режим скорости на каждом такте.
- **План.** Обгон с перевесом +8 м/с должен занять не больше 9 с. Дорога прямая на всю длину манёвра (поворот не больше 10°), без перекрёстка.
- **По мощности машины (с 01.12).** Перевес скорости на обгоне считается от мощности на тонну: л.с./т ÷ 12, от 4 м/с до перевеса стиля. В расчёт времени обгона добавлен разгон: л.с./т ÷ 35, от 1 до 3,5 м/с². Слабым машинам обречённые обгоны просто «слишком долги». 01.12 в 03:19 похуист на Wendover (136 л.с., 1,7 т, 79 л.с./т) 4 раза подряд выходил обгонять, и каждый раз встречная успевала подъехать. Потом полез обгонять машину на 87 км/ч по плану +40 км/ч и 8,6 с шёл рядом.
- **Повторы после отмены.** Каждая отмена подряд удваивает паузу до следующей попытки (10 → 20 → 40 с, не больше 120). Удачный обгон сбрасывает счётчик.
- **Брошенный обгон: сначала пропустить.** После «застрял» или «время вышло» машина остаётся на встречке, сбрасывает скорость (обгоняемый −3 м/с) и ждёт, пока обгоняемый уйдёт вперёд на 8 м (не дольше 6 с). Только потом она плавно возвращается. Если подъехала встречная, возвращается сразу. Раньше Wendover после «застрял» сразу полез в полосу и въехал в бок машине, которую обгонял. Пауза 25 с после «застрял» теперь отсчитывается от возвращения в полосу.
- **Направление дороги по самой машине (с 01.12).** Систему координат дороги (впереди/позади, своя полоса/встречка) мод строит по направлению самой машины. Узлы `tracking.n1/n2` трафик игры разворачивает по ходу машины только на двусторонних рёбрах и только при своём обновлении. Когда ребро было повёрнуто против машины, «впереди» и «позади» менялись местами. 01.12 в 03:30 похуист не засчитал обгон завершённым, хотя обогнанная машина была уже в 36 м позади. Он продолжал «обгонять» медленную колонну в своей полосе, принимая её за встречку, а на отмене влетел в неё. Начался завал, и в него на 120 км/ч въехал Audi, только что закончивший свой обгон.
- **Полоса обгона занята.** Обгон не начинается, если на встречной полосе уже есть попутная машина (кто-то обгоняет): от 40 м сзади (плюс 4 с догона, если она быстрее) до 60 м впереди. 01.12 в 03:14 обычный на Wendover выехал на обгон, когда рядом по встречке уже шёл обгонявший его Фаэтон. Оба отменили обгон, Фаэтон влез перед Wendover, и они столкнулись.
- **Встречка.** Встречная полоса должна быть свободна на `время × (своя скорость + встречная) + 60 м`. Встречную машину, которую не видно, мод считает едущей со скоростью ограничения, но не меньше 90 км/ч.
- **Колонна.** Обгоняется вся колонна впереди: машины в его полосе, между которыми меньше 35 м. План считается до последней из них.
- **Манёвр.** `ai.reset()`, потом `ai.driveInLane("off")` и `ai.setSpeedMode("off")`, затем сдвиг на встречную полосу. Порядок важен: `ai.reset()` в режиме traffic сам включает `driveInLane("on")` и `legal`. До 01.12 команды шли в обратном порядке, и каждый обгон оставался в своей полосе на скорости ограничения, пока его не бросали как «застрял». Перевес на обгоне теперь +11 м/с (было +8): две машины в колонне на 60–70 км/ч раньше всегда выходили «слишком долго». В своей полосе ИИ BeamNG через осевую не уходит никогда. Без своей полосы ИИ сползает к оси дороги, поэтому сдвиг повторяется каждые 0,45 с, пока машина дальше 0,5 м от центра встречной полосы.
- **Конец.** Когда похуист на 12 м впереди последней машины колонны, включается `driveInLane("on")` и `ai.reset()`, и он возвращается в свою полосу.
- **Отмена.** Если появилась встречная машина меньше чем в 3,5 с хода, или любая машина на встречке ближе 40 м: возврат в свою полосу и откат за колонну на 4 с. Если за 7 с (было 5: сразу после сброса ИИ на секунду притормаживает) похуист не продвинулся вдоль колонны хотя бы на 3 м, он возвращается сразу, а следующая попытка будет не раньше чем через 25 с. Обгон бросается и через 14 с, а следующий возможен не раньше чем через 10 с.
- **Отмена, когда колонна уже позади.** Откатываться за первую машину колонны мод велит, только пока похуист рядом с ней. Если он уже на 8+ м впереди последней машины колонны, он встаёт в полосу перед ней и не тормозит. Если обогнал первую, но не последнюю, откатывается за последнюю. 01.12 в 02:22 Passat обогнал колонну из машины и игрока, на отмене встал перед игроком в 9 м и тормозил до 52 км/ч, чтобы вернуться за первую, и игрок в него въехал.
- **Припаркованные машины.** Парковка игры держит их вне `map.objects`, поэтому мод добавляет их из `gameplay_parking.getParkedCarsList()`. Учитываются они только в проверках встречной полосы (свободна ли, пора ли отменить обгон). Обгоняемыми и «впереди в моей полосе» они не считаются. До 01.12 обгон по встречке не видел машину, стоящую у её края, и въезжал в неё.
- **Нет данных о полосах.** У части рёбер графа Earth полосы не указаны, и мод там вообще не обгонял («no lanes on the road»). Теперь полосы угадываются по ширине: двусторонняя от 5,5 м — по одной в каждую сторону, от 12 м — по две; односторонняя — по полосе на каждые 3,5 м (1–4).

**Жёлтый свет** (галочка «Run yellow»). Похуисты проезжают на жёлтый, а не тормозят перед ним. Для этого мод подменяет то, как ИИ видит сигнал светофора, только у машин-похуистов. Остальные машины видят светофор как обычно.

## Невидимые препятствия на дороге (деревья BeamNG.Earth)

Галочка «Invisible obstacles on the road», включена по умолчанию.

- **В чём беда.** Деревья в BeamNG.Earth — это элементы леса (Forest). Столкновения у них появляются и пропадают только при пересборке столкновений (`be:reloadCollision`). Убранное дерево с экрана исчезает сразу, а в физике остаётся до следующей пересборки. Убирая деревья, Earth сам пересборку не просит. Пересборки у неё бывают реже раза в 30 с: на ходу ниже 90 км/ч она их откладывает, а 30.11 между двумя прошло 80 с. А лес, сдвинутый при переносе мира к новой точке отсчёта, рисуется на новом месте, тогда как его столкновения остаются на старом. В логе 30.11 было 14 аварий трафика без единой машины ближе 30 м. 4 из них случились через 1–2 с после того, как Earth переставила машину на 200–290 м вперёд игрока.
- **Что делает мод.** Каждые 0,5 с машины трафика ближе 320 м к тебе смотрят вперёд по ходу двумя статическими лучами, на 0,75 м и на 0,45 м над землёй (второй ловит низкое: пень, камень). Смотрят на 4 с пути, от 15 до 150 м (до 02.12 было 2,5 с и 100 м), при любой скорости от 1 м/с. 30.11 в 21:43 похуист на 195 км/ч при прежних 60 м (1,1 с) увидел убранное дерево за 7,6 м и разбился. Раньше смотрели только с 21 км/ч, и в 21:35 машина, трогавшаяся с места, заметила препятствие лишь за 3 м и въехала в него. Препятствие засчитывается, если оно стоит на самой дороге (в пределах полуширины её ребра графа) и торчит из земли выше 0,35 м: склон или бордюр не считаются. Тогда мод ищет деревья Earth в 3 м от этого места. Позиции деревьев читаются один раз и запоминаются: раньше поиск занимал время и разрешался раз в секунду на всех, и препятствия у остальных машин в эту секунду не проверялись. Длинные предметы (отбойник, забор, стена) в пределах 10 м считаются видимыми: их «позиция» в Earth — это один конец.
  - **Видимого дерева нет** (или есть только дерево сдвинутого леса). Мод просит Earth пересобрать столкновения вокруг этого места (`roads.requestCollision` с рамкой, по её собственному правилу срочности). Если машина доедет до препятствия меньше чем за 4 с, её, когда ты её не видишь, переставляют в другое место. Когда видишь, она тормозит и встаёт за 20 м до него. Стоит, пока препятствие не пропадёт или пока ты не отвернёшься (тогда её переставляют), но не дольше 20 с, после этого её переставляют в любом случае. Раньше видимую машину только сбавляли до 11 км/ч, и в 21:35 она всё равно въехала.
  - **Видимое дерево сбоку, не на пути машины.** Мод его не трогает, только пишет в лог.
  - **Позиции деревьев не прочитались.** Мод только просит пересборку, если предмет не стоит прямо на пути.
- **Видимые предметы на полосе (с 02.12).** Earth иногда ставит на дорогу здания из OpenStreetMap: 02.12 на М-12 «кубик» перекрыл две полосы у пункта оплаты. Ещё бывают бетонные блоки внутри широкой дороги. ИИ BeamNG объезжает только машины, а статичные предметы не видит вообще, поэтому в такое въезжали все по очереди: такси, пикап, а 01.12 ещё двое в бетонные блоки. Теперь препятствием считается всё, что стоит у машины на пути, видимое оно или нет.
  - **Лучи.** Их стало четыре: по центру на двух высотах и по углам машины, в 0,8 м вбок (кубик стоял на полполосы, и в него били углом). Дальность — 4 с пути, до 150 м.
  - **«На пути».** Поперёк дороги предмет стоит в пределах 1,8 м от того места, где едет машина (до вечера 02.12 было 1,3 м: 200BX, чуть повёрнутый к стене, задел её в 1,5 м от своей линии). Сам предмет должен быть на дороге: не дальше её полуширины + 2 м от отрезка графа, а не от его продолжения. Иначе фонарь в 95 м от дороги за поворотом считался «на пути», и машины тормозили перед ним с 94 м. Отрезки берутся на два ребра графа вперёд и назад, потому что на 150 м впереди дорога обычно уже на следующем ребре. Отсчёт идёт от осевой дороги там, где стоит машина, и там, где стоит предмет. Поэтому отбойник на внешней стороне поворота, в который луч упирается по прямой, препятствием не считается, и стоять перед каждым поворотом машины не будут. Ребро чужой улицы на перекрёстке тоже не считается.
  - **Если ты машину не видишь,** её переставляют в другое место.
  - **Если видишь и рядом есть свободная полоса в её сторону,** она перестраивается туда. Свободная — это без машин в 30 м сзади и 50 м впереди, без тебя рядом и без того же предмета на ней (это проверяет свой луч). Нужно ещё место для перестроения: 70% его длины. После этого машина не возвращается в свою полосу, пока не проедет предмет и ещё 4 с.
  - **Иначе она плавно тормозит и встаёт за 20 м до предмета** (замедление 3 м/с²), а не бьёт по тормозам сразу, как раньше. Стоит, пока ты не отвернёшься, тогда её переставляют. Через 20 с её переставляют, даже если смотришь: раньше в этот момент её отпускали, и она въезжала в препятствие, которое никуда не делось.
  - **Каждая машина.** Раньше реагировала только первая машина, заметившая препятствие, а следующие ехали в уже известное.
  - **Земля поверх дороги.** Если луч упёрся в саму землю (`TerrainBlock`: Earth не срезала холм или насыпь под дорогу, как 02.12 на М-12 у Лугового), это препятствие (`kind: ground`), какие бы деревья и фонари ни стояли рядом. Раньше фонарь в 2,3 м от места удара превращал стену в «видимое дерево сбоку», и 200BX заметил её за 14 м, а отреагировал за 2,4 м.
  - **Пока тормозит, смотрит дальше.** Машина, которая тормозит перед дальним препятствием, каждые 0,5 с снова пускает лучи. Если на пути появилось что-то ближе, она встаёт уже перед ним (`obstacleNearer` в логе). Раньше зелёная машина тормозила к точке у дальнего фонаря и докатилась до стены земли, которая была ближе.
  - **Лог.** В `obstacle` добавились `inPath` (на пути), `across` (насколько в стороне), `moved` (в какую полосу ушла) и форма объекта (`obj`, например `TSStatic: slot_01373.cdae`). Для уже известного препятствия пишется `obstacleAgain`.
- **Ямы на дороге (с 02.12).** В BeamNG.Earth земля иногда проваливается воронкой поперёк дороги, и полотна дороги там нет. Трафик въезжал туда по очереди.
  - **Как ищутся.** Каждые 0,5 с мод проверяет землю впереди по ходу машины через каждые 4 м, на ту же дальность, что и лучи. Для каждой точки луч идёт вниз с высоты 2,5 м над землёй предыдущей точки, длиной 8 м. Яма — это если земли не нашлось совсем (провал глубже ~5,5 м) или она на 1,2 м ниже предыдущей точки. Это уклон 30%, таких дорог не бывает. Проверяются только точки на пути машины вдоль дороги. Поэтому кювет за поворотом, куда смотрит прямая, ямой не считается. Проверено 02.12 на 15 живых машинах трафика на М-12: ни одной ложной ямы.
  - **Что делает машина.** Если ты её не видишь, её переставляют. Если видишь, она плавно тормозит и встаёт за 20 м до края. Объезда соседней полосой нет: такая яма обычно на всю ширину дороги. Когда яма затянется (Earth достроит дорогу), машину отпускают. Earth мод просит пересобрать столкновения вокруг ямы. Через 20 с машину переставляют в любом случае.
  - **Лог.** `pit` (расстояние, глубина, видна ли машина, что сделано), после пересборки `obstacleAfterRebuild` с `kind: pit`.
- **Лог.** `obstacle` (что нашли: `unseen` / `ghostTree` / `tree`, расстояние, высота, форма ближайшего дерева, видна ли машина, что сделано), после следующей пересборки `obstacleAfterRebuild` (`gone`: пропало ли). При каждой аварии трафика пишется `crashLook`: лучи вокруг машины и ближайшее дерево. По этим записям будет видно, какой из двух механизмов виноват, и можно ли дочинить. В `obstacle` ещё есть `terrain` (насколько земля сразу за препятствием выше дороги: если столько же, сколько `h`, это сама земля торчит, а не предмет), а у удержанных машин `obstacleAway` / `obstacleLetGo`.
- **Первые результаты (30.11, 20:28–21:36).** Сработало 4 раза. Два препятствия пропали после пересборки, то есть это были убранные, но оставшиеся в физике деревья. Одно стояло посередине дороги и после пересборки осталось: это не удалённое дерево. Одно оказалось видимым фонарём. Из 20 аварий трафика 9 упёрлись в невидимое препятствие (дерева в 3 м нет), ещё треть случилась в первые 1–2 с после того, как Earth переставила машину.

### Убранные деревья — сразу пересборка (правка поведения BeamNG.Earth на лету)

- **Проверено в игре 30.11 через MCP-сервер игры.** Поставили три твёрдых дуба. Одно дерево убрали как Earth (`removeItem`), второе перенесли под карту как сама игра (`updateItem`, так делает `core/dynamicProps`). Через 3 с луч всё ещё упирался в оба. Одна пересборка `be:reloadCollision` (2–3 мс, ~1 950 объектов) убрала оба. Пересборки каждую секунду не повредили ни одну из 9 ехавших машин трафика.
- **Почему у Earth они висят.** Убирая твёрдые деревья, Earth пересборку не просит. Пока твоя машина едет медленнее 90 км/ч, она откладывает пересборки до 30 с (`roads.deferWhileRolling`): на 11–18 км/ч пересборка заклинивала колёса в рельефе.
- **Что делает мод.** Каждые 0,5 с он сравнивает твёрдые деревья Earth с прошлым разом. Если какое-то пропало в 400 м от тебя, мод просит пересборку (`roads.requestCollision`). Пока она не прошла, интервал пересборки Earth (`roads.RELOAD_EVERY_S`) сокращён с 6 с до 1 с, а ожидание «машина катится» действует только ниже 58 км/ч. После пересборки возвращаются значения Earth; при выгрузке мода и при снятой галочке «Invisible obstacles» тоже.
- **Лог.** `staleTrees` (сколько пропало, ближайшее), `staleRebuilt` (через сколько секунд прошла пересборка).
- **Дальние кучки не сталкиваются.** Главный источник ударов нашёлся 30.11 в 22:13 живыми лучами через MCP. Это «дальние кучки» Earth (`trees.FAR_ONLY`: одна модель-заполнитель вместо 4–8 деревьев лесного квадрата). Earth делала их твёрдыми в радиусе 200 м, как обычные деревья, а на низком качестве деревьев кучки начинаются уже с 101 м. Столкновение заполнителя — оболочка на весь квадрат, вместе с дорогой: вокруг было 412 твёрдых кучек, машина на 120 км/ч шла в 8,7 м от оболочки `oak_forest_group` на своей полосе. Мод вносит группы `FAR_ONLY` в `trees.NO_COLLIDE` и просит Earth пересобрать тайлы (`trees.refresh`). Одиночные деревья, которые эти кучки заменяют вблизи, остаются твёрдыми. После этого за ~4 минуты езды по лесу была одна лёгкая авария без препятствий вокруг, а до этого — около 13 за такое же время, многие тяжёлые. Проверено там же: тип дерева с `collidable 0` физический луч пропускает.
- **Правка для самой Earth.** То же самое в коде Earth лежит в `earth-patches/stale-tree-collision.patch` (локальная ветка `fix/stale-tree-collision` от dev, с тестами), чтобы предложить её разработчикам после одобрения. Править установленную Earth бесполезно: её лаунчер при запуске сверяет мод с исходником и перезаписывает его.

## Камеры

- **Откуда.** Реальные камеры из OpenStreetMap (`highway=speed_camera`) лежат в самом моде: `data/cameras_ru.csv`, 11 750 камер по России. Из игры их не скачать: BeamNG запрещает Lua подключаться наружу (`connect restricted`), а браузер интерфейса тоже не пускает запросы (`Failed to fetch`).
- **Обновление и другие страны.** Данные обновляются вне игры скриптом `powershell -File tools\update_cameras.ps1 RU` (для другой страны — её код, например `KZ`). Серверу уходит только код страны. Скрипт так же по очереди перебирает серверы Overpass и повторяет попытку, если они заняты.
- **Скачать камеры своей страны.** В BeamNG.Earth в окне мода под галочкой камер есть три кнопки:
  - «Download cameras: DE» (код страны, где ты едешь) кладёт в пользовательскую папку страницу `trafficDriverStyles/download_cameras_DE.html` и открывает проводник, где она выделена. Ссылку при этом копирует в буфер обмена. Сама игра сайт открыть не может: она пускает браузер только на свои сайты (в логе `unable to open webpage due to domain filter`).
  - Открой страницу двойным кликом. Она по очереди спрашивает публичные серверы OpenStreetMap Overpass (overpass-api.de, overpass.kumi.systems, overpass.private.coffee). Если сервер занят или не отвечает 4 минуты, страница переходит к следующему, а между кругами ждёт всё дольше. Получив ответ, она сохраняет `cameras_DE.csv` в папку загрузок браузера. Наружу уходит только код страны.
  - Старый сервер overpass.openstreetmap.fr с конца 2026 отвечает 403 «only available to white-listed usages», мод его больше не использует.
  - «Open the folder» открывает папку `trafficDriverStyles/cameras/`. Перенеси туда скачанный файл, имя и расширение не важны.
  - «Reload» перечитывает камеры без перезапуска игры.
  - На обычных картах страна неизвестна, кнопки скачивания нет.
- **Свои файлы.** Файлы в `trafficDriverStyles/cameras/` в пользовательской папке тоже подхватываются. Значения `maxspeed` вида `RU:urban` / `RU:rural` / `RU:motorway` читаются как 60 / 90 / 110 км/ч.
- **Трафик.** Перед камерой машины тормозят заранее и разгоняются снова, проехав её на 25 м. Спокойные доезжают до ограничения камеры, обычные до +9 км/ч, «похуисты» до +15 км/ч. Ограничение берётся из тега `maxspeed` камеры, а если его нет — с дороги.
- **Игрок.** За 500 м до камеры по курсу на экране появляется сообщение «Камера через 300 м · 60 км/ч».
- **На экране.** При включённых подписях над камерами висит жёлтая надпись CAMERA с ограничением.
- **Ограничение.** Работает только в BeamNG.Earth: нужен её перевод широты и долготы в координаты игры.

## Знак ограничения на экране

Галочка «Speed limit sign on the screen», включена по умолчанию.

- **Что видно.** Ограничение дороги, по которой ты едешь, в км/ч (в странах с милями — в милях, кратно 5). Знак нарисован как в стране, где ты едешь (её берёт из BeamNG.Earth):
  - США и Пуэрто-Рико: белая прямоугольная табличка SPEED LIMIT;
  - Канада: белая табличка MAXIMUM;
  - Швеция, Финляндия, Исландия: жёлтый круг с красной обводкой;
  - Япония: красная обводка, синие цифры;
  - остальные страны и обычные карты: белый круг с красной обводкой. Ограничение то же, по которому едет трафик: знак с дороги, иначе ограничение дорожного графа.
- **Камера.** Если в пределах 1,5 км по курсу есть камера, под знаком написано `CAM 350 m`.
- **Перемещение.** Знак можно перетащить мышью, игра запоминает место.
- **Если что-то сломается.** Если рисование знака выдаст ошибку, мод выключает знак и пишет в лог игры `speed sign: ...`.

## Окно настроек

Окно открывается клавишей **O**. Переназначить её можно в Options → Controls → Gameplay → «Traffic driver styles: open the window». Ещё окно открывается из консоли (`~`):

```
extensions.trafficDriverStyles.toggleWindow()
```

В окне можно:
- включить или выключить мод;
- задать доли стилей;
- раздать всем машинам новых водителей;
- включить подписи над машинами: стиль, потолок / ограничение и текущая скорость.

Настройки сохраняются в `settings/trafficDriverStyles.json` в пользовательской папке игры.

## Сборка и тесты

```
powershell -File build.ps1          # dist/traffic_driver_styles.zip
lua5.3 tests/test_styles.lua        # логика стилей
lua5.3 tests/test_ext.lua           # расширение на заглушках игровых API
```
