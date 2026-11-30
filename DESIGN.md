# Tideweave — Game Design Document

> *"A shattered bowl cannot be forced back into clay—but bound with gold, every fracture becomes the strongest seam."*

---

## 1. High Concept & Vision

**Tideweave** is an 8–10 hour 2D modernized pixel-art fantasy RPG set across a sunlit, fractured archipelago. Viewed from a classic **45° oblique angle**, it pairs handcrafted, expressive pixel-art environments and sprites with modern **2D normal-mapped dynamic lighting, reactive water shaders, atmospheric depth, and warm HDR bloom**—capturing the warmth and nostalgia of 16/32-bit RPGs while transforming them into something luminous and tactile.

In combat, pixel-art heroes, spirits, and colossal bosses come alive through **Garnet’s Spine 4.2 skeletal animation integration** (`garnet-spine` / `garnet-spine-scene`), combining crisp pixel-art regions with fluid multi-bone kinematics, weapon/VFX sockets, mesh-deformed cloaks and nets, and synchronized multi-character **Weave** combos.

### Creative Pillars & Influences

| Pillar | Creative Touchstones | How It Shows Up in *Tideweave* |
|---|---|---|
| **Sun-Drenched Island Wonder** | *Chrono Cross*, *Zelda: The Wind Waker* | A vibrant turquoise archipelago where every island has an unmistakable silhouette, palette, music, and rhythm—starting with cozy regional ferries and opening into playable free-sailing across currents, squalls, and secret islets. |
| **Cultural Empathy & Harmony** | *Avatar: The Last Airbender*, *Studio Ghibli* | Island nations look wildly incompatible on first glance, with exaggerated customs and conflicting philosophies. Through exploration, listening, and mediation, you uncover their shared human roots and weave them together without erasing what makes each unique. |
| **Luminous Modernized 2D** | *Octopath Traveler*, *Final Fantasy* HD-2D | Crisp 45° pixel-art tilemaps and sprites illuminated by real-time 2D normal maps, sun-shafts, shimmering water reflections, lantern bloom, and weather particles. |
| **Expressive Spine Encounters** | *Chrono Trigger* + *Octopath* + *Griftlands* + Spine 4.2 | Turn-based battles and high-stakes debates unified around **Joint Turn** coordination, wearing down **Resistance** to defuse violence into sympathy, and wielding gathered cultural **Perspectives** as active skills. |

---

## 2. World History & Setting: The Shattered Sea

### The Sundering
Five generations ago, the world was one continuous landmass known as **Orea, the Whole Land**. Its great nations traded freely across inland roads until border rivalries over magic-conducting sea-glass and mineral springs spiraled into the **Chorus War**. Each nation forged a **Resonance Arm**—an arcane instrument capable of bending land, tide, wind, or magma.

When the nations unleashed their Resonance Arms simultaneously at the continent’s heart, the shockwave didn’t conquer anyone—it **cracked Orea into hundreds of islands**, sinking the weapons into the abyssal trenches.

### The Age of Quiet Shores
Cut off by treacherous currents and haunted by what their ancestors did, the surviving peoples retreated into isolation. Over five generations, each island evolved its own exaggerated, self-reliant way of life, forgetting that their ancestors once shared songs, star-charts, and trade roads. Life became peaceful—but fragile, inward-looking, and suspicious of outsiders.

### The Rising Threat: The Iron Hegemony of Vaelor
Now, one nation is breaking the silence. **Vaelor**, an industrialized volcanic archipelago whose fresh water is turning brackish as its caldera slowly subsides, is sending ironclad fleets across the Shattered Sea. Led by **Marshal Corvus Vance**, Vaelor is raiding quiet settlements, seizing elders and craftspeople, and dredging the seabed for the lost Resonance Arms.

Crucially, Vaelor is **not** cartoon evil: Vance and many of his citizens genuinely believe their homeland will drown within a generation unless they recover the ancient weapons, raise the seabed, and force the fractured islands back into one disciplined, resource-sharing empire. Understanding—and ultimately offering a better answer to—Vaelor’s desperation is the emotional climax of the story.

---

## 3. The Island Nations & Societies

Each major island is designed to feel immediately alien from the others in silhouette, color palette, architecture, social etiquette, and daily craft—yet every pair shares a hidden, deep structural kinship waiting to be discovered.

### 3.1 Kora-Tali — *The Woven Lagoons* (Tropical Southeast Asian / Austronesian-Inspired)
- **Visual Identity & Palette:** Sun-warmed turquoise shallows, coral reefs visible beneath rippling water, tiered thatched nipa-and-bamboo stilt houses, outrigger *paraw* canoes painted with bright geometric wave-motifs, terraced emerald hillside paddies fed by bamboo water-wheels, colossal banyan trees whose roots arch over sea-caves. Golden-amber dusk lanterns reflected in calm water.
- **Way of Life & Philosophy:** *Impermenance through togetherness.* Houses are built light on purpose so a whole village can lift and carry a neighbor’s home to higher ground before a typhoon. Wealth isn’t hoarded; it’s measured in how many people eat at your hearth.
- **Exaggerated Signature Details:**
  - Dawn markets happen entirely boat-to-boat across the lagoon—merchants toss spice bundles in woven baskets across open water.
  - Bridges are living, braided vine-trusses that sway softly underfoot.
  - Oral history and ocean routes aren’t written in books; village elders tie **Tali-Cords**—intricate knotted fishing-line tapestries whose knots encode reefs, currents, and family lineages.
- **Starting Settlement — Baloa Cove:** A quiet coastal fishing village tucked beneath a sea-arch cliff, home to Koa and his family.

