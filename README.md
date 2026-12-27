# Tideweave

Start at Baloa Cove on Kora-Tali. The paraw is tied up at the end of the
pier, a few steps west and then south from Koa. Walk down the pier and
press **E** to board. Release the movement keys, then press **F** to follow
the lights or hold **W** to sail by hand. Press **G** by the Port Solis
pier to step ashore.

The view stays clear while walking, swimming and sailing. If you pause
near an interaction, one short hint appears and fades. The action still works
after the hint disappears. Open **M** for the chart, bearings and tide.
At sea the chart also shows speed, wind, steering and trim advice.

The moored paraw at Baloa uses the `animgraph.paraw_sail` state machine.
Its `wind_gust` parameter switches between the two clips in `animations/`.
The player-controlled boat uses the sailing and buoyancy systems.

## Run the game

Use the Garnet workspace revision that includes the matching engine,
building, renderer and scene shards. Install Git LFS before initializing
the submodules. From the workspace root on macOS, run

```sh
git lfs install
git submodule update --init --jobs 8
git -C example-tideweave lfs pull
scripts/garnet build --project example-tideweave --profile archipelago
open example-tideweave/.garnet/dist/Tideweave.app
```

The profile builds an optimized Metal player with its own project, assets
and libraries. The source project also has `desktop-gl` and `desktop-vulkan`
targets. A development build uses the editable assets in this checkout.

To try a single maneuver, double-click [sea-trial.command](tools/sea-trial.command)
after building the release. Choose wind, storm, recovery or shark. Each
trial copies a voyage to a temporary folder and discards that copy when
you quit. To go straight to recovery, run

```sh
example-tideweave/tools/sea-trial.command recovery
```

### Controls

| Keys | Action |
| --- | --- |
| W A S D or arrows | Walk or swim. At the helm hold W to raise a reduced sail, S to back up with the paddle, A or D to steer. Release W to lower the sail. |
| Z / X | Haul in or ease the sheet. Watch for the sail to fill. |
| Shift | Sprint or hold for full sail while sailing by hand or on course. Release to reef. |
| E | Interact, board at a pier, climb from the water or grab the righting rope on the overturned hull. |
| Space | Jump off a ledge, climb out of the water or lean out with the rope taut. |
| F | Follow the marked passage or cancel the course. The guide steers and trims. Using the rudder, sail or sheet by hand cancels guidance. |
| R | Reverse the destination, including while following the course. |
| G | Step onto a pier within 12 m of its berth. Elsewhere Koa enters the water and the boat drops anchor. On the keel, let go. |
| Enter | After a fatal bite, return with the boat to the last port where Koa landed. Keep discoveries and Tali-Cords. |
| M | Toggle the chart. On foot, select a site with A/D and press Enter to pin it or clear the pin. A shark lining up a charge or pursuing a swimmer closes the chart. |
| Q | Cycle Low, Medium, High and Ultra. |
| L | Cycle the lighting. |
| Esc | Close the chart, leave an encounter or exit the game. |

The chart keeps time while open. If you stray from the passage, sail
back towards the lights before engaging **F**. The helmsman can join
within 82 m on the seaward side of each harbor.

### Sailing the channel

The red pennant at the masthead streams downwind. For speed, steer so it
flies across the boat and slightly toward the bow. The fastest point of
sail has the wind just aft of the beam. Sailing straight downwind is slower.
Point into the wind and the sail stalls. To make progress upwind, alternate
diagonal legs. The boom swings across when you tack.

Koa sits on the stern thwart holding the sheet and tiller. The sail fills
when trimmed and flutters when slack. As the boat picks up speed, the wind
the sail feels changes. Haul in with **Z** or ease with **X** to keep it
drawing. Check **M** if you need the direction of the next adjustment.

