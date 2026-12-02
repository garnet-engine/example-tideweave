# Tideweave — HD-2D Rendering Techniques & Visual Style Guide

> **Purpose:** This guide documents every rendering technique used in *Tideweave* (`engine/examples/tideweave/`), **where** each technique lives in the codebase, **why** it is used, and **how to author new biomes, materials, shaders, and sprites** so future scenes consistently achieve the same crisp, sunlit HD-2D (*Octopath Traveler* / *Final Fantasy* HD-2D) diorama look.

---

## 1. Visual Style Pillars

Tideweave’s graphical identity rests on five non-negotiable rules. Breaking any one of these immediately causes scenes to look either like muddy low-poly 3D or flat stickers pasted over 3D blocks:

1. **The Hybrid Filter Rule (`Nearest` Albedo + `Linear` Normal/Height):**
   Every world surface, terrain atlas, prop, and character samples its **albedo** with `Filter::Nearest` (`PIXEL_REPEAT` / `PIXEL_CLAMP`) to preserve crisp pixel-art edges, while sampling its **tangent-space normal + height map** with `Filter::Linear` (`NORMAL_REPEAT` / `NORMAL_CLAMP`) in linear color space (`ColorSpace::Linear`). This prevents faceted pixel-staircase lighting artifacts while keeping pixel-art texture clarity intact.
2. **De-Lit Albedo + Hue-Shifted Thermal Split Lighting:**
   Textures never carry heavy baked directional lighting or harsh grey crevices. Instead, `process_assets.cr` flattens luminance contrast into clean color-ramped albedos (`t_soft`), and `lighting_biome.glsl` drives form dynamically with a **warm sunlit key** vs. **cool hue-shifted atmospheric shadows** (coastal teal-indigo in Baloa Cove; Aegean cobalt-periwinkle in Solis-Vela). **Never use neutral grey shadows.**
3. **True 3D Mass + Expressive 2D Life:**
   Terrain, cliffs, buildings, roofs, bamboo posts, tree trunks, boats, barrels, and lanterns are **true 3D meshes** with outward analytical normals and real shadows. **2D pixel-art billboards** are reserved strictly for expressive living elements: characters, NPCs, coastal fauna, lacy tree-canopy leaf clusters, swaying grass/ferns/seaweed, and small floral ground dressing.
4. **Subtle, Tactile Relief — Never Muddy Grooves:**
   Normal maps and Parallax Occlusion Mapping (POM) exist to catch grazing raking sunlight on fine surface grain (straw strands, terracotta ribs, wood grain, bark plates), **not** to carve dark noisy trenches into plaster or stone walls.
5. **Grounded Miniature Diorama Optics:**
   A narrow telephoto-like perspective camera (`28.5°` vertical FOV) paired with a focus-locked two-stage Tilt-Shift Depth of Field, texel-snapped PCSS soft shadows, world-anchored volumetric light shafts, and subtle atmospheric fog gives large open districts (`~340 × 260` units) a cohesive, handcrafted miniature feel without blurring tall hero landmarks.

---

## 2. End-to-End Frame Pipeline