### 3.2 Solis-Vela — *The Singing Cliffs* (Mediterranean / Aegean & Andalusian-Inspired)
- **Visual Identity & Palette:** Blinding whitewashed limestone domes, sun-baked ochre and terracotta roofs stepping down steep volcanic cliffs into deep cobalt water, giant canvas-sailed cliffside windmills turning lazily in the sea breeze, arched stone aqueducts draped in bougainvillea and citrus groves, vibrant mosaic plazas.
- **Way of Life & Philosophy:** *Permanence, craft, and joyful debate.* Citizens take immense pride in stone structures built to outlast ten generations, spirited public negotiation, midday rest under blue awnings, and midnight plaza feasts with mandolins and olives.
- **Exaggerated Signature Details:**
  - **The Echo Plaza:** A stepped marble amphitheater engineered so acoustic focal stones carry quiet truth clearly across the square while muddling shouted bluster—disputes are settled as theatrical civic debates.
  - **Bell-Line Post:** Messages and spice jars zip across cliffside rooftops on taut brass cables attached to chiming terracotta bells.
  - **Terracotta Goats:** Ribbon-horned mountain goats haul saffron carts up switchback stairs, treated like respected guild members.
- **Surface Clash vs. Deep Kinship:** Solis-Vela’s loud, contract-signing stone-builders initially view Kora-Tali’s soft-spoken bamboo villages as "unfinished" and Vinterholm’s stoic sailors as "rude." Yet their stone aqueducts and Kora-Tali’s bamboo sluices serve the exact same sacred principle: *water belongs to the whole town, never to one house.*

### 3.3 Vinterholm — *The Hearth-Fjords* (Nordic / Geothermal Fjord & Timber-Craft-Inspired)
- **Visual Identity & Palette:** Towering slate-and-obsidian fjords cut by steaming turquoise geothermal rivers, steep timber stave-halls with carved sea-serpent ridgebeams in deep madder red, pine green, and verdigris copper, translucent glass-dome winter gardens glowing warmly against snowy ledges, shimmering green-violet aurora reflections on glassy dark fjords.
- **Way of Life & Philosophy:** *Economy of words, weight of oaths, and shared warmth.* Speaking lightly is frowned upon; a promise made over a shared hearth-cup is binding for life. No grudge is allowed to survive the solstice—rivals must sit together in the volcanic bathhouses until steam softens their temper.
- **Exaggerated Signature Details:**
  - **Clinker-Breath Ships:** Flexible, overlapping cedar-plank hulls built to flex with shifting sea-ice rather than snap against it.
  - **Map-Cloaks:** Heavy hand-loomed wool cloaks whose geometric knit borders double as tactile star-and-current navigation charts usable even in blinding fog.
  - **Moss-Elks & Glass-Domes:** Gentle giant elk with lichen-draped antlers haul volcanic peat to warm crystal-domed orchards growing glowing frost-berries in midwinter.
- **Surface Clash vs. Deep Kinship:** Vinterholm’s blunt honesty collides head-on with Solis-Vela’s flamboyant bargaining. Yet when Koa compares a Vinterholm Map-Cloak to Solis-Vela’s oldest plaza mosaic, they prove to be **two matching halves of the exact same pre-Sundering current chart**—and Vinterholm’s flexible timber joinery is the only craft that can repair Solis-Vela’s quake-cracked aqueducts, while Solis-Vela’s citrus prevents Vinterholm’s winter blight.

### 3.4 Kiri-Nara — *The Cloud-Spire Isles* (Misty Highland East Asian-Inspired)
- **Visual Identity & Palette:** Tall karst limestone pillars emerging from silver sea-mist, connected by sweeping vermilion suspension bridges and terraced jade tea-fields, glazed celadon roof tiles catching soft rainfall, warm paper-lantern alleys climbing cliffside stairs, giant hand-painted silk kites soaring in the mountain updrafts.
- **Way of Life & Philosophy:** *Listening to the wind and honoring fractures.* Rather than fighting weather or hiding damage, Kiri-Nara’s artisans study air currents, host unhurried tea-parleys to read a guest’s mood before speaking business, and mend cracked porcelain—and even fractured cliff-bridges—with **sea-gold lacquer (*Kintsugi*)**.
- **Exaggerated Signature Details:**
  - **Kite-Towers & Sky-Post:** Massive articulated silk kites on bamboo winches read storm fronts miles away and ferry light cargo between misty spires.
  - **Chime-Terraces:** Wind-tuned bamboo pipes built into cliff faces hum different chord progressions depending on incoming weather—locals can "hear" a storm six hours before clouds appear.
  - **Tea-Listening:** Important visitors are served a bitter-sweet cloud-leaf brew; how you hold the cup and breathe is considered more honest than any speech.
- **Thematic Anchor:** Kiri-Nara’s gold-seam philosophy gives the archipelago—and Koa—the metaphor that defeats Vaelor’s conquest: *unity doesn’t require erasing borders; it means binding distinct pieces together at their edges with care.*

### 3.5 Vaelor — *The Sinking Foundry* (Industrial Maritime Empire)
- **Visual Identity & Palette:** Tiered basalt seawalls ringed by brass floodgates, copper-clad steam-dreadnoughts, glowing amber forge-furnaces cutting through damp iron-gray sea-fog, crimson-and-slate pennants, grand subterranean archives where ancient maps are pinned under brass calipers.
- **Way of Life & Philosophy:** *Discipline against the rising tide.* Proud engineers, clockmakers, and naval navigators haunted by a slow geological tragedy: their island sits on a subsiding volcanic shelf, and salt water is creeping into their wells.
- **Humanizing Details:** Beneath the stern imperial exterior, Vaelor’s dockworkers sing homesick work-shanties, sailors trade contraband Solis-Vela oranges and Kiri-Nara tea in secret, and conscripted families worry about their children’s future—making it possible to win hearts inside Vaelor itself.

---

## 4. Cast of Characters

Every playable companion joins from a distinct island, bringing a **culturally rooted combat class**, a **unique overworld field skill** (Zelda-style environmental exploration), and a **distinct Spine 4.2 rig**.

### 4.1 Playable Party (5 Members — Active Party of 3 in Combat, Quick-Swap on Bench)