* **Squalls** travel across the sea on a three-minute cycle. The camera
  looks across the deck toward the incoming waves. Watch for a high
  white lip rising beside the boat. Release Shift early to reduce
  sail or turn the bow into the wave. If you stay broadside
  under full sail, the crest can lift one float clear, bury the other
  and roll the paraw past vertical. Try the storm trial twice to feel
  how much difference reefing makes.
* **Recovery** starts with a swim back to the hull. Press E to climb
  onto the keel, then E again to grab the rope. Hold the indicated A or D
  to carry it across to the opposite edge. Hold Space to lean out until
  the hull rolls upright. Letting go early lets the boat fall back. Koa
  drops into the water as it rights itself. Press E to climb aboard.
* **Sharks** pace a flank. When a shark raises its back and turns its
  snout in for a strike, steer away from its path. Two misses or a large
  enough gap break pursuit. In fair weather, set full canvas, trim for
  the fast reach and hold a lead above about 13 knots for several seconds.
  Repeated hits can overturn the paraw. A shark can still reach Koa in
  the water or at the start of a climb. Get onto the boat or keel quickly.

### Two itineraries

* **Kora-Tali** has about 11.8 hectares above mean sea level. Head uphill
  from Baloa and take the west fork through the nipa palms. Cross the
  boardwalk and follow the trail back through Banyan Wood. Blue glass
  marks the way into Tide-Glass Grotto. A second trail descends to Shell
  Strand on the east coast.
* **Solis-Vela** has about 68.3 hectares. Walk the stone waterfront of
  Port Solis and climb the switchbacks east of the citadel. Cross
  Cantora Pass and follow the bell arches to the aqueduct. Turn west
  through Vesper Forest to the citrus market of Limonara, or east to
  the windmills of Alto Vento. The upper road links both towns through
  Fonte Serena.

There are 12 chart sites and ten Tali-Cords. A discovery survives leaving
the island. The voyage saves periodically during play, after journal
changes and on clean exit. On macOS the default file is
`~/Library/Application Support/org.garnetengine.tideweave/saves/voyage.json`.
Set `TIDEWEAVE_SAVE_DIR` to an empty directory for an independent voyage.
Automated captures have saving disabled unless given such a directory.
Unknown save versions open read-only. A five-second warning appears once
the world is visible. The chart also shows the read-only status.
The log stores Koa's mode, position,
boat, heading, mooring, course, destination, tide phase, quality, discoveries
and pin. It also saves sheet trim, capsize and rope progress, the last
landing, a pursuing shark and a loss at sea. A restored shark lines up again
before ramming. An unfinished lean resumes with Koa holding the
rope. Local wake ripples, flying fish and NPC motion restart.

### Sea and graphics

A full tide takes 12 minutes of play and moves the water 32 cm above and
below mean level. Check the chart for the stage. The same datum drives
the surface, shoals, buoyancy, swimming and anchored objects. Coastal
shelter fades smoothly from 22 to 322 m beyond the islands' broad shelves.
A longer swell joins the shorter waves offshore. Watch for flying fish
skipping across the bow. The saved tide clock also drives the wind and
moving squalls. All tiers use the same sail, shark and breaker calculations.
Low draws fewer rain streaks and skips the local wake simulation.

| Quality | Ground radius in 64 m cells | Fish per school | Local rendering |
| --- | --- | --- | --- |
| Low | 3 | 5 | Analytic swell and buoyancy, short shadows, no planar reflection |
| Medium | 4 | 8 | Local wakes and spray, reduced reflection |
| High | 5 | 12 | Caustics, splash reabsorption, full reflection and ambient occlusion |
| Ultra | 5 | 16 | Finer near terrain, larger water simulation and particle budgets |

## Authoring and verification

Open the project with `scripts/garnet edit --project example-tideweave`.
Scenes streams the islands around Koa while you edit. Use Preview or Play
to run the voyage, including the sailing camera, weather and sea life.