Every rendered frame flows through two coordinated stages: 3D scene rendering in [`WorldRenderer#build_frame`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2185-L2214) (or [`build_battle_frame`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2216-L2290)) and 2D optical post-processing/compositing in [`PrototypeApp#render`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/desktop.cr#L101-L206).

```mermaid
flowchart TD
    A["1. Update World, AI & Particles<br/>(world.cr / world_ai.cr)"] --> B["2. Refresh Live Wind & Mood Uniforms<br/>(time, dusk, biome, golden + Koa pos)"]
    B --> C["3. 3-Cascade Texel-Snapped PSSM Shadow Strip<br/>(Shadow3D.cascaded: 3x 1024px splits 82m/165m/290m)"]
    C --> D["4. Half-Res Mirrored Planar Water Reflection Pass<br/>(Frame3D#reflection + ClipPlane3D.above_y)"]
    D --> E["5. Main 3D World Pass (RGBA16F HDR + GTAO SSAO3D)<br/>Opaque/Cutout -> SSAO3D Bilateral Blur -> Scene Depth Copy -> Planar-Reflected Water + Soft-Depth Particles & 3D Light Shafts"]
    E --> F["6. Opaque Scene Depth Pass<br/>(Frame3D#depth_frame -> 24-bit RGB depth)"]
    F --> G["7. Skybox + HDR World Composite -> Multi-Mip HDR Bloom<br/>(G::Bloom 5-level pyramid on RGBA16F)"]
    G --> H["8. True Depth-Buffer Bokeh Tilt-Shift DoF<br/>(G::DepthOfField locked to Koa's 3D view distance)"]
    H --> I["9. Campfire Heat-Haze (DisplacementOp) + Parallax Motes + Lantern Halation + Vignette + Spine 4.2 Arena"]
    I --> J["10. Unified 3D ColorLUT Grading + Crisp Battle HUD Overlay<br/>(16x16x16 per-biome/mood LUT; zero HUD in exploration)"]
```

### Camera & Projection Setup
- **Where:** [`WorldRenderer#build_frame`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2185-L2192) and [`build_battle_frame`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2216-L2223).
- **Parameters:**
  - Exploration: `FOV = 28.5°`, `near = 1.0`, `far = 460.0`, `focus = (cam_x, cam_y + 7.2, cam_z - 7.5)`, `eye = focus + (0, 13.5, 50.0)` (~15° pitch look-down, telephoto compression).
  - Battle: `FOV = 26.0°`, `near = 0.5`, `far = 220.0`, `focus = (0, 2.5, -3.0)`, `eye = focus + (0, 7.6, 24.5)`.
- **Why:** A narrow telephoto FOV minimizes perspective distortion on upright 2D pixel-art character sprites while letting multi-tiered coastal villages, harbor waters, and towering background landmarks stack dramatically in depth—a hallmark of HD-2D framing.

---

## 3. Rendering Techniques Catalog

### 3.1 Dual-Backend Shader Architecture (OpenGL 3.3 + Metal Parity)

- **Where:**
  - Shared shader libraries: [`lighting_biome.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl), [`terrain_splat.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/terrain_splat.glsl), [`water.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/water.glsl), [`foliage_wind.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/foliage_wind.glsl), [`fire_particle.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/fire_particle.glsl), [`light_shaft.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/light_shaft.glsl).
  - Program wrappers: [`WorldRenderer`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L51-L950).
  - Backend selection: [`desktop.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/desktop.cr#L2-L15).
- **How it works:**
  Every custom shader body is written once in GLSL-compatible math syntax and embedded at compile time via `{{ read_file(...) }}`. The Metal entry points define `#define vec2 float2`, `#define vec3 float3`, `#define vec4 float4`, `#define inversesqrt rsqrt` (and `OUT_V4`/`OUT_V3` macros for `out` parameters in `terrain_splat.glsl`), while thin wrapper `main()` / `mesh3d_fragment(...)` functions bridge texture sampling and Garnet’s lighting macros (`G::LIGHTING_GLSL` / `GARNET_LIGHTING_PARAMETERS`).
- **Why:**
  Interactive desktop play uses OpenGL 3.3 while headless automated screenshot verification (`TIDEWEAVE_CAPTURE`) runs on Metal. Sharing identical shader bodies guarantees pixel-for-pixel visual parity between what the developer sees live and what automated visual QA captures.

---

### 3.2 3-Cascade Texel-Snapped Soft Shadows (PSSM + 16-Tap Vogel-Disk PCSS + Normal-Offset Bias)

- **Where:**
  - Cascaded shadow builder: [`WorldRenderer#build_cascaded_shadow`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4434-L4443) (`Shadow3D.cascaded`) and single-split battle shadow [`build_shadow`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4445-L4463).
  - PCSS + cascade strip implementation (GLSL & Metal): [`PCSS_SHADOW_GLSL`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L130-L246), [`PCSS_SHADOW_METAL`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L249-L364).
  - Helper noise & spiral sampling: [`twInterleavedGradientNoise`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl#L27-L29) and [`twVogelDiskSample`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl#L32-L36).
  - Used by: `BIOME_LIT_PROGRAM`, `TERRAIN_PROGRAM`, `WATER_PROGRAM`, `WIND_CANOPY_PROGRAM`, `WIND_GRASS_PROGRAM`, `WIND_SEAWEED_PROGRAM`, and `SPRITE_LIT_PROGRAM`.
- **How it works:**
  1. **3-Cascade Texel-Snapped PSSM (`Shadow3D.cascaded`):** Exploration renders a 3-cascade horizontal shadow atlas strip (`3 × 1024px`, splits at `82m / 165m / 290m`, `blend: 0.16`, `depth_padding: 65m`) with texel-snapped bounding-sphere orthographic projections so near-camera shadows stay razor-sharp while distant windmills, hills, and the Acropolis Citadel also cast real shadows. Battle mode uses a tight single `46m / 2048×2048` texel-snapped ortho shadow.
  2. **Cascade-Scaled Normal-Offset Bias:** Shadow lookup positions are pushed along the geometric normal (`geomN * (0.055 + 0.095 * (1.0 - ndlGeom)) * cScale`) paired with a small slope-scaled depth bias (`0.00048`)—killing acne cleanly across all 3 splits without Peter-Panning.
  3. **16-Tap IGN-Rotated Vogel-Disk PCSS + Smooth Cascade Border Blending:**
     - **Blocker Search:** 8-tap golden-angle Vogel disk (`searchRadius = 5.5` px) clamped inside the active cascade tile and rotated per-pixel via Jimenez Interleaved Gradient Noise.
     - **Variable Penumbra + 16-Tap PCF:** Tight crisp contact umbra near roots/feet expanding smoothly for tall roofs and palms, blending across the outer `16%` of each cascade into the next split.
- **Why:**
  - Single shadow frustums clip distant hills or lose foreground texel sharpness. 3-cascade PSSM + PCSS preserves crisp character/building shadows near Koa while casting real shadows across sprawling coastal vistas with zero swimming or visible cascade seams.

---

### 3.3 3/4 Raking Sun & Thermal Split Biome Lighting

- **Where:**
  - Sun & lantern setup: [`WorldRenderer#build_environment`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4006-L4047).
  - Core shading model: [`tideweaveReliefLighting`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl#L38-L222).
- **How it works:**
  1. **3/4 Side-Front-Left Raking Sun:**
     - Morning: `(-0.84, 0.46, 0.28)` in Baloa, `(-0.86, 0.44, 0.26)` in Solis.
     - Golden Hour: low grazing `(-0.88, 0.34, 0.32)` with warm orange key `(1.0, 0.58, 0.22)` at intensity `2.35`.
     - Lantern Dusk: cool moonlight `(-0.68, 0.56, 0.46)` at `0.58` while the nearest flickering warm point lights (`G::Environment3D::MAX_LIGHTS - 1`) take over at `3.2`.
  2. **Multi-Scale Anti-Repetition & Painterly Hue Variation (`lighting_biome.glsl:54-78`):**
     Three world-space noise octaves (`14m`, `4.5m`, `1.6m`) plus quantized cell variation (`worldPos * 0.38`) softly tint large roofs, boardwalks, and walls between warm sun-aged honey and cool weathered olive/travertine, plus gentle low-wall mossy grounding and upward crest sun-kissing.
  3. **Thermal Split & Chromatic Shadow Shift (`lighting_biome.glsl:83-163`):**
     - Slightly wrapped diffuse: `ndl = clamp((dot(n, sunDir) + 0.10) / 1.10, 0.0, 1.0)`.
     - Full PCSS visibility is honored (no artificial sunlight leak through solid roofs).
     - Hemisphere shade interpolates between warm ground bounce and hue-shifted sky shadow (`shBaloa` coastal teal / `shSolis` Aegean indigo / golden plum / dusk midnight).
     - Shaded albedo itself is hue-shifted cooler (`shadowChroma`) inside cast shadows so shadowed plazas and walls read as rich atmospheric blue-teal rather than desaturated mud.
  4. **Signature Biome Secondary Lighting (`lighting_biome.glsl:128-152`):**
     - **Baloa Cove:** Swaying palm-frond dappled ground shadow patterns, animated turquoise water-caustic bounce on nearby walls/stilts, and pulsing cyan shoreline bioluminescence at dusk.
     - **Solis-Vela:** Warm sunlit terracotta/limestone radiosity bounce on shaded walls + iridescent rainbow sun-prism glints across Echo Plaza.
  5. **Luminance-Preserving Filmic Curve + Restrained Vibrance (`lighting_biome.glsl:209-221`):**
     Applies a rational filmic curve to luminance only (`color * (mappedLum / lum)`) followed by saturation-aware vibrance (`vibAmount * (1.0 - sat * 0.85)`).
- **Why:**
  - The 3/4 raking sun ensures front facades are illuminated enough for eaves, balconies, awnings, and windmill sails to cast readable **self-shadows** while throwing right-facing flanks and tree crowns into rich dark-side shade—maximizing 3D volume.
  - Luminance-preserving tonemapping prevents bright warm yellows/oranges from clipping to bleached white or shifting hue, while saturation-aware vibrance enriches stone and timber without pushing greens neon.

---

### 3.4 Cotangent-Frame Normal Mapping, Subtle 6-Layer POM & Micro-Shadowing

- **Where:**
  - Shader program: [`BIOME_LIT_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L498-L705).
  - Material setup & relief table: [`@relief_specs`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L1324-L1355) and [`lit_mat`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2103-L2123).
- **How it works:**
  1. **Scale-Invariant Cotangent Frame (Christian Schüler):** Computes tangent-space `T, B` directly in the fragment shader from screen-space derivatives `dFdx`/`dFdy` of `worldPosition` and `texcoord` **before any conditional branch or discard** (avoiding quad-helper derivative artifacts). No per-vertex tangents need to be stored or maintained on procedural meshes.
  2. **6-Layer Parallax Occlusion Mapping (POM):** When `pomScale > 0.001` (packed in `emission.w` via `occlusion_strength`), marches 6 steps along tangent-space view ray `vTS` (`pomDepth = pomScale * 0.014`, clamped `abs(vTS.z) >= 0.45`) using **explicit `textureGrad` / `gradient2d`** against the linear normal map’s alpha channel (`Height`), linearly interpolating the crossing point (`wPom`).
  3. **Normal Perturbation & Subtle Height AO:** Decodes `nh = textureGrad(normalMap, uv, duv1, duv2)` with `normal_scale` modulating `xy` (`z` floored at `0.25`) and gentle cavity AO `heightAO = mix(0.95, 1.02, curH)`.
  4. **Micro-Horizon Self-Shadowing (`world.cr:590-595`):** Takes one height sample toward the tangent-space sun direction (`uv + sunTS * (0.008 + pomScale * 0.008)`) and applies subtle crevice shadowing clamped to `[0.90, 1.0]`.
  5. **Blinn-Phong Micro-Specular (`lighting_biome.glsl:119-125`):** Catches subtle grazing highlights on glazed bamboo culms (`roughness = 0.56`), wrought iron (`0.54`), and terracotta (`0.72`) while staying matte on plaster (`0.90`) and sand (`0.88`).
- **Why:**
  Standard meshes like walls, roofs, planks, and bark gain tactile depth under raking light and lanterns without adding geometry. Keeping `heightAO` (`0.95..1.02`) and `microShadow` (`0.90..1.0`) intentionally restrained preserves crisp texture detail without turning limestone or plaster dark and grungy.

---

### 3.5 Continuous Organic 3D Terrain, 4-Layer Splatting & Stochastic Anti-Tiling

- **Where:**
  - Heightfield mesh generator: [`build_heightfield`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4127-L4167) (`128 × 96` continuous mesh per biome).
  - Splat weights & atlas UV math: [`terrain_splat.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/terrain_splat.glsl).
  - Terrain shader program: [`TERRAIN_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L708-L949).
  - Atlas builder: [`generate_terrain_atlases`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/art/process_assets.cr#L1076-L1198).
- **How it works:**
  1. **Continuous Heightfield:** Each biome renders one seamless `128 × 96` heightfield mesh driven by analytical height functions (`baloa_height` / `solis_height`)—eliminating hard boxy terrain steps and seams.
  2. **2×2 Packed Terrain Atlases (`480 × 480` = four `240 × 240` tiles):**
     - **Baloa Cove (`atlas_baloa.png`):** `(0,0)` Coral Sand, `(1,0)` Tropical Grass, `(0,1)` Packed Shell Earth, `(1,1)` Stratified Coral Cliff.
     - **Solis-Vela (`atlas_solis.png`):** `(0,0)` Aegean Cobblestone, `(1,0)` Mediterranean Grass, `(0,1)` Dusty Ochre Footpath, `(1,1)` Stratified Limestone Cliff.
     - Paired 1:1 with `atlas_*_normal.png` (linear RGBA normal+height).
     - `twAtlasUV` insets UVs to `[0.005, 0.995]` per quadrant so nearest/linear sampling never bleeds across quadrant borders.
  3. **Analytical Splat Weights (`twTerrainWeights`):** Blends the 4 materials via elevation, surface slope (`wRock = smoothstep(0.14, 0.42, slope + ...)`), winding road/trail segment SDFs (`twSegDist`), Echo Plaza mosaic rings, and 3-octave FBM + pixel-quantized edge dither (`floor(p * 3.5) / 3.5`).
  4. **Dual-Orientation Stochastic Anti-Tiling (`twAtlasUVAlt` + `twUnrotateAltNormal`):** Blends every terrain quadrant with a second tap rotated ~37° (`cos = 0.80, sin = 0.60`), scaled `1.28×`, and offset by `(3.7, 5.3)` using a slow FBM mask (`sMix`). Tangent-space normals from the alternate tap are cleanly **un-rotated** (`twUnrotateAltNormal`) before blending so specular and diffuse lighting stay directionally accurate. On Solis cobblestones, rotation mix is reduced to `0.22×` (`c0Mix`) so street courses stay architecturally aligned while still breaking up tiling.
- **Why:**
  Single-tile terrain grids look repetitive across wide vistas, and multi-mesh ground slabs produce artificial straight borders. Combining analytical slope/path splatting with stochastic dual-orientation sampling and un-rotated normals makes beaches, switchbacks, meadows, plazas, and cliff faces flow organically.

---

### 3.6 Physically-Inspired Volumetric Water & Underwater Optics

- **Where:**
  - Water surface shader: [`water.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/water.glsl) + [`WATER_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L218-L257).
  - Submerged seabed/piling/seaweed optics: [`lighting_biome.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl#L165-L205).
- **How it works:**
  1. **Analytical Bathymetry (`twWaterDepth`):** Computes exact vertical water column depth below the water plane (`-0.32` Baloa, `-0.40` Solis, `-0.34` Battle) matching the terrain height functions and emergent sea-stack islets—no extra depth-prepass readback needed!
  2. **Beer-Lambert Wavelength Absorption:** Computes slant optical path length (`depth * 1.85` for the oblique camera) and attenuates RGB exponentially (`exp(-opticalPath * absorb)` where Red absorbs fastest `~0.86–1.15`, Green mid `~0.34–0.50`, Blue deepest `~0.20–0.26`). Shallow water reads crystal-clear turquoise/mint over visible sand, transitioning into emerald-teal and deep abyssal navy offshore.
  3. **Cohesive Underwater Fog & Caustics on Submerged Geometry:** In `lighting_biome.glsl`, every surface below `waterY` (seabed sand, stilt pilings, rocks, underwater kelp) receives matching Beer-Lambert transmittance, depth-fading animated refracted caustics, volumetric abyssal in-scattering fog, and **capillary wet-line darkening** (`0..0.65m` above `waterY`) on vertical pilings and quays.
  4. **Mirrored Planar Water Reflections (`ClipPlane3D.above_y` + `Frame3D#reflection`):**
     - Before the main pass, [`FrameInfo#reflection_frame`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L1391-L1398) renders all opaque/cutout geometry clipped to `y >= water_y - 0.06` (`garnetClip` / `garnetClipped` in every custom shader) into a half-resolution `RGBA16F` texture with flipped front-face culling.
     - `WATER_PROGRAM` samples the mirrored reflection at screen-space UV distorted by animated wave ripples, blends it smoothly over Fresnel sky reflectance (`R0 = 0.02`), and fades cleanly in ultra-shallow shoreline swash—giving crisp reflections of stilt houses, striped awnings, bamboo pilings, boats, palms, and dusk lanterns with zero SSR edge artifacts.
  5. **Real Scene-Depth Contact Foam, Wave-Crest SSS & Shadowed Water (`reads_scene_depth: true`):**
     - `WATER_PROGRAM` queries `garnetSceneDepthDistance` against the opaque depth snapshot so water organically forms gentle contact foam and soft alpha feathering wherever it touches solid pilings, crag rocks, and boat hulls, alongside bathymetry surf foam and cascaded PCSS cast shadows.
- **Why:**
  Matching Beer-Lambert optics on both the translucent water plane and the submerged geometry underneath eliminates the "plastic blue sheet" look and lets players see coral shoals, stilt bases, and swaying kelp through the lagoon.

---

### 3.7 Foliage Normal Transfer, Padded-UV GPU Wind Shaders & Single-Draw-Call Grass Fields

- **Where:**
  - Wind & foliage shading functions: [`foliage_wind.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/foliage_wind.glsl).
  - Shader programs: [`WIND_CANOPY_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L261-L339), [`WIND_GRASS_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L343-L417), [`WIND_SEAWEED_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L421-L495).
  - Canopy normal transfer: [`build_tree_canopy_mesh`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4514-L4544) (`build_banyan_canopy_mesh`, `build_olive_canopy_mesh`, `build_cypress_canopy_mesh`, `build_lemon_canopy_mesh`).
  - Merged grass fields: [`build_baloa_grass_field`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2612-L2666), [`build_solis_grass_field`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2669-L2723), [`build_battle_grass_field`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2725-L2750).
  - Padded billboard quads: [`build_wind_upright_quad`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4823-L4830) and [`build_wind_centered_quad`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4833-L4840).
- **How it works:**
  1. **Foliage Normal Transfer (GDC / *Breath of the Wild* technique):** Each tree canopy merges 12–32 lacy pixel-art leaf-cluster cards into **one cached `Mesh3D`** per species. Instead of flat card normals, every vertex stores its outward 3D ellipsoidal dome normal `(v - crown_center) / crown_radii + (0, 0.12, 0)`. This produces unified bright sunlit tops, deep cool dark-side shading, and real PCSS self-shadowing across the entire crown!
  2. **Padded-UV Non-Rigid Wind Warping & Interactive Grass Parting:** Wind quads are expanded by `18%` horizontally and `14%` vertically (`uv` spanning `-0.18..1.18` and `-0.14..1.14`), discarding out-of-bounds warped UVs (`< 0` or `> 1`).
     - `twWindWarpGrass`: Roots stay locked at `v = 1.0`; tips bend quadratically (`h * h`) with rolling world-space gust waves, arc-shortening vertical droop, and high-frequency blade-tip flutter. Koa’s live world position `(player_x, player_y, player_z)` is passed via `PhysicalMaterial3D#emission` (`+500` offset) so grass blades, ferns, sea-oats, and wildflowers within `1.75m` physically part outward and bend downward underfoot as Koa walks through them.
     - `twWindWarpCanopy`: Anchors inner branch cores while outer leaf tips billow and shiver in traveling trade-wind gusts.
     - `twWindWarpSeaweed`: Slow fluid tidal surge + upward-traveling sinusoidal S-wave + underwater caustic shimmer (`twSeaweedCaustics`).
  3. **Single-Draw-Call Merged Grass Fields (~18,000–20,000 strips in 1 `Draw3D`):**
     - Generates a jittered `0.76m` grid of overlapping wide blade strips (`160×64` `grass_strip_*.png`) plus interleaved cross-strips on alternating cells.
     - Evaluates the exact same analytical grass-weight mask as `terrain_splat.glsl` (feathered softly at `0.28..0.52`), clears building footprints/paths/altars, and transfers smoothed terrain normals into every strip.
     - In `twGrassFieldColor`, blades sample the **exact same macro/medium noise tint** as the terrain beneath them plus soft root AO (`0.84` at soil -> `1.06` at tips) and shadow-gated backlit translucency—eliminating "polka-dot tuft" contrast so grass melts seamlessly into the hillside.
- **Why:**
  Merging canopies and grass fields into static cached `Mesh3D` buffers yields plush botanical density at minimal draw-call overhead, while normal transfer + terrain-matched shading eliminates the flat, pasted-cardboard look of naïve billboards.

---

### 3.8 Outward-Wound 3D Architectural & Botanical Geometry

- **Where:**
  - Revolved & extruded 3D geometry builders in [`world.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4169-L4767): `build_crag_rock`, `build_tiled_revolve`, `build_canopy_lobe`, `build_palm_trunk`, `build_olive_trunk`, `build_tapered_limb`, `build_banyan_trunk`, `build_bamboo_post_mesh`, `build_palm_frond`, `build_wheel_rim`, `build_stone_slab`, `build_driftwood_log`, `build_shadow_disc`.
  - Architectural assembly: [`add_kora_cottage`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L3074-L3140), `add_kora_longhouse`, `add_solis_villa`, `add_cycladic_windmill`, `add_acropolis_citadel`.
- **Key Techniques & Rules:**
  - **Strict Outward CCW Winding:** All revolved/extruded cylinder rings follow `(a, c, b), (b, c, d)` where `a = (r, s), b = (r, s+1), c = (r+1, s), d = (r+1, s+1)` (and `build_shadow_disc` winds `(0, next, cur)` for `+Y`). Reversed winding breaks back-face culling and flips shadow/diffuse shading inside out.
  - **Segmented 3D Bamboo Culm Posts (`build_bamboo_post_mesh`):** 12-sided cylindrical mesh with 13 profile rings forming authentic slightly bulged bamboo node knuckles (`r = 0.49 -> 0.55 -> 0.49`) every quarter-segment, paired with a dedicated `128 × 256` golden-olive vertical-fiber & node-ring texture (`bamboo_post.png`). Used for all stilt pilings, veranda pillars, rails, corner beams, and roof ridge poles.
  - **High-Density Fluted Hero Trunks (`build_banyan_trunk`):** `18 × 36` twisted 6-flute braided buttress trunk with analytical flute-derivative normals and `4.5 × 3.0` UV tiling mapped to a `512 × 512` painted seamless bark texture (`bark_banyan.png`).
  - **Slope-Aligned Roof UVs (`add_kora_cottage:3115-3119`):** Sloped roof slabs are rotated `±π/2` around Y before pitching by `rx: pitch` so vertical bamboo-strand thatch tiers (`nipa_thatch.png`) flow strictly **down** both roof slopes rather than sideways across the ridge.
  - **Grounded Contact & Airborne Shadow Discs (`build_shadow_disc`):** Soft alpha-blended elliptical shadow discs (`@shadow_mat`) sit directly beneath Koa, NPCs, cats, and goats, and dynamically shrink/fade on the ground beneath soaring seagulls (`world_ai.cr`).

---

### 3.9 Procedural Multi-Layer 3D Campfire Particle Emitter

- **Where:**
  - Procedural shader: [`fire_particle.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/fire_particle.glsl) + [`FIRE_PARTICLE_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L90-L115).
  - Emitter simulation & sorting: [`render_campfire_particles`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L1678-L1698) and [`add_campfire`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L3254).
- **How it works:**
  A single procedural premultiplied-alpha fragment shader renders four cohesive campfire layers controlled by `userParameters = [time, life, kind, seed]`:
  - `kind = 3` (**Glowing Coal Bed**): Flat pulsing charred ember bed with noise cracks glowing crimson-to-gold nestled inside the stone ring and crossed driftwood logs.
  - `kind = 0` (**Flame Tongues**): Sinuous upward-curling teardrop billboards with turbulent noise edges and physical blackbody color ramp (blazing white-yellow core → vivid amber → crimson-orange tip) + core emissive boost.
  - `kind = 1` (**Rising Ember Sparks**): Twinkling radial core+halo particles following helical updraft curls.
  - `kind = 2` (**Drifting Smoke Wisps**): Soft billowing clouds warmly under-lit orange near the base and cooling to twilight grey-blue as they rise and expand.
  - All particles are sorted back-to-front by world Z each frame, paired with a flickering warm dynamic point light (`Lantern`).
- **Why:**
  Solid glowing ember blocks look rigid and out-of-place in a natural beach scene. Procedural multi-layer particles have zero quad-border artifacts, animate smoothly at any frame rate, and harmonize with the HD-2D color ramp across Morning, Golden Hour, and Lantern Dusk.

---

### 3.10 World-Anchored 3D Depth-Tested Volumetric Light Shafts

- **Where:**
  - Shader: [`light_shaft.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/light_shaft.glsl) + [`LIGHT_SHAFT_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L60-L87).
  - Placement & rendering: [`render_world_light_shafts`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L1702-L1769).
- **How it works:**
  - Instead of static screen-space streaks, 12 curated sunbeam anchors per biome are placed in **real 3D world space** at canopy gaps, cove clearings, stepped alleyways, Echo Plaza, and windmill ridges (auto-disabled at `LanternDusk`, distance-culled beyond `125m`).
  - Each shaft consists of a **crossed pair of gently angled ribbons** (`ry = +0.18` and `-0.26`) tilted by positive `rotate_z(slant_z)` (`0.42` Morning, `0.54` Golden Hour) so shafts slant down from upper-left to lower-right—matching the exact 3/4 sun direction!
  - The fragment shader applies:
    - Gaussian lateral bell (`pow(sin(u * π), 2.2)`) and vertical sky/ground feathering (zero quad borders),
    - Drifting dappled-canopy sub-rays + floating dust noise + slow breathing modulation,
    - **View-angle (`facing`) and camera-distance (`nearFade` `14..30m`, `farFade` `78..138m`) attenuation** so shafts naturally brighten, soften, and parallax as you walk past them,
    - **Near-additive premultiplied output** `vec4(col * alpha * 1.35, alpha * 0.14)` with `alpha <= 0.18` so beams add warm atmospheric haze over dark foliage without ever looking milky or opaque.
- **Why:**
  Screen-space god-rays feel like a glued-on overlay that follows the camera. World-anchored depth-tested ribbons naturally occlude behind roofs, arches, and hills and change organically as Koa explores.

---

### 3.11 Optical Post-Processing & Grounding: GTAO SSAO, Multi-Mip HDR Bloom, Depth-Buffer Bokeh DoF, Soft Scene-Depth Blending, Heat-Haze & 3D Color LUT

- **Where:** [`PrototypeApp#render`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/desktop.cr#L140-L246), [`build_biome_luts!`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/desktop.cr#L62-L98), and [`WorldRenderer#build_frame`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L2540-L2595).
- **How it works:**
  1. **Screen-Space Ambient Occlusion (`SSAO3D` GTAO):** Enabled directly on exploration (`radius: 1.45, intensity: 0.44, bias: 0.05, distance: 120, samples: 12`) and battle (`radius: 1.05, intensity: 0.38`) `Frame3D`s. Garnet runs depth-driven GTAO + 5×5 bilateral blur over opaque geometry before blended draws, grounding every wall corner, porch eave, stair riser, rock base, and barrel seam.
  2. **Soft Scene-Depth Blending (`reads_scene_depth: true` + `garnetSoftFade`):** Enabled on campfire flames/smoke (`FIRE_PARTICLE_PROGRAM`, `fadeDist: 0.36 / 0.95`), volumetric light shafts (`LIGHT_SHAFT_PROGRAM`, `fadeDist: 3.2`), and water (`WATER_PROGRAM`) so transparent geometry never slices harshly through driftwood logs, roofs, cliffs, or pilings.
  3. **True 16-Bit HDR (`ColorFormat::RGBA16F`) & Native Multi-Mip `Bloom`:**
     - Both the 3D scene and `sky + world` composite render into floating-point `RGBA16F` targets so campfire cores (`~2.0`), ember sparks (`~1.85`), sunlit ocean sparkles (`~1.75`), dusk lantern reflections, lit windows, and lantern bulbs punch past `1.0`.
     - Garnet’s native `G::Bloom.new(threshold: 0.96, knee: 0.35, intensity: 0.34..0.56, levels: 5, radius: 1.8)` extracts HDR highlights into a 5-level half-res Gaussian mip pyramid and recombines smoothly onto `bloomed_tex`, complemented by subtle projected lantern halation.
  4. **True Depth-Buffer Bokeh Tilt-Shift Depth of Field (`Frame3D#depth_frame` + `G::DepthOfField`):**
     - Renders an opaque 24-bit RGB depth pass (`world_frame.depth_frame`) and passes Koa’s exact 3D camera distance (`focus_distance`, `focus_range: 28.0`, `near_radius: 6.5`, `far_radius: 4.6`) into Garnet’s 32-tap Vogel bokeh gather with foreground-bleed prevention.
     - Tall in-focus hero landmarks (Sacred Banyan crown, Weaving Longhouse ridge, overpass arch) stay **100% razor sharp**, while close foreground eaves/palms and distant hills/sky melt into authentic circular bokeh!
  5. **Ground-Hugging Coastal Mist (`Environment3D#ground_fog`), Campfire Heat-Haze (`canvas.displace`) & Parallax Motes:**
     - Subtle low-lying sea-mist clings along shorelines without clouding the lagoon seabed; animated sinusoidal RG displacement ovals (`4.2 × 2.8px`) shimmer above Baloa’s beach fire; camera-parallaxed fireflies/pollen motes drift across depth planes.
  6. **Unified 3D Color LUT Grading (`G::ColorLUT`):**
     - Six pre-built `16×16×16` (`256×16`) per-`(biome, mood)` LUTs apply subtle split-tone filmic contrast (`intensity: 0.34`) across the entire composited frame (skybox + 3D world + water reflections + particles + Spine 4.2 battle rigs), keeping the Battle HUD overlay crisp and ungraded on top.

---

### 3.12 HD-2D Character, NPC & Fauna Sprite Lighting (`SPRITE_LIT_PROGRAM`)

- **Where:** [`SPRITE_LIT_PROGRAM`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L430-L517), [`tideweaveSpriteLighting`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl#L232-L290), [`add_character`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L4119-L4125), and [`render_world_actors`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world_ai.cr#L815-L894).
- **How it works:**
  - Every 2D hero, NPC, cat, goat, and seagull billboard renders through `SPRITE_LIT_PROGRAM`:
    1. **Flip-Aware Soft Cylindrical Normal Wrap:** Uses `dFdx(texcoord.x)` sign (computed before `discard`) to curve the analytical normal softly left/right even on horizontally flipped sprites, letting side sunlight and nearby campfires/lanterns wrap organically across clothing without losing pixel-art clarity.
    2. **Real 16-Tap PCSS Cast Shadows (`mix(0.42, 1.0, shadowVis)`):** Characters genuinely step into cool shaded cover beneath cottage eaves, banyan canopies, and windmills without ever turning pitch black.
    3. **Strictly Multiplicative Pixel-Art Lighting (Zero Rim Halo):** Shading multiplies the sprite albedo (`color *= light`) with warm lantern/campfire wrap rather than adding an additive 1-texel silhouette rim glow, keeping thin dark pixel outlines crisp with zero white fringing.
    4. **Coastal Fog Integration (`garnetFog`):** Distant NPCs and soaring gulls naturally pick up atmospheric and ground mist.

---

### 3.13 Spine 4.2 Encounter Arena & Hybrid Pixel-Art Combat VFX

- **Where:** [`arena.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/arena.cr), [`hud.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/hud.cr), and [`write_painted_spine_rig`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/art/process_assets.cr#L1305-L1341).
- **How it works:**
  - Battle mode renders a dedicated 3D coastal tidepool diorama (`build_battle_frame`) behind four live Spine 4.2 skeletal rigs (`nerea`, `koa`, `bram`, `reef_snapper`).
  - Rigs use Nearest-filtered crisp pixel-art atlas textures driven by bone transforms, timeline `AnimationEvent`s (`hit`, `impact`, `link`, `prism`, `ember`, `chime`), and **bone sockets** (`weapon_tip`, `prism_socket`, `censer_socket`, `peace_socket`).
  - Combat VFX layer soft blurred additive glows (`GaussianBlur(12)`) underneath razor-crisp unblurred braided light ribbons, starbursts, and floating combat numbers (`Typeface` shaped via HarfBuzz).
  - **Zero HUD during exploration**; minimal floating *Final Fantasy Resonance*-style battle HUD only in Battle mode.

---

## 4. Art, Texture & Sprite Production Guide

All production assets are processed deterministically by [`art/process_assets.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/art/process_assets.cr) into `engine/examples/tideweave/assets/`. Follow these exact specifications when adding new biomes, buildings, props, or characters.

### 4.1 Texture Resolution & Texel-Density Tiers

| Asset Category | Output Size | Sampler (Albedo / Normal) | Examples | Notes |
|---|---|---|---|---|
| **Seamless Material Tiles** | `240 × 240` | `Nearest` / `Linear` (Repeat) | `coral_sand`, `tropical_grass`, `nipa_thatch`, `bamboo_plank`, `woven_bamboo`, `limestone_plaza`, `whitewash_plaster`, `terracotta_tiles`, `coral_cliff` | High enough for crisp grain on large facades without looking chunky |
| **Terrain Splat Atlases** | `480 × 480` (2×2 of `240px`) | `Nearest` / `Linear` (Clamp) | `atlas_baloa`, `atlas_solis` | UV inset `0.005..0.995` per quadrant prevents border bleed |
| **Hero Landmark Bark** | `512 × 512` | `Nearest` / `Linear` (Repeat) | `bark_banyan` | Painted seamless texture for colossal hero trees (never procedural sine waves!) |
| **Architectural Trims & Posts** | `128 × 128` or `128 × 256` | `Nearest` / `Linear` (Repeat) | `timber_dark`, `bamboo_post` (`128×256`), `awning_*`, `cobalt_shutter`, `barrel_staves`, `iron_dark`, `bark_tropical`, `bark_olive` | `bamboo_post` encodes 4 vertical internodes (`64px` period) |
| **Continuous Grass Strips** | `160 × 64` | `Nearest` (Clamp) | `grass_strip_baloa`, `grass_strip_solis` | Wide overlapping 24-blade clusters for single-draw-call merged fields |
| **Tree Canopy Leaf Clusters** | `176px – 224px` | `Nearest` (Clamp) | `leaf_banyan` (`224`), `leaf_olive` (`192`), `leaf_cypress` (`192`), `leaf_lemon` (`176`) | Cut with `lacy: true` to punch out interior sky holes |
| **Botanical & Seaweed Cutouts** | `76px – 96px` | `Nearest` (Clamp) | `prop_hibiscus`, `prop_ferns`, `prop_bougainvillea`, `tuft_*`, `seaweed_*` | Rendered on padded wind quads (`WIND_QUAD`) |
| **Playable Heroes & NPCs** | `72 × 72` (`target_h = 66px`) | `Nearest` (Clamp) | `char_koa_*` (28 frames), `char_maren_*`, `char_nerea_*`, `char_bram_*` | Unlit/clean pixel cutout, shared foot baseline (`pad = 2`) |
| **Animated Coastal Fauna** | `64 × 64` or `76 × 76` | `Nearest` (Clamp) | `anim_gull_*` (`64`, `target_h: 48`), `anim_cat_*` (`64`, `target_h: 46`), `anim_goat_*` (`76`, `target_h: 58`) | 2×4 (8-frame) behavior sheets (idle, walk, action, flight/hop) |
| **Battle Bosses** | `144 × 144` | `Nearest` (Clamp) | `char_reef_snapper` | 2× hero pixel canvas for imposing JRPG boss detail |
| **Skybox Backdrops** | `1280 × 720` | `Linear` (Clamp) | `sky_baloa`, `sky_solis` | Soft painterly horizons behind the Tilt-Shift DoF |

---

### 4.2 De-Lighting, Color-Ramp Harmonization & Height Smoothing

When converting painted/generated material artwork into Tideweave surface tiles ([`pixelize_surface`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/art/process_assets.cr#L94-L195)):

1. **Percentile Normalization + De-Lighting:** Measure the 4th–96th luminance percentiles (`p_lo..p_hi`), apply a gentle S-bend, and **compress luminance contrast by 54%** (`t_soft = 0.5 + (t_raw - 0.5) * 0.46`). This removes conflicting baked sunlight/shadows from the albedo while preserving micro-texture structure.
2. **3-Point Hue-Shifted Color Ramp:** Remap shadows, midtones, and highlights toward biome-harmonized `(sh_rgb, mid_rgb, hi_rgb)` ramps (`ramp_mix: 0.34..0.72`) while boosting original chroma (`sat_boost: 1.04..1.14`) so textures never wash out grey.
3. **Seamless Wrapping (`make_seamless`):** Cross-blend edge margins (`10%–12%`) before height extraction.
4. **Height Packing & Extra Smoothing (`smooth_heights`):** Extract packed heights from the seamless tile. Always apply a second `smooth_heights` pass on **stone, limestone, plaster, sand, and hero bark** (`whitewash_plaster`, `coral_sand`, `coral_cliff`, `limestone_plaza`, `bark_banyan`) before generating the Sobel normal+height map (`generate_normal_height_map`). This eliminates harsh, crunchy high-frequency normal noise.

---

### 4.3 Material Relief Budget (`@relief_specs`)

Use these exact ranges from [`world.cr:1327-1355`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr#L1327-L1355) when registering new materials:

| Material Class | `normal_scale` | `roughness` | `pom_depth` | Visual Guidance |
|---|---|---|---|---|
| **Whitewash / Smooth Plaster** | `0.14` | `0.90` | `0.00` | Soft Mediterranean lime plaster; zero POM prevents dark blotches |
| **Limestone / Cliff Stone / Cobble** | `0.20 – 0.22` | `0.84 – 0.88` | `0.04 – 0.05` | Subtle stone grain without aggressive pitted cracks |
| **Terrain Atlases & Natural Ground** | `0.26 – 0.38` | `0.84 – 0.88` | `0.05 – 0.08` | Balanced relief across blended sand/grass/dirt/rock |
| **Timber, Planks, Sawali, Cloth** | `0.28 – 0.38` | `0.80 – 0.90` | `0.06 – 0.12` | Clean wood/weave grain catching side light |
| **Barrels, Crates, Baskets, Iron** | `0.42 – 0.46` | `0.54 – 0.84` | `0.12 – 0.18` | Tactile stave ribs & metallic glint (`iron` roughness `0.54`) |
| **Tree Bark (Palm, Olive, Banyan)** | `0.44 – 0.46` | `0.82 – 0.86` | `0.12 – 0.18` | Crisp fissures and braided roots without dark muddy noise |
| **Hero Structural Relief (Thatch, Terracotta, Bamboo Posts, Shutters)** | `0.52 – 0.56` | `0.56 – 0.86` | `0.14 – 0.22` | Strongest tactile relief: bamboo culms (`roughness 0.56` waxy sheen), layered reed strands, barrel roof tiles, slatted shutters |

---

### 4.4 Directional Character & Animated Fauna Sprite Pipeline

To guarantee smooth, jitter-free 2D pixel-art animations with **consistent proportions and weapon handedness** across all directions (proven through Koa’s 28-frame 4-directional set and 40 animated NPC/fauna frames):

1. **Step 1 — Author a Master `1 × 4` Standing Turnaround First:**
   Establish the character’s canonical silhouette, height, palette, scarf/sash side, and weapon hand across Down, Up, Right, and Left in one single image.
2. **Step 2 — Generate Dedicated Single-Direction Walk Sheets (Never Mixed 4×N Grids):**
   Crop each standing direction from the turnaround as a reference image and generate **one dedicated 6-frame walk sheet per direction** (e.g., `2×3` or `2×4` for Down, Up, Right, Left separately).
   *Why:* Multi-direction grids cause generative models and artists alike to drift proportions between rows or accidentally swap weapon hands between left/right/down poses. For asymmetrical heroes (like Koa holding his drift-hook staff strictly in his **right hand**), native non-flipped left and right walk cycles prevent mirrored hand-swapping!
3. **Step 3 — Clean Cutout (`cutout_pixel_sprite`):**
   Flood-fill the background from image edges (`white_thresh: 226–228`, `sat_thresh: 34–36`), optionally punch out bright interior pockets for lacy foliage (`lacy: true`), and trim 1px bright anti-aliased fringes.
4. **Step 4 — Group-Normalized Snapping (`snap_sheet_group`):**
   Always snap all frames of a character or animation sheet **together as a group** ([`process_assets.cr:559-647`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/art/process_assets.cr#L559-L647)):
   - **Connected-Component Dust Filter (`< 40px`):** Strips stray JPEG speckles so a single floating dot never shrinks a frame’s bounding box.
   - **Shared Sheet Scale (`target_h`):** Computes one uniform scale from the **median sprite height** across the sheet (`target_h = 66.0` inside `72 × 72` for heroes/NPCs) so every direction and stride frame has pixel-identical head size, weapon length, and body proportions—preserving natural 1px stride bobbing without per-frame scale popping!
   - **Horizontal Center-of-Mass Alignment & Shared Foot Baseline:** Centers each sprite horizontally on its opaque pixel center-of-mass (`cx`) and pins feet to `grid_size - pad`.
5. **Step 5 — Mandatory Contact-Sheet QA (`write_contact_sheet`):**
   Export zoomed (`3×`) contact sheets (`/tmp/koa_walk_contact_sheet.png`, `/tmp/npcs_fauna_contact_sheet.png`) and visually inspect every row left-to-right for:
   - Consistent weapon/prop handedness in every single frame,
   - Identical head height and foot baseline across all directions,
   - Smooth alternating leg/wing stride progression with no frozen or reversed frames.

---

### 4.5 Checklist for Building a New Biome (e.g. Vinterholm, Kiri-Nara, Vaelor)

1. **Define Biome Palette & Mood Script:** Choose warm key tint, cool hue-shifted shadow color (`shadowColor`), `shadowChroma`, ground bounce, fog tint, and one signature dynamic lighting effect in [`lighting_biome.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/lighting_biome.glsl) (e.g., aurora/geothermal steam reflections for Vinterholm, gold-lacquer rain shimmer for Kiri-Nara, warm forge-glow cutting sea-fog for Vaelor).
2. **Build 4-Layer `480 × 480` Terrain Atlas + Normal Atlas:** Process 4 de-lit `240 × 240` ground tiles (plaza/shore, grass/snow/moss, path, stratified cliff) through `pixelize_surface` + `make_seamless` + `smooth_heights`, pack into `atlas_<biome>.png` + `atlas_<biome>_normal.png`, and add height/splat functions in [`terrain_splat.glsl`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/terrain_splat.glsl) and [`world.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world.cr).
3. **Register Material Relief Specs:** Pair every new building/prop/bark texture in `@relief_specs` following the Section 4.3 relief budget.
4. **Author Continuous Grass & Normal-Transferred Canopies:** Generate a `160 × 64` grass strip + `176–224px` lacy canopy cluster(s), merge grass into one cached field mesh matching the terrain splat mask, and bake ellipsoidal crown normals via `build_tree_canopy_mesh`.
5. **Place World-Anchored Light Shafts, Colliders & Living AI:** Add 10–12 world-space light shaft clearings, register `Collider.circle` / `Collider.obb` + `WalkDeck` zones for all solid architecture/props/piers, and populate species-appropriate animated NPCs & fauna in [`world_ai.cr`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/world_ai.cr).

---

### Texture compression

Every texture's sidecar (`<file>.png.garnet.json`) chooses its GPU
compression, applied when the texture is imported:

| Textures | Desktop (`desktop-gl`) | Metal (`desktop-metal`) | Color space |
| --- | --- | --- | --- |
| Surfaces, props, foliage, terrain atlases (91) | BC7 | ASTC 6×6 | sRGB |
| Characters, portraits, animation frames, Spine atlases (82) | BC7 | ASTC 4×4 | sRGB |
| `*_normal.png` normal (+ height) maps (74) | BC7 | ASTC 4×4 | linear |
| `luts/*.png` color grading LUTs (6) | none | none | sRGB |

The Metal choice is a `"platforms": {"metal": {...}}` override of the BC7
default. Mip settings are unchanged (`"mipmaps": false`), so frames draw as
with the PNGs. Compression needs `basisu` (`brew install basis_universal`);
without it textures import uncompressed with a warning.

`tools/stage_assets.cr` stages the imported assets for a target, as a build
ships them: `crystal run tools/stage_assets.cr -- OUT desktop metal`. The
243 PNG textures (11.4 MB) stage to 4.5 MB of BC7 or 3.2 MB of ASTC KTX2,
and the staged asset tree drops from 16 MB to 8.5 MB (GL) or 7.5 MB
(Metal). A Metal frame rendered from the staged ASTC textures matches the
PNG build (mean absolute error 1.1%, mostly the animated fire).
`spec/texture_compression_spec.cr` checks every sidecar and the quality of
representative imports.

## 5. Lessons Learned, Common Pitfalls & Visual QA Checklist

These are concrete rendering regressions encountered and solved during Tideweave’s development—check every new scene against this list:

| Pitfall / Symptom | Root Cause | Solution Enforced in Tideweave |
|---|---|---|
| **Inside-out tree trunks or flat missing dark-side shading** | Inverted triangle winding (`(a, b, c)` instead of outward CCW `(a, c, b), (b, c, d)`) on custom revolved/extruded meshes | Verify outward CCW winding on every procedural mesh (`build_palm_trunk`, `build_olive_trunk`, `build_banyan_trunk`, `build_bamboo_post_mesh`, `build_shadow_disc`) |
| **Harsh, muddy, over-pitted stone & plaster walls** | Excessive `normal_scale` / `pom_depth` or unsmoothed Sobel height maps on 128px tiles | Use `240 × 240` tiles, apply double `smooth_heights` on stone/plaster/sand, and cap stone at `normal_scale: 0.20–0.22, pom: 0.04–0.05` and plaster at `0.14 / 0.00` |
| **Blurry hero tree trunks** | Procedural sine-wave bark textures stretched across large radii | Author a dedicated painted seamless `512 × 512` bark texture (`bark_banyan.png`) paired with high mesh/UV density (`18 × 36`, `4.5 × 3.0` tiling) |
| **Square brown posts & sideways roof thatch** | Reusing boxy timber primitives for bamboo pillars and unrotated roof slabs | Use `build_bamboo_post_mesh` (12-sided segmented cylindrical culm with 3D node rings) and rotate roof slabs `±π/2` around Y before pitching so bamboo strands run straight down the slope |
| **Hero tree crowns or windmill sails blurred by Tilt-Shift DoF** | Upper DoF gradient reaching too far down (`34%–45%` of screen height) with heavy sigma | Clamp `top_near` to `14%–28%` (`sigma 4.2`) and `deep_top` to `8%–17%` (`sigma 9.0`) in [`desktop.cr:129-170`](file:///Users/stephenbelanger/Code/crystal/garnet/engine/examples/tideweave/desktop.cr#L129-L170) |
| **God-rays look like a static screen-space overlay or milky haze** | 2D screen-space gradient streaks or high alpha occlusion over dark foliage | Use 3D depth-tested crossed ribbons in `render_world_light_shafts` with view-angle/distance fade, positive `rotate_z` matching upper-left sun, and near-additive premultiplied glow (`alpha * 0.14`) |
| **Walk-cycle height jitter or weapon switching hands** | Independent per-frame bounding-box scaling (`snap_pixel_sprite`), stray JPEG specks, or flipping asymmetrical side sprites | Use turnaround master → single-direction 6-frame sheets → `snap_sheet_group` (`< 40px` dust removal + shared median `target_h` + center-of-mass X) and inspect zoomed contact sheets |
| **Shadow swimming or detached shadows under feet/eaves** | Unsnapped shadow frustum or large constant depth bias | Snap orthographic shadow frustum to exact light-space texels (`ortho_size / 2048`) and use geometric normal-offset bias + 16-tap rotated Vogel-disk PCSS |
| **Rigid glowing block campfires** | Static emissive cube geometry | Use multi-layer back-to-front sorted procedural particles (`fire_particle.glsl`: coal bed, blackbody flames, helical sparks, under-lit smoke) + flickering `Lantern` |
| **Pixel-art billboards clipping during wind gusts** | Warping UVs on standard `0..1` quads | Always render wind-warped foliage on padded quads (`WIND_QUAD` / `WIND_QUAD_CENTERED` with `-0.18..1.18`, `-0.14..1.14` UVs) |
| **White halo / fringing around character & fauna sprites** | Additive 1-texel silhouette rim lighting (`color += rimGlow * rimMask`) lighting up dark pixel outlines | Keep `SPRITE_LIT_PROGRAM` / `tideweaveSpriteLighting` strictly multiplicative (`color *= light`) so dark pixel outlines stay crisp against bright sunlit backgrounds |
| **Heavy black ink border around greenery & tree canopies** | Synthetic `0.34×` dark outline ring added in `snap_pixel_sprite` plus 2px pure-black borders on raw `leaf_*` source sheets | Never stamp synthetic black outlines onto foliage; trim outer pure-black ink rims (`deink_passes`) and leaf-tint remaining dark silhouette pixels via 5×5 interior color lookup (`soft_foliage: true`) |