| Character | Homeland & Class | Personality & Arc | Weapon & Field Skill | Spine 4.2 Combat Rig Showcase |
|---|---|---|---|---|
| **Koa** (14) | **Kora-Tali** — *Tide-Runner* | Restless, observant fisher-boy with scraped knees, a sun-bleached scarf, and an instinct for noticing small details. Begins driven by fear and anger to rescue his family; grows into the archipelago’s bridge-builder who listens before striking. | **Drift-Hook Spear & Casting Net.** *Field:* Grapple across lagoon gaps, snag distant switches/items, and read Tali-Cord markers. | Whipping multi-bone scarf & shell-beads; mesh-deformed casting net that arcs and wraps around targets; acrobatic pole-vault strikes. |
| **Nerea** (19) | **Solis-Vela** — *Chorus-Lancer* | Warm, theatrical, fiercely proud apprentice architect and bell-tuner who talks with her hands and hates sloppy stonework. Learns that stillness and compromise aren’t weakness. | **Tuning Halberd & Sun-Prism Buckler.** *Field:* Ring resonance bells to open acoustic stone doors and reflect sunbeams onto prism locks. | Flowing pleated cape with wind sway; prism-socket emitting additive light-beam VFX; rhythmic chime rings triggered on Spine `AnimationEvent`s. |
| **Bram** (36) | **Vinterholm** — *Hearth-Skald* | Broad-shouldered, dry-humored shipwright of few words whose knit cloak maps the northern currents. Distrusts southerners after a past trade betrayal; becomes the party’s grounding anchor and master boatwright. | **Runic Boat-Adze & Ember-Censer.** *Field:* Cleave cracked basalt/driftwood barriers and warm frozen sluices/braziers. | Heavy grounded windups with squash/follow-through; swinging censer chain on a bone socket driving dynamic point-light flicker; frost/ember attachment swaps. |
| **Mei-Lin** (22) | **Kiri-Nara** — *Kite-Weaver* | Calm, quietly mischievous wind-listener and lacquer-mender who speaks in vivid craft metaphors and collects odd teacups from every port. Struggles with whether staying neutral is peaceful or cowardly. | **Articulated Silk Kite & Gold-Lacquer Brush.** *Field:* Ride cliff updrafts to reach high ledges and mend cracked shrines/bridges with gold seams. | Dual-skeleton or IK-driven fluttering silk kite hovering beside her; brush-tip socket painting glowing golden lacquer arcs across allies. |
| **Tovin** (24) | **Vaelor** — *Salvage Mechanist* | Anxious, big-hearted imperial dive-engineer who signed up to save Vaelor’s wells, not burn villages. Helps Koa escape the troop barge and carries the guilt of his nation’s actions while proving Vaelor’s people can build instead of conquer. | **Pressurized Dive-Gauntlet & Steam Lantern.** *Field:* Operate pre-Sundering brass locks, read sunken pressure-valves, and reveal hidden submerged paths. | Articulated brass piston-arm with rotating pressure-gauge bone; visor flip attachment; steam-vent particles fired via timeline events. |

### 4.2 Key Non-Player Characters & Antagonists
- **Lola Maren (Koa’s Grandmother, Kora-Tali):** Master cord-weaver of Baloa Cove. Captured by Vaelor because her heirloom Tali-Cord holds the old reef-bearing to the **Heart-Spire**, the drowned capital of Orea.
- **Marshal Corvus Vance (Vaelor):** Dignified, weathered commander with salt-streaked hair and a brass prosthetic forearm lost in an early flood-wall collapse. Not cruel for sport—he forbids unnecessary slaughter, which makes the rogue squad’s burning of Baloa Cove a fracture inside Vaelor’s own ranks.
- **Captain Rhea Voss (Vaelor):** The ambitious, ruthless officer who actually ordered Baloa Cove burned to erase witnesses—serving as the sharp personal foil for Koa’s anger early on, forcing Koa to distinguish individual cruelty from an entire nation.
- **Captain Olo (The Ferryman):** A jovial, storytelling merchant-skipper who runs the early regional ferry routes, drops cultural trivia about each port, and later helps train Koa to read open-sea currents.

---

## 5. Story & Campaign Structure (8–10 Hours)

Designed as a **tight, zero-filler 8–10 hour arc** (structured so future islands and side-weaves slot in effortlessly without bloating the core journey).

### Prologue: *The Hidden Cove* (~30–45 min)
1. **Baloa Cove at Golden Hour:** Koa explores his vibrant stilt village—helping haul nets, racing across vine bridges, and learning the basics of movement, field hooks, and listening to Lola Maren’s Tali-Cord lore.
2. **The Secluded Beach:** Sneaking through a low-tide sea-arch to explore the forbidden Tide-Glass Grotto, Koa spots a squad of **Vaelorian marines** camped in a hidden inlet beside an iron landing-skiff. Overhearing Captain Voss’s lieutenant discuss orders to raid the island’s settlements and seize its cord-keepers, Koa bolts back through the banyan forest.
3. **Ashes on the Water:** Koa reaches Baloa Cove too late. Another squad has already torched the stilt houses—charred pilings hiss in the tide, the village is deserted, and only a dropped brass cargo-tag (*"Transfer: Solis-Vela Freight Pier -> Dredge-Hulk IV"*) and Lola Maren’s torn red tide-cord remain.
4. **The Stowaway:** Returning to the secluded beach under dusk lantern-light, Koa sneaks onto the departing Vaelorian supply barge (a tense, Ghibli-flavored stealth sequence hiding inside salted-fish crates and swinging beneath the rigging). Discovered mid-crossing by **Tovin**, a conflicted young Vaelorian mechanist horrified to learn Voss burned the village, Tovin slips Koa a diversion smoke-canister and drops a life-skiff—vowing to stay undercover long enough to find where the villagers were taken and meet Koa at the Solis-Vela lighthouse.