* `scenes/archipelago.json` owns Koa, the camera, ocean and environment.
  Its `tideweave.archipelago` component sets the maximum terrain radius.
  Edit the harbors in `scenes/baloa_cove.json` and `scenes/solis_vela.json`.
  The streaming system partitions their entities and preserves the
  hand-painted terrain at the waterfront.
* `archipelago/chart.cr` defines local bounds, world offsets, berths,
  docks, trails, sites and passage waypoints. Keep site IDs stable across
  saves. To add an island, give it a district, shelf, height function,
  scenery, journal entries, chart layout and a navigable connection.
  The current helm switches between the two endpoints of one passage.
  Multiple exits from a port will need a destination chooser.
* `IslandIndex` looks up nearby coasts in 512 m sectors. The far skyline
  uses draw-only tiles up to 20 cells out. Ground keeps full-resolution
  height samples while mesh spacing changes between 1, 2, 4 and 8 m.
  The 16 m skyline and local meshes preserve shared edges. Detail cells
  load separately within two cells. Cell factories run on workers and
  produce detached entities. The main thread mounts them in batches.
* `archipelago/landscape.cr` grades roads and carves the marsh and grotto.
  `scenery.cr` and `landmarks.cr` place and build local architecture and
  vegetation. `sea_life.cr` and `shark_hunt.cr` steer swimmers.
  `marine_models.cr` builds their skinned meshes.
* `sail_trim.cr` computes true and apparent wind angles. `sailing.cr`
  applies sail, rudder, wave and impact impulses to the eight-point hull.
  `righting.cr` tracks the rope and Koa's weight over the gunwale.
  `sailing/` keeps the painted Lapidary hull and replaces its fixed spars
  and sail with a movable rig and a skinned canvas.
  Keep the CPU wave trains in `ocean.cr` and the inverse breaker in
  `sea_state.cr` in sync with `shaders/ocean_water.slang`.
* Koa stays a lit 2D pixel sprite on land, in water and on the boat.
  The seat or keel anchors the sprite's position. Both axes stay parallel
  to the screen as the camera swings and the boat rolls. The lean is
  drawn into the animation. Each frame
  in `char_koa_sail.png` uses the same 72×72 grid as Koa's walk cycle.
  `sailing/poses.cr` gives the sprite sheet and the rig the same hand
  positions. To rebuild the sheet after changing the poses, run

```sh
source <(scripts/garnet env --natives --for "$PWD/example-tideweave/spec")
(cd example-tideweave && crystal run art/sailing_sheet.cr)
```

* Building sources and cooked packs use Git LFS. The editor can read
  source GLBs and PNGs. The packaged player reads shared geometry and
  content-addressed KTX2 textures. Pack entries use forward slashes and
  resolve against the native buildings directory on every platform.
  After editing building assets, install
  `basisu` and regenerate both texture sets from the workspace root.

```sh
source <(scripts/garnet env --natives --for "$PWD/example-tideweave/spec")
(cd example-tideweave && crystal run --release tools/cook_buildings.cr -- metal desktop)
```

For project checks and shader verification, run

```sh
scripts/garnet validate --project example-tideweave --json
scripts/garnet test --project example-tideweave
scripts/garnet shaders build example-tideweave/shaders --check
```

The voyage specs walk both islands, sail in both directions, unload and
revisit cells and restore a save at sea. They exercise stalled and filled
sails, wave and shark capsizes, the rope sequence, both escape tactics,
death and return to each pier. Screen checks cover a clear view on land
and at sea, single-use hints, dialogue and the optional chart. The
content specs exercise the towns, coast, material packs, wildlife and
tidal waterline.

### Exploring coastal materials

In Workshop’s **Materials** tab, search for one of the names below
and select it under **Material Graphs**. Select a parameter to jump to
its node. Compare High and Low under **Shader quality**. Both tiers share the same controls.
Low uses one octave of value noise in place of four octaves of Perlin
noise and is the mobile default.

