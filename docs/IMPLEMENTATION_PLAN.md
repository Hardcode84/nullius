# Nullius* implementation status

Release `0.0.7`, reviewed 2026-11-17.

## Authority

| Scope | Authority |
|---|---|
| Planet validation | [Vulcanus](validation/vulcanus.md), [Fulgora](validation/fulgora.md), [Gleba](validation/gleba.md) |
| Implemented mechanics | Resolved prototypes and runtime scenario results |
| Planet mechanics and progression | Planet design documents |
| Other planets and endgame | Space Age brainstorming document |
| Factorio 2.1 migration | [Port assessment](FACTORIO_2_1_PORT.md) |

## Implemented mechanics

| Area | Implemented contract | Evidence |
|---|---|---|
| Space Age load | Nullius* requires Factorio and Space Age 2.1.20 or later in the 2.1 series. Quality is incompatible. | Strict prototype load |
| Planet access | Probe research gives access to Vulcanus, Fulgora and Gleba. Each force gets one wreck and one shared android on each planet it unlocks. The quick-start command transfers its caller. | Activation and shared-body scenarios |
| [Planet research](validation/vulcanus.md#planet-research) | Planet research unlocks every planet-only recipe after the ordinary or mass production research for the same capability; no boxed planet recipe opens before its ordinary boxed counterpart | Research tree `planet_unlocks` and `planet_boxed_bypasses`, unlock scenarios, 0.0.7 upgrade bridge |
| Bootstrap | Free lava intake and diminishing-return gas vent prime a net-positive lava-gas loop | Vent-prime and gas-self-power scenarios |
| Pneumatic factory | Eligible non-heavy-industry machines switch on Vulcanus through the common transition system; working machines expose correctly sized process-heat interfaces | Pneumatic lifecycle scenarios |
| Local materials | Lava separation, bloom cooling, aluminum reduction, sulfur catalysis, inorganic barrels, renewable graphite, alkali, lubricant, glass, concrete, sulfuric acid, boric acid, and metallic sodium are reachable without seawater, organic chemistry, or electricity | Production scenarios and prerequisite manifests |
| Local science | Geology, climatology, mechanical, electrical, chemical, bootstrap metallurgic, and efficient metallurgic packs are producible | Science-production scenarios |
| Thermite explosives | Inorganic chlorine, sulfur dioxide, aluminum powder, circuitry, and a disposable miner produce stable cliff explosives without electricity or organic chemistry | Thermite scenario and prerequisite manifest |
| Hot casting | Hot metalworking unlocks thermal casting of iron and aluminum blooms before spoilage. Water quenching increases iron and aluminum plate and rod yields. | Hot-casting and water-quenching scenarios, prerequisite manifests, and planner comparison |
| Refractory production | Local mineral byproducts become refractory mix and bricks for organic-free tier-2 heat pipes and improved high-temperature radiators | Refractory-production scenario and prerequisite manifest |
| Titanium pilot | Synthetic rutile and TiCl4 feed aluminothermic reduction; chloride recovery and three titanium plates close refractory hydro-plant-2 and foundry-2 construction | Titanium pilot and construction scenarios and manifests |
| Construction closure | The Vulcanus cell reproduces the buildings and logistics required to scale the implemented slice | Construction-closure scenario and manifest |
| Thermal industry | Pneumatic technology unlocks global tier-1 heat-powered crushers, furnace sizes, and foundries; metallurgic research unlocks tiers 2-3; eligible recipes receive innate and repeatable productivity | Thermal and productivity scenarios |
| [Fulgora industry](PLANET_FULGORA.md) | Lightning supplies power. Overload affects the grid. Deep drilling supplies copper, and hydrocarbons supply helium. Local industry also produces polymers and climate science. | `fulgora-grid-overload`, `fulgora-deep-drilling`, `fulgora-helium`, Fulgora production contracts |
| Rocket launches and cargo | Silos fill platform requests. Vulcanus has a pneumatic silo and Gleba a nutrient silo. A platform can deliver cargo to Vulcanus and return empty canisters to Nauvis. | `launch-vehicle`, `silo-platform-request`, `vulcanus-silo-request`, `gleba-rocket-silo`, `platform-first-flight` |
| Radio astronomy | Arrays on Nauvis, Vulcanus, and Fulgora record signals. Correlators combine the recordings for astronomy research. | `astronomy-array`, `astronomy-transit`, `astronomy-correlation` |
| Nuclear power and antimatter | Seawater supplies uranium for gas centrifuges. Traps collect antimatter in Fulgora orbit and require recharging before the contents spoil. | `seawater-uranium`, `uranium-enrichment`, `antiproton-capture` |
| [Gleba cultivation](PLANET_GLEBA.md) | Gleba blocks electricity generators, water intakes, normal logistic bots, ordinary air, and oxidant voids; nutrient air filters draw Gleba air, which distilleries separate into nitrogen. Nutrient-mode machines (including inserters, assemblers, pumps, and upgrade chains) burn nutrient goop fixed from ferric rock and recycled from digestate; dead culture digests back into the loop. Leach residue roasts into standard silica for glass casting; every starter machine is rebuilt locally with culture plastic and rubber and silica substitutions; local assays make biochemistry and microbiology packs for Wild Strain Cultivation, Biogeochemistry and the biology lab. | `gleba-cultivation`, `gleba-fuel-spoilage`, `gleba-surface-and-modes`, `gleba-nutrient-technology.args`, `gleba-cultivation.args`, `gleba-kit.args`, `gleba-kit` |
| [Gleba chemistry](PLANET_GLEBA.md#core-loop) | Gleba air separation yields hydrogen sulfide, a fluid without a barrel. Biogeochemistry, researched on Gleba with biochemistry packs after Nutrient Technology, unlocks water by sulfidation, acid liquor, hydrogen and sulfur by hydrogen sulfide splitting, acid from the sulfur, carbon dioxide and gypsum by neutralization, oxygen and lime from gypsum, sulfur dioxide and iron sulfide reduction, graphite from digestate, ammonia by nitrogen fixation and aluminum hydroxide by bioleaching leach residue, all in Gleba modes without electricity; local oxygen casts ordinary steel. The air filter and distillery for the hydrogen sulfide are built locally before any water | `gleba-chemistry`, `gleba-surface-and-modes`, `gleba-chemistry.args`, `gleba-chemistry-sinks.args`, `gleba-hydrogen-sulfide-machines.args`, `gleba-sulfur.args` |
| [Gleba biochemistry](PLANET_GLEBA.md#from-the-probe-to-a-biology-lab) | Biochemistry 1, researched in the biology lab with biochemistry and microbiology packs after Wild Strain Cultivation and Biogeochemistry, recovers sugar, amino acids, fatty acids and nucleotides from domesticated culture and makes biochemistry packs from them. Organic Chemistry 6 unlocks the nanofabricator syntheses of the same molecules and the industrial biochemistry pack | `gleba-biochemistry`, `gleba-biochemistry-1.args`, `organic-chemistry-biomolecules.args` |
| [Gleba strains](PLANET_GLEBA.md#strains) | Strain Isolation, after Biochemistry 1, enriches sulfur oxidizers, iron reducers, sulfate reducers, purple phototrophs and methanogens from wild culture and propagates them. They give richer goop, an oxygen sink, iron oxide, hydrogen sulfide from gypsum, goop from light, methane and a strain-panel microbiology pack. Enrichment and propagation give strains and overgrowth strain by chance. Propagated strain keeps its parent's age, so a line without fresh enrichment spoils into overgrowth strain, which grows and infects living cultures in chests and on belts until a furnace sterilizes it. Strain Selection screens the sulfur oxidizer for a selected grade that drifts back by chance and whose chemosynthesis feeds tier 2 and 3 bioreactors with goop to spare | `gleba-strain-isolation`, `gleba-strain-selection`, `gleba-strain-isolation.args`, `gleba-strain-selection.args`, `gleba-selected-goop-batch-2.args`, `gleba-selected-goop-batch-3.args`, `gleba-selected-goop-line-2.args`, `gleba-selected-goop-line-3.args` |
| [Gleba biology](PLANET_GLEBA.md#research) | Biology 1, researched in the biology lab with biochemistry and microbiology packs after Biochemistry 1 and Nanotechnology 1, sequences Gleba wild culture into the bacteria genome without physics packs and engineers bacteria from it, wild culture and protocells in nutrient nanofabricators. Biology 2, after Biology 1 and the strain research, breeds cyanobacteria, protists and algae from the native strains by chance, founds them from genomes and progenitors, propagates and screens them for selected grades with their own uses, makes algae dormant and harvests it; Nauvis grows the same organisms in open cultivation from imported progenitors. Botany 1, after Biology 2, breeds grass from algae on sand with the same roles, harvests it for cellulose and makes the botany pack from both; seed harvesting and seeded cultivation open at Biochemistry 3. Zoology 1, after Biology 2, breeds worms from protists on domesticated culture, harvests them for amino acids and makes the nematology pack from both; worm disposal and seeded worms open at Biochemistry 4. Botany 2, after Botany 1 and Physics, breeds trees from grass on stone, harvests them for wood and chips and makes the dendrology pack from both; wood milling, seed harvesting, composting, seeded trees and tree propagation on worm-worked soil open at Biochemistry 5. Organism stock, spores, seeds, eggs, genomes and progenitors spoil, boxed or not. Cellulose, bacteria propagation and spore harvesting open at Biochemistry 2 | `gleba-biology`, `gleba-biology-2`, `gleba-botany-1`, `gleba-zoology-1`, `gleba-botany-2`, `gleba-worked-soil`, `gleba-biology-1.args`, `gleba-biology-2.args`, `gleba-botany-1.args`, `gleba-zoology-1.args`, `gleba-botany-2.args`, `nauvis-open-cultivation.args`, `nauvis-biochemistry-2.args`, `nauvis-botany-1.args`, `nauvis-biochemistry-3.args`, `nauvis-zoology-1.args`, `nauvis-biochemistry-4.args`, `nauvis-botany-2.args`, `nauvis-biochemistry-5.args`, `gleba-worked-soil.args`, `check_life_root.py`, `check_biology_research.py`, `check_gleba_breeding.py` |
| [Gleba ordinary science](PLANET_GLEBA.md#ordinary-science-on-gleba) | Gleba makes geology and climatology packs at Biogeochemistry from local rock fractions and separated air, without electricity. Mechanical packs use the ordinary recipe with silica motors from Nutrient Technology, electrical packs the ordinary recipe from bioleached aluminum at Biogeochemistry, and chemical packs the ordinary recipe at Experimental Chemistry. Bulk Biogeochemistry, after Mass Production 7, adds boxed geology and climatology assays from boxed local materials; the ordinary boxed packs cover the rest | `gleba-basic-packs`, `gleba-mechanical-pack.args`, `gleba-aluminum.args`, `gleba-basic-packs.args`, `gleba-chemical-pack.args`, `gleba-boxed-packs.args` |
| [Gleba salt, chlorine and alkali](PLANET_GLEBA.md#salt-chlorine-and-alkali) | Leach residue washing gives salt and natron; salt cake, hydrochloric stripping and the Deacon process give chlorine; causticization of the natron gives sodium hydroxide, and a nutrient medium furnace burns the limestone back to lime. The chemistry is common: Sodium Processing, Sulfur Processing 2 and Alkali Processing unlock it on every planet, and Gleba runs it in its modes without electricity. On Gleba, Biogeochemistry also unlocks the washing, salt cake and stripping, and Alkali Processing precedes Nutrient Technology. Carbothermic sodium runs in nutrient medium furnaces as well as Vulcanus radiators. Bulk Alkali Processing adds boxed causticization and boxed carbothermic sodium | `gleba-chemistry`, `gleba-physics`, `vulcanus-boxed-carbothermic-sodium`, `gleba-chlor-alkali.args`, `bulk-alkali-processing.args`, `gleba-bulk-alkali-processing.args`, `gleba-boxed-sodium.args`, `vulcanus-boxed-carbothermic-sodium.args`, `gleba-leach-residue-washing.args`, `chlorine-recovery-closure.args` |
| [Gleba physics](PLANET_GLEBA.md#from-local-labs-to-space-logistics) | From research before Physics, Gleba builds its industry in Gleba modes without electricity and makes physics packs by the ordinary machine experiment in a nutrient large assembler. Stirling engines, substations and drone launchers are made for it but not placed. Every industrial checkpoint between Nutrient Technology and Physics has a local action. A building counts toward a checkpoint in each operating mode; the Stirling engine checkpoint counts made engines on every planet, and hydrogen sulfide counts for subsurface fluid extraction. Rocket fuel and carbon composite use their ordinary recipes, and rocket fuel burned in locally built cars meets the fuel checkpoint before Rocket Science 2. At Rocket Science 2 the silo, rocket stage and cargo landing pad are made locally, and the silo builds and launches rockets in its nutrient mode | `gleba-physics`, `gleba-rocket-fuel`, `gleba-rocket-silo`, `checkpoint-multisurface`, `gleba-physics-production.args`, `gleba-rocket-science.args`, `gleba-rocket-silo.args`, `gleba-checkpoint-boundary.json` |
| [Bioreactors](PLANET_GLEBA.md#machine-modes) | Chemical plants, hydro plants and flotation cells have goop-burning bioreactor modes with tier productivity on every surface; on Gleba the bioreactor replaces their nutrient mode. Nutrient Technology unlocks tier 1, single-cell protein on Nauvis and digestate dissolution; Hydrocarbon Protein unlocks goop on Fulgora; Bioreactor Engineering 2 and 3 unlock the higher tiers. Neither goop route yields more fuel value than its machines spend | `bioreactor-modes`, `gleba-surface-and-modes`, `gleba-cultivation`, `variant-upgrades`, `bioreactor-goop-nauvis.args`, `bioreactor-goop-fulgora.args`, `bioreactor-digestate.args` |
| Automated validation | Scenario runner supports selection, parallel workers, per-test timing, wall time, and tick ceilings; prerequisite checker consumes resolved prototypes | Full automated suite |
| Release lineage | Version `0.0.1` starts a new-game-only lineage; upstream Nullius saves are rejected before configuration mutation | Save-lineage scenario and packaged release gate |

## Release identity

| Field | Value |
|---|---|
| Initial version | `0.0.1` |
| Tagged release | `0.0.7` |
| Local science coverage | Vulcanus and Fulgora production through physics science |
| Upstream Nullius saves | Unsupported; rejected on configuration change |
| Save upgrades | The release includes migrations for upstream progression, radio astronomy, uranium enrichment, reactors, and antimatter traps. The [changelog](../nullius-star/changelog.txt) lists the effects on players. |

## Active hardening work

| Required result | Status |
|---|---|
| Vulcanus surface properties and map-generation fields are accepted and exercised by Factorio | Complete |
| Shared probe access, late join, reconnect, exact-body respawn, and save/load pass with real clients | Complete |
| Pneumatic heat ownership cannot leave duplicate or orphan hidden interfaces | Complete |
| Selected upstream changes from the October 2026 review pass integration checks | Complete |
| Version, changelog, and save-migration policy are coherent | Complete |
| Required dependencies and supported optional mods have a tested matrix | Open |
| The release tool validates the package from a clean checkout | Complete |
| The runner orchestrates real multiplayer scenario tests | Complete |
| The harness compares the supported Factorio build with a candidate build | Open |
| Vulcanus campaign timing | Open. Measure the research unlocks and the first 125 physics packs on a fixed map. Start with finite wreck stock. The factory must build its expansion machines and supply its own materials and heat. |

## Planned content boundary

| Area | Status | Design source |
|---|---|---|
| Vulcanus beyond tier-3 thermal industry | Design only | Vulcanus design |
| Gleba | Implemented through Rocket Science 2, Strain Selection, Biology 2, Botany 1, Zoology 1 and Botany 2 | [Gleba design](PLANET_GLEBA.md) |
| Aquilo | Design only | Space Age brainstorm |
| Rogue, raids, and final objective | Design only | Space Age brainstorm |
| Maintenance mechanic | Design only | Maintenance brainstorm |