### Act I: *Shores of Stone & Mist — The Ferry Era* (~2.5–3 hours)
*Travel is via regional ferries and charted coasters, keeping early exploration focused while introducing cultural contrasts and mediation.*
1. **Solis-Vela (The Singing Cliffs):** Koa washes ashore below the whitewashed windmills. He meets **Nerea**, whose guild’s water-cisterns are failing while Vaelorian "trade envoys" pressure the council for port docking rights in exchange for iron pumps. Investigating the harbor warehouse reveals Baloa Cove’s villagers were transferred north toward Vaelor’s deep-sea dredge—and uncovers a bitter trade deadlock between Solis-Vela and a visiting Vinterholm delegation.
2. **First Mediation — The Echo Plaza Accord:** Using what he learned from both harbor workers and visiting northern sailors, Koa helps Nerea mediate the Echo Plaza dispute—preventing Vaelor from exploiting the rift and driving Captain Voss’s vanguard out of the harbor in a thrilling Spine boss battle against a **Vaelorian Dredge-Automaton**.
3. **Ferry to Kiri-Nara (The Cloud-Spire Isles):** Following clues from Tovin’s coded brass beacon, Koa and Nerea ride Captain Olo’s ferry through silver sea-mist to Kiri-Nara. Here **Mei-Lin** helps them track Vaelor’s survey balloons searching for the sunken **Wind-Chime Relic**. A local spirit-storm—triggered by Vaelorian sonar dredges disturbing a **Cloud-Koi Spirit**—threatens the terraced tea-fields.
4. **Second Mediation & Forging the Ship:** Rather than slaying the panicked Cloud-Koi, the party calms it through a blend of Nerea’s chimes and Mei-Lin’s wind-kites, then mediates an alliance between Solis-Vela’s stone-masons and Kiri-Nara’s kite-weavers. Together with freed Kora-Tali boatwrights rescued from a Vaelorian tender, they craft Koa a hybrid vessel combining every island’s signature engineering: **the *Tideweaver***!

### Act II: *The Open Sea — Free Sailing Awakens* (~3–3.5 hours)
*The Shattered Sea opens up completely! Players sail freely between major islands and 12+ optional discoverable islets, sea-shrines, floating markets, and sunken ruins.*
1. **Voyage to Vinterholm (The Hearth-Fjords):** Sailing north on warm trade currents into aurora-lit fjords, the party meets **Bram** during a tense bathhouse/dockside standoff. Vinterholm refuses to get dragged into "southern wars"—until Koa proves through Bram’s Map-Cloak and Solis-Vela’s star-mosaic that Vaelor’s next target is a Resonance Arm sleeping directly beneath Vinterholm’s own geothermal sea-arch.
2. **Third Mediation — The Bathhouse Oath:** Bridging Bram’s stoic elders with Nerea’s impassioned envoys and Mei-Lin’s tea-diplomacy produces the **Three-Tide Accord**: Vinterholm contributes its flexible cedar hulls and frost-wards, Solis-Vela supplies citrus and glass prisms, and Kiri-Nara supplies storm-kites—forming a peaceful merchant-rescue fleet.
3. **The Sunken Archive Raid & Tovin Joins:** Sailing into the fog-shrouded **Dredge-Citadel** (a half-submerged Vaelorian salvage platform built over a pre-Sundering ruin), the party reunites with **Tovin** (who permanently joins as the 5th party member), confronts Captain Voss, and frees Lola Maren and the Baloa Cove villagers!
4. **The Twist:** During the escape, Koa learns the truth about **Vaelor’s sinking caldera**—and realizes Marshal Vance has already recovered two Resonance Arms and is sailing for the **Heart-Spire** at the center of the Shattered Sea to force the continent back up from the ocean floor, unaware that triggering the weapons again will trigger a second Sundering that will sink *every* island.

### Act III: *The Gold Seam — Weaving the Archipelago* (~2–2.5 hours)
1. **The Council of Five Tides:** On the newly rebuilt floating dock of Baloa Cove (rebuilt by artisans from *all* the islands—bamboo frames, limestone hearths, cedar keels, and vermilion bridges standing side-by-side!), Koa leads a grand summit—including sympathetic Vaelorian engineers brought by Tovin.
2. **The Alternative Plan:** Instead of merely stopping Vance, the united nations design a **peaceful engineering solution** using every culture’s craft to stabilize Vaelor’s caldera and desalinate their wells—*if* they can reach the Heart-Spire and stop the Resonance Arms before Vance activates them.
3. **The Heart-Spire (Final Dungeon & Finale):** Sailing together through the roaring Maelstrom Curtain into the breathtaking, sunlit-under-water dome of sunken Orea. Multi-stage Spine boss climax: first facing **Marshal Vance & his Ironclad Sovereign**, then—when the unstable ancient relics awaken on their own as **The Chorus Remnant**—**Vance fights alongside your party** to seal the weapons in a dazzling 5-culture **Archipelago Weave**!
4. **Epilogue:** Sun rises over a connected sea. Baloa Cove thrives anew; ferries and sails criss-cross glowing currents; Vaelor’s seawalls bloom with Kiri-Nara moss-gardens and Solis-Vela citrus terraces; Koa sets out on his next voyage, scarf flying in the wind.

---

## 6. Creatures, Spirits & Wildlife

Inspired by *Studio Ghibli* and *Avatar: The Last Airbender*, wildlife feels ecological, fantastical, and deeply tied to each island’s climate—often quirky hybrid fauna or ancient elemental spirits rather than generic goblins and slimes.