| Graph | What to try |
| --- | --- |
| `coastal_cliff` | Vary **Moss cover** and inspect how the height input breaks up the boundary between moss and basalt. |
| `wet_sand` | Raise **Water saturation** to darken patches of coral sand. Lower **Layer roughness** to give those patches a sharper reflection. |
| `solis_plaster` | Increase **Exposed clay** to wear through the pale limewash on a Port Solis wall. |
| `palm_frond` | Adjust **Gust speed** and **Tip travel**. The stem stays fixed at UV V = 0 and the tip gets full movement at V = 1. |
| `ocean_swell` | Compare the drifting foam color with the vertex motion. **Wave speed** and **Wave height** control the swell independently of the foam. |

For the moving graphs, use a subdivided mesh and play the preview.
The palm bends along X and the water moves along Y. To use a graph in a
scene, save it, choose **Bake for game**, then **Create Instance** and
assign the instance to a mesh. These examples leave existing scenes and
the sailing simulation unchanged. The water graph is a visual study and
doesn't supply wave heights to boats.

On a Mac with a graphical session and the Garnet shader compiler installed,
run the optional render check from the engine workspace. It bakes both tiers,
loads them into a fresh registry and compares OpenGL and Metal. The mobile
profile runs locally on the Mac.

```sh
export GARNET_HOME="$PWD"
source <(scripts/garnet env --natives --for "$PWD/scene-data/spec" \
  --for "$PWD/renderer-metal/spec" --for "$PWD/renderer-gl/spec" \
  --for "$PWD/platform-glfw/spec")
crystal spec -Dmaterial_gpu example-tideweave/spec/material_gpu_spec.cr
```

### Editing the battle HUD

Open `battle_commands` in Workshop's UI Builder. The existing asset ID now
covers the whole screen. It includes turn portraits, the opponent panel,
poise diamonds, the banner, four commands and a strip of party cards.
Use the `battle` theme for shared colors. The game loads both assets on
startup and mounts the HUD only during encounters.

#### Languages and fonts

Choose **Review → Language** in Workshop to compare the commands and
Perspectives list in English, Arabic or Japanese. In the player, set
`TIDEWEAVE_LOCALE` to `ar` or `ja` before launch. Regional tags such as
`ar-EG` and `ja_JP` use their base language. English is the default.
After building on macOS, run this from the project folder.

```sh
TIDEWEAVE_LOCALE=ar .garnet/dist/Tideweave.app/Contents/MacOS/Tideweave
```

Press **B** to enter battle and select the active character to open
Perspectives. Search for **دفء** or **ぬくもり** in the corresponding language
and equip Hearth Warmth. The selected skill changes without spending a
turn. The chart, dialogue, diagnostic combat log and named Workshop
scenarios still use English.

The `locales/` catalogs use stable IDs such as
`tideweave.loadout.skills.hearth_warmth.name` for table rows. Keep
`data/perspectives.json` as the source of English skill data and numbers.
The player uses that source for new skills until their translations exist.
Use **Reload UI languages** in Workshop after changing a translation.

