# Tideweave

Start at Baloa Cove on Kora-Tali. The paraw is tied up at the end of the
pier, a few steps west and then south from Koa. Walk down the pier until
**E Board paraw** appears. Press **E**, release the movement keys, then
press **F**. Follow the lights across the sea. At Port Solis, wait for
**G Step onto Port Solis pier**. You can steer by hand at any time.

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

### Controls

| Keys | Action |
| --- | --- |
| W A S D or arrows | Walk, swim, or take the helm. W sails forward, S backs away, A and D steer. |
| Shift | Sprint or use full sail. |
| E | Interact, read a Tali-Cord, talk or board. |
| Space | Jump off a ledge or climb out of the water at a reachable edge. |
| F | Follow the marked passage or cancel the course. Steering or changing speed also cancels it. |
| R | Reverse the destination, including while following the course. |
| G | Step onto a pier within 12 m of its berth. Elsewhere Koa enters the water and the boat drops anchor. |
| M | Toggle the chart. On foot, select a site with A/D and press Enter to pin it or clear the pin. |
| Q | Cycle Low, Medium, High and Ultra. |
| L | Cycle the lighting. |
| Esc | Close the chart, leave an encounter or exit the game. |

The chart keeps time while open. If you stray from the passage, sail
back towards the lights before engaging **F**. The helmsman can join
within 82 m on the seaward side of each harbor.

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
Unknown save versions open read-only. The log stores Koa's mode, position,
boat, heading, mooring, course, destination, tide phase, quality, discoveries
and pin. Short-lived wildlife, waves and local NPC motion restart.

### Sea and graphics

A full tide takes 12 minutes of play and moves the water 32 cm above and
below mean level. Check the chart for the stage. The same datum drives
the surface, shoals, buoyancy, swimming and anchored objects. Coastal
shelter fades smoothly from 22 to 322 m beyond the islands' broad shelves.
A longer swell joins the shorter waves offshore. While making headway,
look alongside the wake for flying fish or a passing shark. They approach,
pace the hull and peel away. They are ambient wildlife.

| Quality | Ground radius in 64 m cells | Fish per school | Local rendering |
| --- | --- | --- | --- |
| Low | 3 | 5 | Analytic swell and buoyancy, short shadows, no planar reflection |
| Medium | 4 | 8 | Local wakes and spray, reduced reflection |
| High | 5 | 12 | Caustics, splash reabsorption, full reflection and ambient occlusion |
| Ultra | 5 | 16 | Finer near terrain, larger water simulation and particle budgets |

## Authoring and verification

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
  vegetation. `sea_life.cr` steers swimmers and `marine_models.cr` builds
  their skinned meshes. Keep the CPU wave trains in `ocean.cr` in sync
  with `shaders/ocean_water.slang`.
* Building sources and cooked packs use Git LFS. The editor can read
  source GLBs and PNGs. The packaged player uses shared geometry and
  content-addressed KTX2 textures. After editing building assets, install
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
revisit cells and restore a save at sea. The content specs exercise the
towns, coast, material packs, wildlife and tidal waterline.