| Biome / Region | Everyday Fauna (Ambient & Friendly) | Combat Creatures & Spirits (Spine-Animated) |
|---|---|---|
| **Kora-Tali (Lagoons)** | **Lantern-Crabs** (carry glowing sea-glass on shells), **Banyan-Gliders** (winged lemurs), **Chorus-Frogs**. | **Reef-Snapper** (coral-armored ambush crab), **Tide-Mantis** (water-skimming blade spirit), **Banyan Mimic** (animated root-tangle). |
| **Solis-Vela (Cliffs)** | **Terracotta Goats** (ribbon-horned cart pullers), **Sun-Swallows**, **Mosaic Lizards**. | **Sirocco Gryphlet** (feathered cliff-hawk with heated updrafts), **Salt-Golem** (ancient cistern guardian woken by earthquakes), **Glass-Wasp Swarm**. |
| **Vinterholm (Fjords)** | **Moss-Elks**, **Steam-Otters** (lounging in hot springs), **Aurora-Owls**. | **Rime-Tusk Boar** (frost-bristled charger), **Geyser-Wisp** (boiling steam spirit), **Fjord-Draugr Husk** (barnacle-encrusted sunken sentinel). |
| **Kiri-Nara (Cloud-Spires)** | **Paper-Moths**, **Tea-Monkeys**, **Bamboo-Finches**. | **Gale-Tengu Kite** (possessed festival kite), **Porcelain Automaton** (cracked temple guard with glowing seams), **Cloud-Koi** (majestic aerial river-spirit boss). |
| **Open Sea & Vaelor** | **Singing Manta-Rays**, **Drifting Lantern-Jellies**, **Harbor Seals**. | **Vaelorian Marines & Diver-Troopers** (human, parley-able!), **Dredge-Automaton** (multi-limbed brass salvage mech), **Barnacle Leviathan** (ancient seabed beast woken by sonar), **The Chorus Remnant** (final crystalline/sonic multi-part Spine boss). |

---

## 7. Core Gameplay Mechanics

*Tideweave* unifies physical encounters and high-stakes cultural debates under **one shared tactical system**: turn coordination through **Joint Turns**, wearing down **Resistance** to defuse hostility into sympathy, and wielding lived cultural **Perspectives** as active skills.

### 7.1 Turn Coordination & Joint Turns (Replacing Field-State Bookkeeping)
Instead of juggling an abstract elemental field meter, tactical depth comes directly from **coordinating allies along a visible Turn Ribbon**:

1. **Visible Turn Ribbon:** The top timeline displays upcoming actor turns (both allies and opponents) along with telegraphed opponent intents (e.g., *Lunge*, *Suppression Volley*, *Crowd Jeer*, *Rigid Dogma*). Fast skills, Koa’s **Net-Snare**, and Mei-Lin’s **Updraft** visibly shift icons along the ribbon.
2. **Trading Individual Turns for Joint Turns (*Weave Link*):**
   - On any ally’s turn, instead of taking a solo action, they may **Link** with another party member further along the ribbon—trading their individual turn to synchronize both icons into a single **Joint Turn** (2-character, or even 3-character when all three link!).
   - **Tactical Trade-Off:** Linking concentrates power, utility, or rhetorical punch into one decisive fused action that far outperforms separate solo turns *in the right situation*—at the cost of giving up an earlier interruption window and risking link disruption if the waiting ally takes an unguarded heavy blow.
   - **Synchronized Spine 4.2 Choreography:** Firing a Joint Turn plays a custom multi-skeleton Spine sequence across the arena:
     - *Sun-Net Refraction* (**Koa + Nerea**): Koa casts a water-beaded net while Nerea refracts a solar prism through the droplets—blinding aggressive beasts or shattering an automaton’s optics without lethal force.
     - *Hearth-Draft Temper* (**Bram + Mei-Lin**): Bram vents volcanic steam while Mei-Lin funnels it with her silk kite into a soaring updraft—steadying the party and pushing enemy turns back down the ribbon.
     - *Anchor-Hook Brace* (**Koa + Tovin**): Koa tethers a charging construct with his drift-hook while Tovin vents a steam-clamp from his dive gauntlet—pinning and disarming heavy foes.
     - *Prism-Censer Aurora* (**Nerea + Bram**): Tuning bell + geothermal embers—weaves a shimmering ward that protects linked allies while softening enemy hostility.
     - *Gold-Seam Aegis* (**Mei-Lin + Tovin**): Riveted brass + golden lacquer—absorbs an incoming volley and converts the absorbed pressure into Resolve recovery and bonus turn speed.
3. **Poise & Guard-Breaking:** Opponents telegraph stances and guard postures (physical armor, aggressive charge, or stubborn rhetorical walls). Deflecting a charge, targeting a weak posture, or catching a contradiction breaks their **Poise**, staggering them briefly and opening a clean window for either a physical subdue or a devastating empathetic breakthrough.

### 7.2 Non-Violent Tension: Enduring Force & Breaking Resistance
In *Tideweave*, **violence comes at you from the outside**—panicked wildlife driven mad by Vaelorian sonar, cornered marines following desperate orders, defensive island sentinels, and runaway pre-Sundering machines. You never have to escalate into cruelty to win, **but defusing a crisis is never easy or free**:

- **Dual-Track Tension (`Vitality` & `Resistance`):**
  - **Incoming Pressure:** Opponents actively threaten your party’s **Vitality** (in physical encounters) and **Composure** (in debates and tense standoffs). You must actively defend, brace, reposition, disarm, and heal just to stay standing long enough to be heard.
  - **Opponent Resistance:** Every living opponent (and even many panicked spirits) carries a **Resistance** gauge—their guardedness, fear, pride, or panic—protected by **Stance Shields** (e.g., *Cornered*, *Orders-Bound*, *Territorial*, *Blind Fury*).
  - **Physicality + Words Interlaced:** You cannot simply press "talk" and skip a fight. A charging Reef-Snapper won’t listen until Bram deflects its claw and Koa snares its pincers; a Vaelorian squad won’t hear reason while their sergeant’s formation buff is intact. Wearing down Resistance down to zero shifts the opponent into a **Sympathetic State**—lowering weapons, calming down, or even stepping aside to offer a clue or keepsake.
  - **Non-Lethal Physical Resolution:** Even when fighting mechanical constructs or choosing to subdue a hostile threat physically, the party’s animations and outcomes emphasize disarming, disabling, or driving threats back rather than slaughter—while **Sympathetic Defusal** yields unique Perspectives, preserves characters as future allies, and earns island goodwill.