The `Tideweave` font family loads Noto Sans Regular, Noto Sans Arabic
Medium and Noto Sans JP Medium from `fonts/` via Git LFS. Each folder
contains its SIL Open Font License. The static faces were generated from
[Google Fonts revision ba5b6e5](https://github.com/google/fonts/tree/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl)
using fontTools 4.69.1 `varLib.instancer --update-name-table`, with width
100 where available and weights 400, 500 and 500 respectively. Pinning
the Japanese weight avoids the variable font's thin default. Keep the
licenses, fonts, catalogs, screen assets and portrait sidecars together
in release profiles.

#### Validating changes

The project specs validate all registered UI screens at desktop, phone,
tablet and HD sizes. Missing themes and broken or stale component links fail CI even if a
saved snapshot can still render. Refresh the linked component in Workshop
and review the local overrides before saving. The party card regression
checks the three portraits and HP bindings after a library update.

- In **Review**, cycle **Sample data** to **Low health**. Nerea becomes
  active with 9 of 88 HP and Echo Listening. Use **Compare**, then cycle the second device's
  **Linked** button to **Peace offer**. Check the empty poise gauge and
  highlighted peace command. These samples stay in the editor. The project
  tests compare their captions, meters and selected states against the combat
  HUD at 960 × 540 and 390 × 844.
- **Bindings** uses the same `tideweave.battle` declaration in
  `battle_model.cr` as the HUD. Filter for `nerea` and press Enter to see
  compatible fields. Misspelled references such as `nerea.hpp` block
  saving and identify the affected card.
- Select a party card and use Component → Edit member to change all three
  cards. Under Inputs, `actor` connects the card to one party member's
  bindings. The `name` input supplies the display and accessibility labels
  and `portrait` selects a texture. Gauges read the current value and maximum
  independently. For example, `koa.hp` and `koa.hp.max` drive one gauge.
- Edit the shared `command` style to restyle the buttons. The active member,
  linked turns and available peace offer use selected paint. Turn slots
  bind to actor IDs and use the authored portrait as a fallback.
- The phone layout wraps the two rows and increases the command hit area.
  Use Review → Compare for a second viewport. Switch to Test to navigate
  the commands with the keyboard or click a button without affecting play.
- In **Bindings**, the four commands use `Battle` → `BattleScreen.issue`.
  **Battle action** selects `Strike`, `Perspective`, `JointLink` or `OfferPeace`.
  Screens authored with those names as actions should move the name into
  `arguments.kind` and use `Battle` as the action. The actor button uses
  `Loadout` → `PerspectiveMenu.open`. **Test → Trace** shows each dispatch.
  The strict model in `HUD::BattleScreen` rejects unknown commands or
  unresolved bindings when mounting. Save and restart the player to see
  game data in place of the preview values.

### Equipping Perspectives

During a party member's turn, press **I** or select their name above the
battle commands. Search by skill name, origin or effect. Select a card
and choose **Equip**, or drag it onto the Equip button. This changes the
active character's Perspective for this encounter without using a turn.
Choose Back, press Escape or use controller B to cancel. The menu captures
combat hotkeys and controller input until it closes. Release held controls
before using them again in battle. The combat command **2** uses
the equipped skill.

Open `perspectives` in UI Builder. Each card uses the same template and
the same records from `data/perspectives.json` as combat. Edit the
`perspective` component to update all cards. Review offers Search,
Large inventory, Loading and Offline scenarios. The 1,000-record preview
uses copies of the three authored skills and never adds them to gameplay.
Select the `loadout` root and open **Motion** to scrub its 220 ms entrance.
The cards use a separate selection animation. Switch to **Test** to
check both effects with the live controls. Rebuild the game and Workshop
after changing the compiled data table.

### Editing Koa's water animations

In Animation, open `koa_swim`, `koa_jump` or `koa_climb`. Their regular
8 × 4 sheets use down, left, right, up in row order. Edit an individual
cell's hold time, pivot or facing in the inspector. Swimming scales the authored cycle duration with movement speed.
Repeated cells and uneven holds are independent of the sheet width. The jump and mantle use normalized gameplay progress so
retiming a pose never changes where Koa lands. While a clip drives Koa the
flipbook's own playback clock stays off. Worlds without the clip library
retain the uniform sheet fallback.

### Editing the sailing crew

Open the Koa clips in Workshop’s Animation mode. The helm, ease and haul
clips cover the three steering directions. Balance, pickup, cross and lean
cover capsize recovery. Gameplay selects the motion and drives crossing
and lean by physical progress. The clips supply timing, pivots and facing.
Drag the green anchors in Sprite sheet to move the rope and tiller. The
orange rings mark attached sockets. The named endpoints are `rope` and
`tiller`. Check Left and Right before saving. Keep both sockets on every
cel. The original sheet coordinates remain a fallback for missing clips or
incomplete sockets. Swim, jump and climb use the same sprite clip format.