### 7.3 Battles of Conviction: Debate & Mediation as High-Stakes Combat
Major cultural disputes and ideological confrontations (Solis-Vela’s **Echo Plaza**, Vinterholm’s **Bathhouse Oath**, Kiri-Nara’s **Tea Parley**, and confronting **Marshal Vance**) are **authored, branching Battles of Conviction** built on the exact same tactile loop—making a war of words feel as tense, kinetic, and strategic as any boss fight:

- **Two-Way Persuasion (They Can Break *You* Too!):**
  - Opponents wield their own rhetorical moves, stances, and counterarguments—targeting **your party’s Composure / Conviction** to pull *you* down toward a **Sympathetic State to their perspective** (e.g., an elder’s isolationist fear, a guildmaster’s hard-nosed mercantilism, or Marshal Vance’s desperate utilitarian logic).
  - Watching your own Conviction gauge bend under a genuinely compelling counterargument makes the debate feel real, human, and electrically tense.
- **Tactical Debate Actions & Joint Synthesis:**
  - *Listen / Read Subtext:* Exposes the opponent’s hidden fear or unspoken priority behind their surface demand.
  - *Challenge / Expose:* Chips away at rhetorical Poise when an opponent’s argument contradicts their own stated values.
  - *Reframe (Parry):* Timed against a telegraphed accusation, flips the opponent’s premise into shared ground—dealing heavy Resistance damage while restoring party Composure.
  - *Affirm / Hold Space:* Calms rising crowd hostility and lowers an opponent’s defensive shield so your next argument lands cleanly.
  - *Joint Synthesis (Joint Turn!):* Two companions from *different* cultures trade their turns to deliver a **fused cross-cultural argument** (e.g., Nerea’s Solis-Vela civic aqueduct tradition paired with Bram’s Vinterholm winter-oath solidarity) that pierces an opponent’s deepest blind spot!
- **Expressive Spine 4.2 Staging:** Debates play out with full Spine 4.2 character rigs on a lit council stage—characters lean in on sharp rebuttals, recoil or steady each other when crowd pressure surges, unroll knotted Tali-Cords, chime brass tuning-forks, or pour tea as lighting and shader contrast shift with the momentum of the room.
- **Scripted Multi-Outcome Branching:** Mediation battles are crafted scenarios with genuine consequences rather than a binary win/retry wall:
  - **Golden Accord:** You wear down both sides’ Resistance and weave a synthesis neither side envisioned alone—transforming the harbor, unlocking rare Weaves, and uniting both factions.
  - **Uneasy Compromise:** You settle the immediate crisis without fully bridging the rift—the story advances with visible friction, stricter trade terms, or a harder path ahead.
  - **Swayed / Yielded Ground:** If an opponent breaks *your* party’s Conviction, you must concede a real story point (e.g., granting Vaelor temporary docking access or parting with leverage) and adapt your route until you earn new Perspectives to revisit the issue.

### 7.4 Perspectives as Active Skills (World Nuance = Combat & Wit Arsenal)
**Perspectives** are not passive quest items tucked away in a menu—they function directly like **equipable combat & debate skills** usable in **both** regular encounters and Battles of Conviction. The deeper you explore an island, talk to elders, share meals, examine architecture, and notice how different peoples experience the world, the richer your tactical choices become:

| Perspective Skill | How You Discover It in the World | Use in Physical Encounters | Use in Battles of Conviction |
|---|---|---|---|
| **Shared Water** | Inspecting Kora-Tali bamboo sluices *and* Solis-Vela’s public cisterns. | Soothes panicked water/reef spirits; massively drops their Resistance when Poise is broken. | Shatters "scarcity / hoarding" arguments and counters isolationist trade tariffs. |
| **Tide-Cord Memory** | Studying Lola Maren’s knotted lineage tapestries in Baloa Cove. | Reveals weak joints on pre-Sundering constructs and extends Joint Turn link windows. | Counters Vaelorian claims that "old island history is lost" and anchors ancestral testimony. |
| **The Flexible Hull** | Watching Vinterholm shipwrights steam-bend clinker planks around ice pressure. | Party stance that absorbs a heavy hit and accelerates allies up the Turn Ribbon. | Reframes rigid "strength means never yielding" rhetoric back onto the speaker. |
| **Kintsugi Seam** | Assisting Mei-Lin mend a cracked tea-bridge in Kiri-Nara. | Converts missing Vitality/Composure into a glowing golden ward for the next round. | Reframes ancient war-scars as proof of survival rather than fuel for vengeance. |
| **Homesick Shanty** | Overhearing off-duty Vaelorian dockworkers humming a folk tune on the ferry pier. | Cuts Vaelorian marine Resistance sharply and disables their *Orders-Bound* shield. | Cracks hardline military authority in councils by appealing to the humanity of the ranks. |
| **Echo-Stone Listening** | Experimenting with the acoustic focal tiles in Solis-Vela’s amphitheater. | Amplifies Koa’s *Listen* across all enemies at once, exposing every tell and need. | Reflects a shouted crowd-intimidation attack back as calm clarity. |

### 7.5 Exploration & Sea Travel
- **45° On-Foot Exploration:**
  - Crisp 8-directional movement with subtle height elevation (stairs, cliff terraces, stilt walkways, roof bridges).
  - Switch lead character on the fly (or trigger context prompts) to use **Field Skills** (*Zelda*-style): Koa’s hook-grapple, Nerea’s bell-chime & prism, Bram’s adze-cleave, Mei-Lin’s kite-glide, Tovin’s brass-valve key.
  - Visible wandering enemies on the field (no jarring invisible random encounters—approach, evade, or engage them to seamlessly transition into the Spine encounter arena!).
- **Phase 1 — Regional Ferries (Act I):**
  - Buy passage or stow away on scheduled vessels. During crossings, walk the deck, talk to fellow passengers from other islands (earning early **Perspectives**!), trade regional snacks, and experience dynamic sea-weather vignettes.
- **Phase 2 — Open Free-Sailing (Act II–III):**
  - Pilot the ***Tideweaver*** directly across the 2D modernized sea overworld.
  - **Sailing Mechanics:** Trim your sail to catch live **Wind Ribbons**; ride glowing **Tide-Currents** for high-speed travel; hoist Mei-Lin’s **Storm-Kite** to vault over reef-bars or surf updrafts; lower Tovin’s **Salvage Bell** at bubbling wreck-sites to dredge up lost pre-Sundering artifacts and ancient sea-charts!
  - **Discoverable World:** 12+ optional micro-islets (a floating lantern night-market, a singing whale-bone arch, an abandoned pre-Sundering conservatory, a retired Vaelorian lighthouse keeper’s garden) that reward curiosity with new **Perspectives**, recipes, skins, and Weave lore.

---

## 8. Art Direction, Modernized 2D Shaders & Audio

### 8.1 Modernized 45° Pixel Art Pipeline
Rather than 3D low-poly geometry, *Tideweave* commits to **pure, loving 2D pixel art elevated by modern GPU lighting and shaders**:
- **Virtual Resolution:** `480×270` (or `640×360`) crisp nearest-neighbor pixel-art world canvas (`G::Filter::Nearest`), composited cleanly into native high-DPI output so UI lettering, lighting gradients, and bloom halos look silky-smooth while every pixel edge stays razor-sharp.
- **45° Oblique Tilemaps:** Multi-layered height-tiered tilemaps (submerged seabed -> translucent water -> shoreline foam -> ground/plaza -> wall fronts -> Y-sorted actors/props -> roof overhangs -> drifting cloud shadows & birds).
- **2D Normal-Mapped Lighting:** Every tileset, prop, and sprite sheet ships with a paired **tangent-space normal map** (baked or hand-painted 45° bevels) and **emissive mask**:
  - Real-time sun direction sweeps smoothly across morning, noon, golden hour, and lantern-lit night.
  - Dynamic warm point lights flicker from hanging bamboo lanterns, cliffside windows, hearth braziers, and combat spell VFX—casting specular glints on wet cobblestones, glazed roof tiles, and brass armor.
- **Water & Atmosphere Shaders:**
  - Multi-layer 2D water shader combining submerged seabed tint, scrolling caustic light-webs, animated shoreline foam, planar sprite/building reflections distorted via `Garnet::Graphics::DisplacementOp`, and sparkling sun-glints.
  - Soft depth haze between elevation tiers (mist pooling beneath Kiri-Nara’s spires, sea-spray over Solis-Vela’s cliffs) and selective **HDR Bloom** (`ToneMap` + `GaussianBlur`) on lanterns, solar prisms, aurora ribbons, and gold-lacquer seams.

### 8.2 Pixel-Art Spine 4.2 Rigging Rules
To ensure Spine animations look authentically pixel-art rather than "flash-puppeted":
- **Nearest-Neighbor Atlas Sampling:** All Spine atlas pages use `Filter::Nearest` (`Garnet::Spine::Asset` reads page filter directly from the `.atlas` file).
- **Pixel-Snapped Rendering & Stepped Keyframes:** Combat rigs author key poses with **stepped/snappy anime-inspired timing** (clear anticipation, smear-frame attachment swaps on impact, crisp settle) and snap bone/render output to the pixel grid where appropriate so limbs never shimmer awkwardly.
- **Modular Pixel Limbs + Swap Attachments:** Instead of stretching one flat box, rigs combine articulated limbs, layered cloaks/scarves, facial expression slots, weapon smears, and **Spine Skins** (allowing visual upgrades or cultural festival outfits without duplicating skeletons!).
- **Socket-Driven VFX & Lighting:** Using `Garnet::Spine::Scene::Socket`, particle bursts, spell ribbons, and dynamic 2D point lights attach directly to bone/slot frames (e.g., Bram’s swinging ember-censer actually lights nearby enemies and tiles as it swings!).
- **Timeline `AnimationEvent` Sync:** Hit-stop frames, damage/resistance popups, camera shake, sound effects, rhetorical emphasis flashes, and shader pulses fire directly from Spine `AnimationEvent`s—keeping animation and encounter juice tightly coupled in both combat and debates.

### 8.3 Adaptive Cultural Audio
Each island has a signature acoustic palette built around Garnet’s audio engine (`garnet-audio` / `garnet-audio-scene`):
- **Kora-Tali:** Bamboo marimba, kulintang bronze gongs, warm acoustic guitar, ocean surf.
- **Solis-Vela:** Bright mandolin/bouzouki arpeggios, hand-claps, terracotta bell chimes, Mediterranean strings.
- **Vinterholm:** Bowed nyckelharpa, deep wooden flutes, rhythmic frame-drum, soft wind-harp.
- **Kiri-Nara:** Guzheng plucks, expressive erhu melody, rain-on-bamboo percussion, wind-chimes.
- **Vaelor:** Low brass ostinatos, ticking clockwork percussion, distant steam-whistles—softening into warm cello chords in its quieter, human moments.
- **The Weave Motif:** Whenever two characters execute a **Weave Combo** or two islands sign an accord, their respective signature instruments literally layer together in harmony over a shared pentatonic/modal sea-theme!

---

## 9. Scoped Playable Vertical Slice (Garnet + Spine Demo)

To make *Tideweave* a real, shippable, deeply polished Garnet demo (while leaving clean architecture to grow into the full 8–10h game), we will first build a **self-contained 25–40 minute Vertical Slice** in `engine/examples/tideweave/`:

### Slice Content & Beats
1. **Act 0 — Baloa Cove & The Secluded Beach (Prologue):**
   - Explore the sunlit stilt village of **Baloa Cove** (water shader, normal-mapped bamboo huts, swaying vine bridge, interactive villagers & Lola Maren’s Tali-Cord).
   - Sneak through the sea-arch to the secluded beach; witness the Vaelorian landing squad’s conversation; sprint back to find Baloa Cove burning (dramatic dynamic fire-light + ember particles + smoke bloom!).
   - Brief stowaway stealth vignette on the Vaelorian barge -> meet **Tovin** -> escape by skiff.
2. **Act 1 — Solis-Vela Harbor & Echo Plaza:**
   - Arrive via morning tide at **Solis-Vela** (whitewashed limestone steps, turning windmills, warm terracotta normal-mapped lighting, acoustic bell-lines).
   - Recruit **Nerea** (and cross paths with visiting Vinterholm shipwright **Bram**, who joins for the slice’s climax so players experience a full 3-member cultural party!).
   - Explore the harbor, gather cultural **Perspectives** (*Shared Water*, *Homesick Shanty*, *Echo-Stone Listening*), and play through the **Echo Plaza Battle of Conviction** (a multi-outcome Spine-staged debate bridging Solis-Vela’s stone-guild and Vinterholm’s sailors—where the opposing guildmaster actively presses *your* party’s Composure—unlocking the **Sun-Net Refraction** & **Prism-Censer** Joint Weaves!).
3. **Act 2 — Skiff Sailing Teaser & Sunken Reef Shrine:**
   - Pilot a small outrigger skiff across the sunlit coastal bay (**playable 2D sailing** with wind ribbons, sea-current boost, shimmering water reflections, and 2 tiny discoverable islets!).
   - Confront Captain Voss’s salvage team at the **Sunken Reef Shrine** in a showcase of **Spine 4.2 turn-based encounters**:
     - **3 Hero Spine Rigs:** Koa (*Tide-Runner*), Nerea (*Chorus-Lancer*), Bram (*Hearth-Skald*), each with idle, solo action, brace/deflect, debate-gesture, hurt, victory, and synchronized **Joint Turn Weave** animations + socketed VFX/lights.
     - **4 Enemy Spine Rigs + 1 Multi-Part Spine Boss:** Reef-Snapper (defusable via soothing after deflecting a charge), Sirocco Gryphlet, Vaelorian Marine squad (Resistance-breakable via *Homesick Shanty* & *Shared Water* Perspectives!), and **Dredge-Automaton Mk. IV** (multi-bone articulated boss with breakable claw/boiler attachments and phase-shift animations).
   - Slice concludes with the villagers’ first clue pointing toward Kiri-Nara and the promise of the open Shattered Sea (*"To Be Continued — Demo Complete"* with option to keep free-sailing the bay!).

### Technical Mapping to Garnet Shards

| System | Garnet Shard(s) | Implementation Plan |
|---|---|---|
| **Spine Encounter Rigs** | `garnet-spine`, `garnet-spine-scene` | Author/generate crisp pixel-art Spine 4.2 `.json` + `.atlas` + PNG sheets (`Filter::Nearest`); drive via `Garnet::Spine::Scene::Plugin`, `Skeleton`, `Socket` (weapons, censer light, prism beams, debate props), and `AnimationEvent` impact/emphasis/SFX triggers. |
| **45° Modernized 2D World** | `garnet-graphics`, `garnet-scene` | Layered `Tilemap` + Y-sorted world sprites into albedo/normal/emissive `RenderTarget`s; custom 2D normal-mapped lighting pass; `DisplacementOp` water ripples & reflections; `ToneMap` + `GaussianBlur` bloom; `ColorMatrix` biome grading. |
| **ECS & Simulation** | `garnet-ecs`, `garnet-scene` | Keep combat & debate rules (Turn Ribbon, Joint Turn linking, Vitality/Composure/Resistance tracks, Perspective skills), sailing physics, and branching quest flags completely decoupled from frame rendering for fast deterministic `crystal spec` coverage. |
| **UI & Dialogue** | `garnet-ui`, `garnet-text-harfbuzz`, `garnet-vector` | Flexbox-laid-out dialogue portraits, Resistance/Composure conviction meters, Turn Ribbon with live Joint-Link connectors, Perspective skill deck, and crisp high-DPI storybook typography over the pixel-art viewport. |
| **Audio & Saves** | `garnet-audio`, `garnet-storage` | Regional procedural/layered music stems, Spine-event-synced combat & debate SFX, ambient surf/wind/harbor beds, atomic versioned save slot. |

### Engineering Milestones for the Vertical Slice
1. **M1 — Modernized 2D Renderer & Shader Sandbox:** 45° oblique tilemap + normal-mapped dynamic point/sun lighting + shimmering reflective water shader + bloom, verified with day/dusk/night captures.
2. **M2 — Spine 4.2 Pixel-Art Encounter Rig Pipeline:** Authoring tool/exporter producing valid Spine 4.2 pixel-art skeletons + atlases, `garnet-spine-scene` playback with `Socket` lighting/VFX, multi-skeleton Joint Turn synchronization, and `AnimationEvent` triggers, verified via lineup captures and specs.
3. **M3 — Unified Encounter Engine (Joint Turns, Resistance Defusal, Debates & Perspectives):** Deterministic engine handling Turn-Ribbon linking, dual-track Vitality/Composure vs. Resistance, Perspective skills, and branching Battle of Conviction outcomes, covered by headless unit specs.
4. **M4 — Prologue & Solis-Vela Exploration + Echo Plaza Debate:** Playable Baloa Cove (intact + burned + stowaway vignette), Solis-Vela town, Field Skills, Perspective discovery, and the multi-outcome Echo Plaza Battle of Conviction.
5. **M5 — Coastal Free-Sailing & Reef Shrine Climax:** Playable 2D skiff sailing with currents/wind/islets, Sunken Reef Shrine, parley-able Vaelorian marines + Dredge-Automaton boss encounter, adaptive audio, save/load, and full end-to-end verification captures.
