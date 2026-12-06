# Gleba validation

## Cultivation from the probe wreck

The `gleba-cultivation` scenario uses one hand isolation, the wreck equipment and the two landing patches. The android keeps mining mat samples by hand; a nutrient miner and nutrient inserter feed ferric rock into the nutrient crusher. Each machine runs when its inputs are ready, and machines supply all later fuel and materials. Leach residue roasts into `nullius-silica`, which casts standard `nullius-glass` in the nutrient foundry. The android handcrafts `Small Assembler 1` by its ordinary recipe from a wreck inserter, a wreck belt and local iron parts, switches it to nutrient mode, and reproduces a silica motor and four replacement inserters. On Factorio 2.1.24 the first biochemistry pack reached Lab 1 at tick 6,075. Wild Strain Cultivation finished at tick 19,980. The new biology lab accepted a local microbiology pack at tick 27,000. The run fixed goop from rock in 17 batches, recycled digestate in 5 batches and ended with less than one recycling batch of digestate. The scenario deadline is 30,000.

`planet-tips`, Factorio 2.1.25 (120 assertions): the Gleba category is created by Nullius*, its title tip shows the planet and opens with Nutrient Technology, each later tip opens when the one before is read, and every icon tag names a prototype.

## Biology tree before the Gleba redesign

The counts below refer to the tree before Gleba cultivation. The release check compares
the new graph with the resolved tree from the parent release.

| Direction | Count | Technologies |
|---|---:|---|
| Biology technologies with main-tree prerequisites | 34 | Biochemistry 1-5, 7, 8; Biology 1-2; Botany 1-2; Ecology 1-6; Evolution 1-7; Zoology 1-3; Carbon Sequestration 4; Locomotion 5; Nitrogen Chemistry 3; Personal Transportation 5; Weaving 3; Wildlife Management 2; Woodworking |
| Main-tree technologies requiring biology | 8 | Artificial Intelligence 2, Battery Storage 5, Cybernetics 7, Genetic Archive 1 and 2, Rocket Science 3, Solar Power 4, Uranium Processing |

36 technologies cost biology packs, and every one costs only biology packs.
Biochemistry 1 costs ordinary packs and unlocks the biochemistry pack and the
biology lab.

## Research checks

Compare the implemented graph with the parent release using fresh resolved
prototypes. List the direct crossings above and their inherited prerequisites.
For every moved technology, record each retained ingredient or machine gate
and each removed edge. Reject undeclared changes to dependent research.
Check each pack, its usable lab, and each new recipe at its owning research
with `--require-no-additional-technologies`. Check bulk recipes along with
loose recipes. Run deployment and seawater applications on their named surfaces.

Extend the research-pacing comparison to the probe, Wild Strain Cultivation,
Biochemistry 1, both fork tips, Zoology 3 and Orbital Construction. Compare
total packs by type and lab time. In the campaign, measure time from transfer
to the first microbiology research, then time to chemical science and the first
cargo delivery. On the early-biology test route, complete Biochemistry 1 before Experimental
Chemistry with the wreck equipment and ongoing local production.

## Probabilistic results

The prerequisite analyzer credits a result with positive probability to a closure, and exact quantity manifests reject it. Every line's stock comes only by chance, so strain closures rely on that credit. An expected contract declares `--expected` on a marginal manifest and prices each product at its mean yield; `--line` prices a self-propagating line at its net growth from a seed the route closes once.

## Fuel inventory checks

`gleba-fuel-spoilage`, Factorio 2.1.24:

| Case | Result |
|---|---|
| Goop spoils in the fuel slot of an idle nutrient lab | The digestate moves to the burnt-result slot; the fuel slot accepts fresh goop |
| Goop spoils while the burnt-result slot is full | The digestate stays in the fuel slot, which then refuses goop |
| A nutrient inserter picks up from the blocked lab without electricity | It removes the fuel-slot digestate first, then continues with the burnt-result slot; the fuel slot accepts goop again |
| Wild culture spoils | It becomes culture sludge; sludge digestion and digestate recycling return it to goop |

## Surface conditions and nutrient modes

`gleba-surface-and-modes`, Factorio 2.1.25 (283 assertions, tick 900):

| Check | Result |
|---|---|
| Forbidden Gleba entities | Solar panels, wind turbines, grid batteries, supercapacitors, Stirling engines, steam turbines, seawater intakes, water wells, and normal logistic robots fail `nullius-hydrogen-sulfide <= 0`; they and pneumatic machines, which require `nullius-ambient-temperature >= 100`, fail placement on `nullius-gleba` |
| Forbidden Gleba voids | `nullius-void-oxygen`, `nullius-void-compressed-oxygen`, and `nullius-void-sulfur-dioxide` fail on `nullius-gleba` and pass on `nauvis`. Nutrient chimneys on Gleba vent `nullius-gleba-air` and `nullius-hydrogen-sulfide` and leave the same amount of oxygen untouched |
| Gleba air | A nutrient air filter runs `nullius-gleba-air` and makes no `nullius-air`; nutrient air filters cannot be placed on Nauvis. Blueprinted nutrient distilleries on Gleba keep `nullius-gleba-air-separation` and `nullius-gleba-air-separation-2` and make nitrogen and hydrogen sulfide; only the second makes residual gas, which nutrient chimneys vent, and it stays locked until Gleba Argon. The same blueprints built on Nauvis have no recipe. `nullius-hydrogen-sulfide` has no barrel |
| Digestate dissolution | A blueprinted hydro plant bioreactor on Gleba has no `nullius-digestate-dissolution`; the same blueprint as an ordinary hydro plant on Nauvis keeps it. Without the condition the Gleba ghost keeps the recipe and the scenario fails |
| Biochemistry pack from biomolecules | A blueprinted bioreactor chemical plant on Gleba keeps `nullius-biochemistry-pack-2`; the same blueprint as an ordinary chemical plant on Nauvis drops it. Without the condition the Nauvis ghost keeps the recipe and the scenario fails |
| Robotics checkpoint | A nutrient small assembler on Gleba makes one `nullius-gleba-robot-frame`; the robotics checkpoint's frame requirement reads one sixth. Without the Gleba frame it reads zero and the scenario fails |
| Hand crafts | A character on Gleba finishes `nullius-isolate-wild-culture` and `nullius-gleba-motor-1`; a character on Nauvis with the same ingredients makes neither |
| Ordinary biology | `nullius-biochemistry-pack` and `nullius-algae` keep no surface conditions |
| Locked blueprint downgrade | Placing a `-nutrient` ghost on Gleba before `Nutrient Technology` reverts to the ordinary entity |
| Mode transitions | The `Ctrl+R` transition, called through the test-support hook, switches inserters, assemblers, hydro plants, pumps, boxers, labs, and biology labs into and out of `-nutrient` mode while preserving health, never creating electric energy, and spilling fuel on leave onto the ground, never onto an adjacent belt; every `-nutrient` and `-bioreactor` entity is hidden in Factoriopedia |
| Mode switching | `mode-switch`: blueprint ghosts of a bioreactor chemical plant and a nutrient crusher with Gleba-only recipes switch to ordinary ghosts without the recipe, an ordinary crusher ghost keeps its recipe in nutrient mode, and air filters switching between ordinary and nutrient mode keep only their fixed recipe and none of the other air. A nutrient crusher ghost with a Gleba-only recipe built on Nauvis reverts without it. With Pneumatic Technology a crusher on Gleba cycles ordinary, nutrient, thermal and back. A pump, a pump ghost, an inserter ghost and an inserter keep their wires and ghost tags; the pump keeps its filter and circuit settings and its build count moves to the nutrient pump; Grid Battery 3 in supercapacitor mode counts for its checkpoint |
| Upgrade chains | `variant_upgrades.apply("-nutrient")` keeps `next_upgrade` in nutrient mode across inserters, assemblers, crushers, chemical plants, furnaces, foundries, labs, and pumps |

`tests/progression/gleba-kit.args` closes every starter machine (Lab 1, small miner 1, crusher 1, flotation cell 1, chemical plant 1, small furnace 1, foundry 1, inserters, belts, iron chests and pipes) with Small Assembler 1, hydro plant 1, seawater intake 1, distillery 1, pump 1, motor 1 and decider combinators at Biogeochemistry on the Gleba boundary without electricity. Decider combinators and Lab 1 use their ordinary recipes: polysilicon from hydrogen chloride stripped from salt cake, and aluminum wire and sheet from bioleached aluminum hydroxide. In `gleba-kit` (141 assertions, tick 7,920) Gleba bioreactors make seven silica filters, six culture plastic and one culture rubber, nutrient crushers screen sand, and a nutrient assembler makes ordinary decider combinators from declared polysilicon and aluminum wire; the android hand-crafts the ordinary iron chest, Lab 1, chemical plant 1, two distilleries, two seawater intakes, hydro plant 1 and flotation cell 1 from them and declared local parts, and each machine enters its Gleba mode.

Factorio 2.1.24 applies recipe surface conditions only when a recipe is chosen:

| Path | Result |
|---|---|
| Hand crafting, furnace selection, blueprint ghost built on a forbidden surface | The recipe does not run, or the built machine has none |
| Machine fixed recipe | Runs: a nutrient air filter fixed to `nullius-air` finished 3 cycles on Gleba with the recipe limited to `nullius-hydrogen-sulfide <= 0` |
| Script `set_recipe` | Runs: an ordinary distillery on Nauvis finished 2 cycles of `nullius-gleba-air-separation` |

The nutrient filter's fixed recipe therefore selects Gleba air, and the scenario gives distilleries their recipe through blueprint ghosts.

## Robots

[Gleba robot design](../PLANET_GLEBA.md#robots), Factorio 2.1.25.

`gleba-robots` (262 assertions, tick 12,000) on Gleba with Gleba Robotics and a robot speed
bonus of 4: 100 Gleba logistic and 20 Gleba construction robots in Hangar 2s built through the
build event move 2,000 iron plates between a supply chest and a demand chest, which the test
empties back into the supply every 60 ticks.

| Check | Result |
|---|---|
| Hangar mode | Every Hangar 2 built on Gleba becomes `nullius-hangar-2-gleba` without electricity; a Gleba-mode Hangar 1 built on Nauvis becomes `nullius-hangar-1` |
| Ghost | Construction robots build a Hangar 2 ghost from the ordinary item as a Gleba hangar; its red wire and robot statistics setting survive |
| Mode switch | The construction-mode switch on a Gleba hangar with 20 docked robots makes `nullius-hangar-construction-2-gleba` and keeps the robots |
| Mining | A mined Gleba hangar returns one Hangar 2 item |
| Failures | 22 robots lost against 22.3 expected from the busy robot counts; the network holds exactly the others |
| Idle robots | 20 docked robots in a separate network never fail |
| Cargo | Failed robots drop 12 piles; construction robots return all 12; each pile left is marked for deconstruction; 2,000 of 2,000 plates are accounted for |
| Batteries | Every flying robot keeps its full charge |
| Mutations | Twice the hazard: 39 lost against 19.9 expected. No cargo spill: 1,984 of 2,000 plates and no pile returned. Both fail |

`gleba-robot-platform-request` (14 assertions, tick 7,020) on Gleba without electricity: a
platform above Gleba requests 10 Gleba rock and 1 Gleba logistic robot. Ten Gleba logistic
robots in a Gleba hangar load the nutrient silo; it launches without a script launch call and
the hub receives exactly 10 rock. The robot request stays open and no robot leaves storage.
With the robot items at their computed weight the hub receives a robot and the test fails.

`gleba-surface-and-modes` checks that chargers 1 and 4, relays 1 and 4 and construction relay 2
cannot be placed on Gleba while Hangar 1 can, that the bladder, frame and robot recipes are
allowed on Gleba and refused on Nauvis, and that a character hand-crafts the Gleba robot frame
on Gleba but not on Nauvis. Without the charger and relay surface condition it fails.

| Contract | Result |
|---|---|
| `gleba-robotics.args` | Both Gleba robots and Hangar 1 close on the Gleba boundary at Gleba Robotics with no further research; at Biogeochemistry the contract requires Gleba Robotics, Robotics 1 and its closure |

`experiment-rocket-cargo-weights` checks that the bladder, the frame and both robots weigh more than a rocket lifts. No Gleba robot item has a boxed form.

One-off probes, not checked in:

| Probe | Result |
|---|---|
| Roboport with a fluid energy source | Load error: `This prototype can only use electric or void energy source types.` |
| Roboport with robot slots and no charging points | Load error: `roboports that have robot inventory slots must also have charging slots.` |
| Construction robot limited to `nullius-hydrogen-sulfide <= 0`, in a powered personal roboport on Gleba | `can_place_entity` is false, yet the roboport deploys it, it builds a ghost and docks back |
| Robot killed by `die()` while loaded | The cargo is destroyed; nothing reaches the ground |
| Robot with `destroy_action` creating another robot | The new robot joins the network with a full battery and docks normally |
| Robot with `max_payload_size = 0` | Takes delivery jobs, carries nothing and never returns; cargo research makes it deliver |
| Docking | A robot docked at 38% charge relaunches at 100%; a flight resets the item's spoil progress |
| Robot placed in flight with open jobs | Picks up for the job without visiting a roboport first |
| Inserter at a roboport and a new request in the same tick | A waiting inserter takes the robot; a newly placed one loses to the dispatch |
| Player travel to space | Engine locale `cant-travel-with-items`: main, trash and ammo slots must be empty |
| `spill_item_stack` with a deconstruction force | Copies the stack without clearing the source. A culture keeps 50% and robot cargo 25% spoilage, a chest keeps 0.4 health, a blueprint keeps its label and entity; 5 plates with `drop_full_stack` form one pile. Every pile is marked for deconstruction and construction robots return it |
| Spill over water | The default search moves a pile from the middle of a 21-tile lake 15 tiles to the shore, and from 60 tiles out about 100 tiles to the nearest land, out of the network; disabling the start-position fallback changes nothing. With `max_radius = 2` the pile stays on deep water at the spill point and construction robots return it |
| Robot picks up a pile | Raises neither `on_robot_mined_entity` nor `on_robot_mined` |

### Cost and attrition rate

`tests/progression/planner/gleba-robot-cost.json` prices one item on the Gleba boundary at
Physics with Robotics 1, Logistic Robot 1, Construction Robot 1 and Gleba Robotics. A
bioreactor grows the gas bladder from 1 rubber, 2 plastic, 1 wild culture and 20 hydrogen
without productivity; the frame takes 1 bladder, 1 capacitor and 1 constant combinator; the
logistic robot takes 1 frame and 1 decider combinator; the construction robot also takes 1
fabrication tool 1.

| Item | Gleba rock | Mat samples | Goop burned | Machine seconds |
|---|---:|---:|---:|---:|
| Logistic robot 1 | 62.7 | 52.3 | 83.4 | 1,499 |
| Construction robot 1 | 80.8 | 70.1 | 99.1 | 2,085 |
| Robot frame 1 | 54.2 | 45.6 | 71.0 | 1,327 |
| Gas bladder | 4.3 | 5.1 | 2.2 | 119 |
| Gleba robot frame | 10.6 | 10.8 | 10.7 | 285 |
| Gleba logistic robot | 13.7 | 13.2 | 16.0 | 351 |
| Gleba construction robot | 13.0 | 13.5 | 15.8 | 338 |

The Gleba logistic robot costs 22% of logistic robot 1 in rock and 19% in goop; the Gleba
construction robot costs 16% of construction robot 1 in rock and goop. The ordinary frame's open
turbine alone costs 31.2 rock. A sensor 1 in place of the constant combinator would raise the
Gleba frame from 10.6 to 15.0 rock.

Space Exploration's robot attrition gives a loaded robot with one item a failure chance per
tile of 1.5e-6 times the zone rate: 1 on Nauvis, about 10.5 on planets without enemies. Its
harshest planets lose one robot per about 64,000 tiles.

Assumptions: Gleba robots fly at three quarters of tier 1 speed, 150 tiles per busy minute
for logistic and 312 for construction robots; a delivery flies 50 tiles; a robot-heavy factory
moves 1,000 items per minute. `industry-gleba.json` gives the reference intake: 2,078 rock per
minute for 60 of each of the seven local packs per minute.

| Hazard per tile | Tiles between failures | Busy minutes, logistic / construction | 20 busy logistic: lost per hour | 50 busy logistic: lost per minute | Rock per delivered item | 1,000 items/min: rock per minute | Share of factory rock |
|---|---:|---:|---:|---:|---:|---:|---:|
| 1.5e-5 | 66,667 | 444 / 213 | 2.7 | 0.11 | 0.010 | 10 | 0.5% |
| 5e-5 | 20,000 | 133 / 64 | 9.0 | 0.38 | 0.034 | 34 | 1.6% |
| **1e-4** | **10,000** | **67 / 32** | **18.0** | **0.75** | **0.068** | **68** | **3.3%** |
| 3e-4 | 3,333 | 22 / 11 | 54.0 | 2.25 | 0.205 | 206 | 9.9% |

The design rate is 1e-4 per tile. An early network loses a robot every few minutes, so the
upkeep is visible from the first hangar, while a robot-heavy factory spends a thirtieth of its
rock on replacements. Delivering a capacitor costs 0.068 rock of robots against its own 3.3.

## Gleba chemistry

`gleba-chemistry`, Factorio 2.1.25 (181 assertions, tick 21,302): every Biogeochemistry recipe, including leach residue washing, salt cake and hydrochloric stripping, stays locked at Nutrient Technology and its prerequisites. A nutrient Lab 1 on Gleba spends exactly the research's biochemistry packs and finishes Biogeochemistry at tick 12,002, which unlocks every listed recipe; Sulfur Processing 2 and Bulk Alkali Processing are completed only afterwards, for the Deacon process and boxed causticization. Then, on Gleba without electricity, one batch each of sulfidation, acid liquor, hydrogen sulfide splitting, sulfur oxidation, neutralization, gypsum decomposition, sulfur dioxide reduction, nitrogen fixation, aluminum bioleaching and digestate pyrolysis in chemical plant and flotation cell bioreactors, iron sulfide reduction in a nutrient furnace, and steel from local oxygen in a nutrient foundry each finish with their exact outputs. So do leach residue washing, causticization and boxed causticization in hydro plant bioreactors, salt cake and the Deacon process in chemical plant bioreactors, hydrochloric stripping in a nutrient distillery, and lime burning in a nutrient medium furnace.

| Contract | Result |
|---|---|
| `gleba-chemistry.args` | With hydrogen sulfide from a nutrient air filter and distillery, water, iron sulfide, acid liquor, carbon dioxide, gypsum, oxygen, sulfur dioxide, lime, graphite and steel ingot close at Biogeochemistry on the Gleba boundary without electricity |
| `gleba-chemistry-sinks.args` | Sulfur dioxide reduction and iron sulfide reduction close at Biogeochemistry on the Gleba boundary without electricity |
| `gleba-hydrogen-sulfide-machines.args` | Air filter 1 and distillery 1 close at Biogeochemistry on the Gleba boundary without electricity, water or hydrogen sulfide, from silica filters made with digestate graphite and carbon dioxide |
| `gleba-sulfur.args` | Hydrogen and sulfur from hydrogen sulfide splitting, and sulfuric acid from sulfur oxidation, close at Biogeochemistry on the Gleba boundary without electricity |
| `gleba-chlor-alkali.args` | Chlorine and sodium hydroxide, and lime burning from the causticization limestone, close on the Gleba boundary at Biogeochemistry and Sulfur Processing 2 without electricity; Alkali Processing and Limestone Processing 1 precede Nutrient Technology |
| `gleba-leach-residue-washing.args` | Leach residue washing closes at Biogeochemistry on the Gleba boundary without electricity |
| `chlorine-recovery-closure.args` | Hydrochloric stripping and the Deacon process close at Sulfur Processing 2 on the Nauvis boundary |
| `bulk-alkali-processing.args` | Boxed sodium hydroxide from boxed causticization closes at Bulk Alkali Processing on the Nauvis boundary; at Alkali Processing or Mass Production 5 alone it fails |
| `gleba-bulk-alkali-processing.args` | Boxed causticization from boxed natron and gypsum lime closes on the Gleba boundary at Biogeochemistry and Bulk Alkali Processing without electricity |
| `gleba-boxed-sodium.args` | Boxed carbothermic sodium closes on the Gleba boundary; see [Physics](#physics) |

Hydrochloric acid absorption in a bioreactor gained its tier 1 productivity, and stripping returned the gas and water, so the pair made hydrochloric acid, hydrogen chloride and water from nothing. A Gleba fish line plan ran 2,830 distilleries and 1,199 chemical plants on that loop. Absorption, stripping, both carbon monoxide shifts, both pressure shifts and Vulcanus cracking now admit no productivity; `check_research_tree.py` fails on any visible recipe pair that undoes each other where either admits productivity.

## Ordinary science

`gleba-basic-packs`, Factorio 2.1.25 (75 assertions, tick 5,002): Biogeochemistry opens the geology and climatology assays while the chemical pack stays locked until Experimental Chemistry. The boxed assays stay locked at Mass Production 7 alone and open with Bulk Biogeochemistry. On Gleba without electricity, one batch each finishes with exactly one pack: geology in a nutrient crusher, climatology in a hydro plant bioreactor, the ordinary mechanical and electrical packs in nutrient small assemblers, and the ordinary chemical pack in a chemical plant bioreactor. Each boxed assay makes one box of packs in the same machines. A nutrient Lab 1 spends one pack of each of the five on exactly one Metallurgy 3 unit.

| Contract | Result |
|---|---|
| `gleba-mechanical-pack.args` | The ordinary mechanical pack closes from silica motors at Nutrient Technology on the Gleba boundary without electricity |
| `gleba-aluminum.args` | Bioleached aluminum hydroxide, alumina, aluminum ingot, sheet and wire, capacitors and insulated wire close at Biogeochemistry on the Gleba boundary without electricity |
| `gleba-basic-packs.args` | Geology and climatology packs, the ordinary electrical pack and ammonia close at Biogeochemistry on the Gleba boundary without electricity |
| `gleba-chemical-pack.args` | The ordinary chemical pack closes at Biogeochemistry and Experimental Chemistry on the Gleba boundary without electricity, with causticized sodium hydroxide, barrelled fixed ammonia, concrete and lubricant; at Biogeochemistry alone it fails on Experimental Chemistry and its closure |
| `gleba-boxed-packs.args` | Boxed geology and climatology assays and the ordinary boxed mechanical, electrical and chemical packs close at Bulk Biogeochemistry on the Gleba boundary without electricity, from local materials packaged in a nutrient boxer |

Bioleaching makes 2 aluminum hydroxide from 6 leach residue, 2 goop and 1 wild culture. Before digestate dissolution was limited to other planets, digestate dissolved into sludge on Gleba and Primitive Filtration turned 5 digestate into 3 crushed bauxite plus stone, limestone, iron ore, sand and gypsum. Bauxite flotation made that 2.25 aluminum hydroxide from fuel waste and caustic, so it was cheaper than bioleaching.

The boxed contract declares the boxer and medium assembler available. On the Gleba boundary at Bulk Biogeochemistry neither closes without electricity: the boxer needs bulk inserters, whose bearings need ceramic powder from a medium furnace 2, and Small Assembler 2, whose fabrication tool needs capacitors. `gleba-physics-production.args` closes both at Physics; see [Physics](#physics).

## Physics

`gleba-physics`, Factorio 2.1.25 (58 assertions, tick 16,200): on Gleba without electricity, a nutrient Medium Furnace 1 runs one loose carbothermic sodium batch, making 2 sodium and 90 carbon monoxide, and a nutrient Large Furnace 1 runs one boxed batch, making 4 boxes of sodium and 900 carbon monoxide. Ten Lab 2s switched to their nutrient mode move their build count to `nullius-lab-2-nutrient`; the Lab 2 checkpoint counts the ten labs, and polling completes it within 2,600 ticks. Physics then opens the ordinary machine experiment: one batch in a nutrient Large Assembler 1 makes 25 boxes of physics packs. Each batch burns goop computed from the machine's power and the recipe time.

`vulcanus-boxed-carbothermic-sodium`, Factorio 2.1.25 (8 assertions, tick 12,200): a high-temperature radiator held at 500 degrees by a heat interface runs one boxed batch, making 4 boxes of sodium and 900 carbon monoxide.

`checkpoint-multisurface`, Factorio 2.1.25 (83 assertions): hydrogen sulfide made on Gleba counts at weight 1 for subsurface fluid extraction and combines with Fulgora slurry; its consumption does not count. The Stirling engine checkpoint ignores 20 placed engines and completes from 20 engines made on Gleba.

| Contract | Result |
|---|---|
| `gleba-physics-production.args` | 25 physics packs, 20 Stirling Engine 2s, 11 Lab 2s, Nanofabricator 1, Combustion Chamber 3, Substation 2, Drone Launcher 1, 15 missiles, Large Assembler 1, the boxer and Small Assembler 2 close in 237 steps on the Gleba boundary at Physics without electricity. Sodium comes from carbothermic reduction in a nutrient Medium Furnace 2 and oxygen from gypsum decomposition. Without Physics the contract requires Physics and its closure |
| `gleba-boxed-sodium.args` | Boxed carbothermic sodium closes at Biogeochemistry and Bulk Alkali Processing in a nutrient Large Furnace 1 on the Gleba boundary without electricity; without Bulk Alkali Processing it requires that research, Mass Production 5 and their closure |
| `vulcanus-boxed-carbothermic-sodium.args` | Boxed carbothermic sodium closes at Bulk Alkali Processing in a high-temperature radiator without electricity; at Sodium Processing alone it fails |
| `nauvis-carbothermic-sodium.args` | Carbothermic sodium and Medium Furnace 1 close at Sodium Processing on the Nauvis boundary |
| `nauvis-boxed-carbothermic-sodium.args` | Boxed carbothermic sodium and Large Furnace 1 close at Bulk Alkali Processing on the Nauvis boundary |

The checkpoint audit runs the `checkpoint-contracts` export against the Gleba boundary:

```bash
python tools/run_factorio_tests.py --result-json /tmp/checkpoints.json checkpoint-contracts
python tools/audit_factorio_checkpoints.py --config tests/progression/gleba-checkpoint-boundary.json \
  --contracts /tmp/checkpoints.json --output /tmp/gleba-checkpoints.json --list
```

| Result | Count |
|---|---|
| Checkpoints researched before landing, through Nutrient Technology | 25 |
| Checkpoints reachable on Gleba through Orbital Construction | 37 |
| Blocked checkpoints | 0 |
| Orbital Construction research | Reachable |

Executors run on burner or void energy; a burner runs once a fuel it accepts is made. Mat samples are hand-mined; Gleba rock is mined by the nutrient Small Miner 1 once goop exists. Lab 2 and Chemical Plant 2 count by placement, Stirling engines by production, subsurface fluid extraction by Gleba air separation, and robot checkpoints by made Gleba robots and placed Gleba hangars, since chargers and relays cannot stand on Gleba. A machine with a fixed recipe runs only that recipe, so nutrient air filters make no ordinary air: argon comes from residual gas of the second Gleba air separation, Car 1 and Truck 1 take nitrogen, and the rocket fuel burns in cars. The audit proves an action route for each checkpoint; it does not measure quantities, goop supply or elapsed time.

## Rocket fuel

`gleba-rocket-fuel`, Factorio 2.1.25 (27 assertions, tick 2,600): at Rocket Science 1 and Composites 2 the loose and boxed rocket fuel and carbon composite recipes are open. Five driven Car 1s on Gleba, each fuelled with one rocket fuel, start burning it on the next tick; Gleba statistics count five consumed, the rocket fuel checkpoint counts them, and polling completes it. Rocket Science 2 then has every prerequisite and can be researched.

| Contract | Result |
|---|---|
| `gleba-rocket-science.args` | Five rocket fuel, boxed rocket fuel, loose and boxed carbon composite and five Car 1s close in 130 steps on the Gleba boundary at Rocket Science 1 and Composites 2 without electricity; without either research the contract requires it |

`gleba-physics-production.args`, `gleba-rocket-science.args` and `gleba-rocket-silo.args` share the Gleba executors and route pins in `gleba-industry-routes.args`.

## Rocket silo

`gleba-rocket-silo`, Factorio 2.1.25 (15 assertions, tick 5,880): on Gleba without electricity, a silo switched to its nutrient mode burns goop to build one rocket from a rocket stage. While the rocket stands the mode switch is blocked. The silo launches it, and after the launch the switch back to the ordinary silo keeps the finished rocket count and automatic orbit sending and spills the remaining goop.

| Contract | Result |
|---|---|
| `gleba-rocket-silo.args` | The silo, the cargo landing pad and one rocket, built from a rocket stage in the nutrient silo, close in 250 steps on the Gleba boundary at Rocket Science 2 without electricity; at Rocket Science 1 and Composites 2 the contract requires Rocket Science 2 and the rocket fuel checkpoint |
| `gleba-orbital-equipment.args` | The space platform starter pack, foundations, cargo bay, thruster, hydrogen canisters, solar panel, boxer, chemical plant, inserter, pipe, silo, rocket, Gleba logistic robot, hangar and large storage chest, loose and boxed where boxed, close in 252 steps on the Gleba boundary at Orbital Construction, Gleba Robotics and Gleba Argon without electricity |

## Biochemistry 1

`gleba-biochemistry`, Factorio 2.1.25 (53 assertions, tick 22,802): every Biochemistry 1 recipe stays locked at Wild Strain Cultivation and Biogeochemistry. A nutrient biology lab on Gleba spends exactly the research's biochemistry and microbiology packs and finishes Biochemistry 1 at tick 21,602, which unlocks every listed recipe. Then, without electricity, one batch each of culture sugar, amino acids, fatty acids and nucleotides in flotation cell bioreactors, and the biochemistry pack from them in a chemical plant bioreactor, finish with their exact outputs.

| Contract | Result |
|---|---|
| `gleba-biochemistry-1.args` | Sugar, amino acids, fatty acids, nucleotides and the biochemistry pack from them close at Biochemistry 1 on the Gleba boundary without electricity. At Wild Strain Cultivation alone it fails on Biochemistry 1 and Biogeochemistry |
| `organic-chemistry-biomolecules.args` | The nanofabricator syntheses of sugar, amino acids, fatty acids and nucleotides, sugar boxing and unboxing, and the industrial biochemistry pack close at Organic Chemistry 6 on the Nauvis boundary. Nanotechnology 1 lacks the glycerol of Explosives 2 for sugar, amino acids and nucleotides |

Marginal manifests for 10 biochemistry packs on the Gleba boundary at Biochemistry 1, with hand-isolated wild culture:

| Route | Machine ticks | Wild culture | Gleba rock |
|---|---:|---:|---:|
| `nullius-gleba-biochemistry` assay | 22,560 | 45 | 8 |
| `nullius-biochemistry-pack-2` from culture extracts | 15,900 | 28 | 2 |

Boxed parity: biochemistry packs, microbiology packs and domesticated culture have no boxed item. Boxed sugar keeps its cellulose route; the design defers boxed Gleba recipes to later bulk research.

## Strain Isolation

`gleba-strain-isolation`, Factorio 2.1.25 (6,771 assertions, tick 9,890): at Strain Isolation every recipe it unlocks is open. Without electricity, ten batches of each enrichment run from half-spoiled wild culture and ten of each propagation from a half-spoiled strain, in flotation cell and hydro plant bioreactors. Each gives its strain at least once and only in whole product amounts, and overgrowth strain at most once per batch. Enriched strain is fresher than its inputs; propagated strain is at least as spoiled as its parent. One batch each of enriched chemosynthesis, sulfate reduction and methanogenesis in chemical plant bioreactors, aerobic sulfur oxidation, iron biomineralization and the strain microbiology pack in flotation cells, phototroph goop in a hydro plant, and sterilization in a nutrient furnace finishes with exact outputs; sterilization leaves nothing. Sterilization is the only recipe that accepts overgrowth strain. Spoiled stock:

| Holder | Start | End |
|---|---|---|
| Chest | 1 overgrowth, 1 wild culture, 3 domesticated culture, 5 iron plates | 3 overgrowth, 3 domesticated culture, 5 iron plates |
| Chest | 1 overgrowth, 3 domesticated culture | 3 overgrowth, 2 domesticated culture |
| Chest | 1 overgrowth, 1 cyanobacteria, 1 cyanobacteria progenitor, 2 algae spores | 3 overgrowth, 1 cyanobacteria progenitor, 2 algae spores |
| Chest with two slots | 100 overgrowth, 1 wild culture | 200 overgrowth, full |
| Belt | 1 overgrowth, 1 wild culture | 3 overgrowth |
| Character, car trunk | 1 overgrowth, 1 wild culture | Unchanged |
| Ground, enrichment output slot | Overgrowth | Unchanged |
| Chest | 1 sulfur oxidizer | 1 overgrowth |

With the trigger route disabled every chest and belt overgrowth row fails and the other rows pass. With line stock removed from the infection targets the cyanobacteria row fails. With fresh stock moved from enrichment to propagation, all ten age checks fail.

| Contract | Result |
|---|---|
| `gleba-strain-isolation.args` | The five strains, iron oxide, limestone, methane and the strain microbiology pack close, and every propagation, enriched chemosynthesis, aerobic sulfur oxidation, phototroph goop and sterilization batch is craftable, on the Gleba boundary at Strain Isolation without electricity. Sterilization runs in the nutrient small furnace. At Biochemistry 1 alone it requires Strain Isolation |

The strain route has no quantity manifest: strain amounts are probabilistic, and manifests reject them.

Boxed parity: strains, overgrowth strain and microbiology packs have no boxed item. Iron oxide keeps its ordinary boxed recipe.

## Strain Selection

`gleba-strain-selection`, Factorio 2.1.25 (1,045 assertions, tick 12,090): every Strain Selection recipe is locked at Strain Isolation and open after Strain Selection. Without electricity, fifty screenings of sulfur oxidizer at 40% spoilage in a tier 3 flotation cell bioreactor and ten propagations of selected sulfur oxidizer at 40% spoilage in a tier 1 one each give selected sulfur oxidizer at least once, only in whole product amounts and at least as spoiled as the parent. Dead culture, drift back to sulfur oxidizer and overgrowth stay within one product amount per batch; each case is checked as it finishes. One selected chemosynthesis on a tier 3 chemical plant bioreactor gives 30 goop and burns 24 from its fuel slot. A spoiled selected sulfur oxidizer becomes overgrowth strain, and spoiled overgrowth strain grows and infects it in a chest. With selected stock made fresh, both age checks fail; with 20 goop per batch, the burned-goop check fails.

| Contract | Result |
|---|---|
| `gleba-strain-selection.args` | Selected sulfur oxidizer by screening closes, and selected propagation and selected chemosynthesis are craftable, on the Gleba boundary at Strain Selection without electricity. At Strain Isolation alone it requires Strain Selection |
| `gleba-selected-goop-batch-2.args`, `gleba-selected-goop-batch-3.args` | Exact: with selected sulfur oxidizer declared, 3,000 goop from selected chemosynthesis on a tier 2 or tier 3 chemical plant bioreactor, with rock crushing, burns 5.83 GJ or 19.07 GJ of goop against 24.0 GJ made |
| `gleba-selected-goop-line-2.args`, `gleba-selected-goop-line-3.args` | Expected: the same goop with selected sulfur oxidizer from a selected line seeded by screening, iron sulfide by sulfidation and wild culture from a mat-sample line, every other step on tier 1 nutrient machines, burns 6.13 GJ or 19.37 GJ against 24.0 GJ |

Enriched chemosynthesis on the tier 2 bioreactor, priced like the batch contracts, burns 57.8 GJ for 24.0 GJ of goop.

Boxed parity: the selected sulfur oxidizer has no boxed item. Goop keeps its existing recipes.

## Biology 1

`gleba-biology`, Factorio 2.1.25 (53 assertions, tick 13,620): every Biology 1 recipe is locked at Biochemistry 1 and Nanotechnology 1. Three nutrient biology labs on Gleba spend exactly the research's biochemistry and microbiology packs and unlock every listed recipe. Then, without electricity, one batch each in nutrient nanofabricators sequences wild culture into the bacteria genome, makes protocells, and engineers bacteria from the genome, wild culture and protocells, with their exact outputs. With the former genome and bacteria recipes the scenario fails.

| Check | Result |
|---|---|
| `gleba-biology-1.args` | Protocells, the bacteria genome and engineered bacteria close at Biology 1 on the Gleba boundary without electricity or further research. At Biochemistry 1 or Nanotechnology 1 alone it requires the other and Biology 1 |
| `victory-equipment-closure.args` | The probe and the mission drones close at Rocket Science 3, Ecology 6 and Carbon Sequestration 4 with wild culture imported |

Boxed parity: the bacteria genome has no boxed item; protocells and bacteria are fluids.

## Biology 2

`gleba-biology-2`, Factorio 2.1.25 (12,658 assertions, tick 25,090): every Biology 2 recipe is locked at Biology 1 and Strain Selection and open after Biology 2. Without electricity, from inputs aged to 40% of their spoil time and each case checked as it finishes:

| Role | Batches | Result |
|---|---:|---|
| Bred origin of cyanobacteria, protists and algae | 100 each | Fresh stock at least once, in whole amounts; the returned parents and dead culture every batch; overgrowth within one per batch |
| Algae from selected parents | 40 | The same, with the selected parents returned |
| Propagation and selected propagation of each line | 10 each | Stock at least as spoiled as its parent; reversion and overgrowth within one per batch |
| Screening of each line | 50 each | Selected stock at least as spoiled as its parent; dead culture every batch |
| Founding of each line | 1 each | Fresh stock from an aged progenitor |
| Algae dormancy and germination | 1 each | Spores and algae at least as spoiled as their input |
| Harvests, genomes and progenitors | 1 each | Exact outputs |

Cyanobacteria, selected protists, algae, spores, genomes and progenitors held in a chest spoil into culture sludge. With bred stock not fresh, all three bred-origin age checks fail. Protist screening on goop failed the screening age check: spoiling goop freshened the screened stock. Protists now screen on digestate, and a data-stage assert rejects a spoiling screening input.

| Check | Result |
|---|---|
| `gleba-biology-2.args` | Every Biology 2 recipe except the Nauvis open cultivation is craftable on the Gleba boundary at Biology 2 without electricity or further research. At Biology 1 and Strain Selection it requires Biology 2 |
| `nauvis-open-cultivation.args` | With progenitors imported, algae, cyanobacteria and protist open cultivation close at Biology 2 on the Nauvis boundary. At Biology 1 they require Biology 2 and Strain Isolation and Selection |
| `nauvis-biochemistry-2.args` | With wild culture imported, cellulose, its boxing and composting, bacteria propagation, the algae microbiology pack, and spore harvesting and disposal close at Biochemistry 2 on the Nauvis boundary. At Biology 2 they require further industrial research |
| `check_gleba_breeding.py` | For ten expected stock of each line, including the goop every burner and bioreactor burns, the bred origin takes fewer machine seconds, less Gleba rock and fewer mat samples than genome, progenitor and founding |

The algae microbiology pack takes 200 engineered bacteria. Before Biochemistry 2, each unit comes from its own bacteria genome, which takes chemical packs, so the pack opens with bacteria propagation at Biochemistry 2. The strain panel and the culture assay make microbiology packs before it.

| Line | Bred machine seconds | Engineered machine seconds | Bred rock | Engineered rock | Bred mat samples | Engineered mat samples |
|---|---:|---:|---:|---:|---:|---:|
| Cyanobacteria | 27,014 | 72,475 | 991 | 2,196 | 840 | 2,140 |
| Protist | 23,496 | 72,517 | 882 | 2,199 | 698 | 2,142 |
| Algae | 30,554 | 109,510 | 1,260 | 3,301 | 1,126 | 3,214 |

Spore harvesting runs only in the third crusher. Before this move Biology 2 unlocked it without reaching Mineral Processing 3; the Biochemistry 2 contract now covers it.

Upgrade from 0.0.7: a force that had researched Biology 2 has the line recipes after loading, with no migration; the engine applies new unlocks of researched technology.

Boxed parity: no line stock, selected grade, genome or progenitor has a boxed item. Boxed cellulose moves with cellulose to Biochemistry 2.

## Botany 1

`gleba-botany-1`, Factorio 2.1.25 (4,214 assertions, tick 25,090): every Botany 1 recipe is locked at Biology 2 and open after Botany 1. Without electricity, from inputs aged to 40% of their spoil time and each case checked as it finishes:

| Role | Batches | Result |
|---|---:|---|
| Bred origin of grass from algae on sand | 100 | Fresh grass at least once, in whole amounts; the returned algae and dead culture every batch; overgrowth within one per batch |
| Propagation and selected propagation | 10 each | Stock at least as spoiled as its parent; reversion and overgrowth within one per batch |
| Screening | 50 | Selected grass at least as spoiled as its parent; dead culture every batch |
| Founding | 1 | Fresh grass from an aged progenitor |
| Dormancy and germination | 1 each | Seeds and grass at least as spoiled as their input |
| Harvests, botany pack, genome and progenitor | 1 each | Exact outputs |

Grass, selected grass, seeds, boxed seeds, the genome and the progenitor held in a chest spoil into culture sludge. With boxes not spoiling, the boxed seed rows fail. `gleba-biology-2` runs on the same line runner with its former assertion count.

| Check | Result |
|---|---|
| `gleba-botany-1.args` | Every Botany 1 recipe except Nauvis open cultivation is craftable on the Gleba boundary at Botany 1 without electricity or further research. At Biology 2 it requires Botany 1 |
| `nauvis-botany-1.args` | With grass progenitors imported, open grass cultivation and the botany pack close at Botany 1 on the Nauvis boundary. At Biology 2 they require Botany 1 |
| `nauvis-biochemistry-3.args` | With grass and algae progenitors imported, seed harvesting, its boxed recipe, seed unboxing and seeded grass cultivation close at Biochemistry 3. At Biochemistry 2 they require further research |
| `check_gleba_breeding.py` | Grass joins the bred-versus-engineered comparison |
| `check_life_root.py` | Holds with grass, selected grass, seeds and boxed seeds |

| Line | Bred machine seconds | Engineered machine seconds | Bred rock | Engineered rock | Bred mat samples | Engineered mat samples |
|---|---:|---:|---:|---:|---:|---:|
| Grass | 33,136 | 145,697 | 1,393 | 4,411 | 1,248 | 4,278 |

The former grass progenitor took cellulose, which on Gleba at Botany 1 comes only from grass harvest; the engineered origin dropped it so it does not need the line it founds. The former botany pack took boxed cellulose from Biochemistry 2 in an electric assembler; it now takes grass and cellulose in a bioreactor.

Upgrade from 0.0.7: a force that had researched Botany 1 has the grass line recipes after loading.

Boxed parity: grass stock and selected grass have no boxed item, so harvests have no boxed recipe. Boxed grass seed moves with seed harvesting to Biochemistry 3 and now spoils with its contents.

## Zoology 1

`gleba-zoology-1`, Factorio 2.1.25 (4,223 assertions, tick 25,090): every Zoology 1 recipe is locked at Biology 2 and open after Zoology 1. Without electricity, from inputs aged to 40% of their spoil time and each case checked as it finishes:

| Role | Batches | Result |
|---|---:|---|
| Bred origin of worms from protists on domesticated culture | 100 | Fresh worms at least once, in whole amounts; the returned protists and dead culture every batch; overgrowth within one per batch |
| Propagation and selected propagation on digestate | 10 each | Stock at least as spoiled as its parent; reversion and overgrowth within one per batch |
| Screening on digestate | 50 | Selected worms at least as spoiled as their parent; dead culture every batch |
| Founding | 1 | Fresh worms from an aged progenitor |
| Egg laying and hatching | 1 each | Eggs and worms at least as spoiled as their input |
| Harvests, nematology pack, genome and progenitor | 1 each | Exact outputs |

Worms, selected worms, eggs, the genome and the progenitor held in a chest spoil into culture sludge. With fresh eggs from egg laying, the egg laying age check fails. The line runner now names the aged parent of each bred origin instead of taking the first returned item.

| Check | Result |
|---|---|
| `gleba-zoology-1.args` | Every Zoology 1 recipe except Nauvis open cultivation is craftable on the Gleba boundary at Zoology 1 without electricity or further research. At Biology 2 it requires Zoology 1 |
| `nauvis-zoology-1.args` | With worm and algae progenitors imported, open worm cultivation and the nematology pack close at Zoology 1 on the Nauvis boundary. At Biology 2 they require Zoology 1 |
| `nauvis-biochemistry-4.args` | With worm, algae and grass progenitors imported, worm and egg disposal and seeded worm cultivation close at Biochemistry 4. At Biochemistry 3 they require further research |
| `check_gleba_breeding.py` | Worms join the bred-versus-engineered comparison |
| Nuclear research placement | Fission research still avoids Astronomy |

| Line | Bred machine seconds | Engineered machine seconds | Bred rock | Engineered rock | Bred mat samples | Engineered mat samples |
|---|---:|---:|---:|---:|---:|---:|
| Worm | 34,708 | 149,513 | 1,182 | 4,560 | 1,576 | 4,436 |

The worm genome descends from the protist genome, the line's parent, instead of the algae genome. Open worm cultivation grazed grass, which needs Botany 1; it grazes algae. The former nematology pack took a progenitor, worms and carbon dioxide in an electric assembler; it now takes worms and amino acids in a bioreactor.

Upgrade from 0.0.7: a force that had researched Zoology 1 has the worm line recipes after loading.

Boxed parity: worm stock, selected worms and eggs have no boxed item.

## Botany 2

`gleba-botany-2`, Factorio 2.1.25 (4,226 assertions, tick 25,090): every Botany 2 recipe is locked at Botany 1 and Physics and open after Botany 2. Without electricity, from inputs aged to 40% of their spoil time and each case checked as it finishes:

| Role | Batches | Result |
|---|---:|---|
| Bred origin of trees from grass on stone | 100 | Fresh trees at least once, in whole amounts; the returned grass and dead culture every batch; overgrowth within one per batch |
| Propagation and selected propagation on digestate | 10 each | Stock at least as spoiled as its parent; reversion and overgrowth within one per batch |
| Screening on stone | 50 | Selected trees at least as spoiled as their parent; dead culture every batch |
| Founding | 1 | Fresh trees from an aged progenitor |
| Dormancy and germination | 1 each | Seeds and trees at least as spoiled as their input |
| Harvests, dendrology pack, genome and progenitor | 1 each | Exact outputs |

Trees, selected trees, seeds, the genome and the progenitor held in a chest spoil into culture sludge. With fresh trees from germination, the germination age check fails.

| Check | Result |
|---|---|
| `gleba-botany-2.args` | Every Botany 2 recipe except Nauvis open cultivation is craftable on the Gleba boundary at Botany 2 without electricity or further research, including wood boxing and chip burning. At Botany 1 it requires Botany 2 and Physics |
| `nauvis-botany-2.args` | With tree progenitors imported, open tree cultivation and the dendrology pack close at Botany 2 on the Nauvis boundary. At Botany 1 they require Botany 2 and Physics |
| `nauvis-biochemistry-5.args` | With tree, worm, grass and algae progenitors imported, wood milling, wood chipping, seed harvesting, their boxed recipes, composting and seeded tree cultivation close at Biochemistry 5. At Biochemistry 4 they require Botany 2, Biochemistry 5 and their closure |
| `check_gleba_breeding.py` | Trees join the bred-versus-engineered comparison. Both tree routes take grass from the same propagated grass line; only the tree origin differs |

| Line | Bred machine seconds | Engineered machine seconds | Bred rock | Engineered rock | Bred mat samples | Engineered mat samples |
|---|---:|---:|---:|---:|---:|---:|
| Tree | 33,024 | 258,112 | 1,793 | 7,780 | 1,248 | 7,526 |

Without the grass line, the engineered tree contract took its progenitor's cellulose from grass bred at chance from algae bred at chance, and priced ten trees at 141,873,924 machine seconds. The contract now shares the bred route's grass line.

Open tree cultivation took fertilizer from Nitrogen Chemistry 3, outside the Botany 2 closure; it now takes bauxite landfill, the soil open grass cultivation uses. The former dendrology pack took a progenitor, trees and boxed wood in an electric assembler; it now takes trees and wood in a bioreactor.

Upgrade from 0.0.7: a force that had researched Botany 2 has the tree line recipes after loading.

Boxed parity: tree stock, selected trees and seeds have no boxed item, so harvests have no boxed recipe. Boxed wood, boxed chips and boxed chip burning stay at Botany 2; boxed wood milling and chipping move with the crusher recipes to Biochemistry 5.

## Worked soil

`gleba-worked-soil`, Factorio 2.1.25 (525 assertions, tick 15,090): every Biochemistry 5 recipe is locked at its prerequisites and open after it. Without electricity, ten batches of tree propagation on worked soil from one tree aged to 40% of its spoil time and one fresh worm give trees in fours, at least half as spoiled as the aged parent and fresher than it; overgrowth comes within one per batch.

| Mutation | Result |
|---|---|
| Always-fresh trees | Fails: trees only 0.16% spoiled |
| Digestate instead of worms | Fails: trees 41.5% spoiled |

| Check | Result |
|---|---|
| `gleba-worked-soil.args` | Closes on the Gleba boundary at Biochemistry 5 without electricity or further research; at Biochemistry 4 it requires Biochemistry 5, Botany 2 and their closure |
| `nauvis-biochemistry-5.args` | Also closes worked-soil propagation on Nauvis at Biochemistry 5 |
| Data stage | A propagation feed or screening input that spoils must be another line's stock |

## Zoology 2

`gleba-zoology-2`, Factorio 2.1.25 (4,383 assertions, tick 25,090): every Zoology 2 recipe is locked at Zoology 1 and Physics and open after Zoology 2. Without electricity, from inputs aged to 40% of their spoil time and each case checked as it finishes:

| Role | Batches | Result |
|---|---:|---|
| Bred origin of fish from worms on limestone | 100 | Fresh fish at least once, in whole amounts; the returned worms and dead culture every batch; overgrowth within one per batch |
| Propagation and selected propagation on fresh algae and worms | 10 each | Stock at least a third as spoiled as its parent and fresher than it; reversion and overgrowth within one per batch |
| Screening on limestone | 50 | Selected fish at least as spoiled as their parent; dead culture every batch |
| Founding | 1 | Fresh fish from an aged progenitor |
| Spawning and hatching | 1 each | Eggs and fish at least as spoiled as their input |
| Harvests, ichthyology pack, genome and progenitor | 1 each | Exact outputs |

Fish, selected fish, eggs, the genome and the progenitor held in a chest spoil into culture sludge. With digestate in place of algae and worms in the propagation feed, both propagation age checks fail: fish 41.5% spoiled.

| Check | Result |
|---|---|
| `gleba-zoology-2.args` | Every Zoology 2 recipe except Nauvis open cultivation is craftable on the Gleba boundary at Zoology 2 without electricity or further research. At Zoology 1 it requires Zoology 2 and Physics |
| `nauvis-zoology-2.args` | With fish, worm and algae progenitors imported, open fish cultivation, seeded fish and the ichthyology pack close at Zoology 2 on the Nauvis boundary. At Zoology 1 they require Zoology 2 and its closure |
| `nauvis-biochemistry-6.args` | Fish and egg disposal close at Biochemistry 6. At Biochemistry 5 they require Biochemistry 6 and its closure |
| `check_gleba_breeding.py` | Fish join the bred-versus-engineered comparison; both routes take worms from the same propagated worm line |

| Line | Bred machine seconds | Engineered machine seconds | Bred rock | Engineered rock | Bred mat samples | Engineered mat samples |
|---|---:|---:|---:|---:|---:|---:|
| Fish | 63,538 | 259,303 | 2,979 | 7,854 | 2,818 | 7,600 |

The fish progenitor took metallic calcium, which needs an electrolyzer; it now takes limestone. The former ichthyology pack took a progenitor, fish and wastewater in an electric assembler; it now takes fish and oil in a bioreactor.

Upgrade from 0.0.7: a force that had researched Zoology 2 has the fish line recipes after loading.

Boxed parity: fish stock, selected fish and eggs have no boxed item, so harvests have no boxed recipe.

Factory scale: `tests/progression/planner/gleba-ichthyology.json` plans 10 ichthyology packs per minute at Zoology 2 on the Gleba boundary.

```
python tools/plan_factorio_factory.py --config tests/progression/planner/gleba-ichthyology.json --output REPORT.json --overview
```

| Per minute | Result |
|---|---:|
| Active machines | 24.3 |
| Placed machines | 90 |
| Goop burned | 32.3 |
| Goop bought | 0 |
| Gleba rock | 24.0 |
| Mat samples | 20.4 |
| Algae left to spoil into culture sludge | 12.8 |
| Solids discarded | 0 |

Every machine burns goop that the line makes from its own rock and mat samples, and the digestate returns through recycling. Algae, worm and fish propagation and sulfate reducer enrichment count at their expected returns; with every chance output at zero, each fish needs its own progenitor, genome and bacteria genome, which take chemical packs. The plan has no origin for algae, worms or fish: propagation alone keeps each line, and the strain enrichment only opens the limestone for the first progenitor. Surplus nitrogen leaves through Venting 1 chimneys and overgrowth through sterilization. Barrel recycling returned one plastic for six barrels, while six barrels from split medium tanks held two thirds of one, so the plan made plastic from iron; it now returns only iron. The flow balance has no full outputs, so time lost to them needs a placed line.

Placed line: `gleba-fish-line`, Factorio 2.1.25 (225 assertions, tick 31,800), places the plan's living-stock core in bioreactor mode without electricity. It has three algae, two worm and three fish propagation machines, one fish oil harvest and three pack cells. Nutrient inserters move stock between them. A feed belt carries algae and worms, and a fish belt carries fish; each belt ends in a sink chest. One pipe takes oil from the harvest to the pack cells. Goop, leach residue, sand, digestate and every gas and water come from declared infinity sources. Fresh seed stock goes in at tick 1.

```
python tools/run_factorio_tests.py gleba-fish-line
```

| Machine | Crafts per minute, ticks 10,800-28,800 | Starved samples |
|---|---:|---:|
| Algae propagation | 3.2, 7.4, 7.6 | 44%, 2%, 1% |
| Worm propagation | 7.4, 7.4 | 3%, 2% |
| Fish propagation | 7.2, 6.2, 5.0 | 13%, 22%, 43% |
| Fish oil harvest | 4.8 | 44% |
| Ichthyology pack | 2.4, 1.6, 0.2 | 14%, 43%, 94% |

- No step refreshes the line's stock. At every window, algae, worms and fish have a mean age equal to the time since seeding over their spoil time. The age rises by 0.1 every 3,600 ticks, so the whole line spoils at tick 36,000. The plan cannot run as a steady state until it includes an origin for each line.
- The line made 8.4 packs per minute, against the plan's 10, and no machine stopped on a full output. Fish limit the packs: the harvest ran 4.8 crafts per minute, against the plan's 2.08, while its oil filled the pipe and the pack inputs, and it took fish that the last pack cell needed.
- The sinks took 7.2 algae and 2.6 worms per minute, against the plan's spoil route of 13.5 algae.
- The first algae machine stopped at 37 crafts, near tick 18,000, and never restarted. It is first on the feed belt, so only its own output refills it, and a run of empty rolls ended its stock.

## Zoology 3

`gleba-zoology-3`, Factorio 2.1.25 (4,229 assertions, tick 25,090): every Zoology 3 recipe is locked at Botany 2 and Zoology 2 and open after Zoology 3. Without electricity, from inputs aged to 40% of their spoil time and each case checked as it finishes:

| Role | Batches | Result |
|---|---:|---|
| Bred origin of arthropods from worms on wood chips | 100 | Fresh arthropods at least once, in whole amounts; the returned worms and dead culture every batch; overgrowth within one per batch |
| Propagation and selected propagation on fresh grass and wood chips | 10 each | Stock at least half as spoiled as its parent and fresher than it; reversion and overgrowth within one per batch |
| Screening on wood chips | 50 | Selected arthropods at least as spoiled as their parent; dead culture every batch |
| Founding | 1 | Fresh arthropods from an aged progenitor |
| Egg laying and hatching | 1 each | Eggs and arthropods at least as spoiled as their input |
| Harvests, zoology pack, genome and progenitor | 1 each | Exact outputs |

Arthropods, selected arthropods, eggs, the genome and the progenitor held in a chest spoil into culture sludge. With wood chips in place of grass in the propagation feed, both propagation age checks fail: arthropods 41.5% spoiled.

| Check | Result |
|---|---|
| `gleba-zoology-3.args` | Every Zoology 3 recipe except Nauvis open cultivation is craftable on the Gleba boundary at Zoology 3 without electricity or further research. At Zoology 2 it requires Botany 1, Botany 2 and Zoology 3 |
| `nauvis-zoology-3.args` | With arthropod, fish, worm, algae and tree progenitors imported, open arthropod cultivation, seeded arthropods and the zoology pack close at Zoology 3 on the Nauvis boundary. At Zoology 2 they require Botany 1, Botany 2 and Zoology 3 |
| `nauvis-biochemistry-8.args` | Arthropod disposal, its boxed recipe and egg disposal close at Biochemistry 8. At Biochemistry 7 they require Biochemistry 8 and Zoology 3 |
| `check_gleba_breeding.py` | Arthropods join the bred-versus-engineered comparison; both routes take worms, grass and wood chips from the same propagated lines |

| Line | Bred machine seconds | Engineered machine seconds | Bred rock | Engineered rock | Bred mat samples | Engineered mat samples |
|---|---:|---:|---:|---:|---:|---:|
| Arthropod | 37,764 | 945,745 | 1,361 | 29,428 | 1,420 | 30,144 |

The arthropod genome took a fish genome, astronomy packs and physics packs; arthropods descend from worms, and astronomy is outside the Zoology 3 closure, so it now takes worm genomes and physics packs. The progenitor took plastic and graphene; it now takes more cellulose. The former zoology pack took a progenitor, arthropods and boxed plastic in an electric assembler; it now takes arthropods and amino acids in a bioreactor.

Upgrade from 0.0.7: a force that had researched Zoology 3 has the arthropod line recipes after loading.

Boxed parity: arthropod stock, selected arthropods and eggs have no boxed item, so harvests have no boxed recipe. Boxed arthropod disposal moves with arthropod disposal to Biochemistry 8.

## Gleba radio astronomy

`gleba-radio-astronomy`, Factorio 2.1.25 (22 assertions, tick 1,500): an ordinary dish and correlator built on Gleba switch to nutrient mode; the nutrient dish keeps one field set and records nothing before Gleba Radio Astronomy. The research selects and locks the Gleba recording. On goop alone, twenty recordings take twenty blanks and twenty hydrogen, and the single-recording correlation makes one astronomy pack and returns twenty blanks. With Gleba Radio Astronomy left out of the research that reselects recordings, the dish never selects its recording.

| Check | Result |
|---|---|
| `gleba-astronomy-closure.args` | Dish, correlator, blank media, boxed media, Gleba recordings and single-recording astronomy packs close on the Gleba boundary at Gleba Radio Astronomy without electricity or further research. At Astronomy they require Gleba Radio Astronomy |
| `correlate-*gleba*-astronomy-closure.args` | Each of the eight correlations with Gleba closes at Astronomy and the radio astronomy research of its source planets |
| `check_astronomy.py` | The four-planet ladder yields more per recording at each size; each recording's surface conditions admit only its own planet. New Gleba media cost 2.6 times a rocket return in rock |
| `astronomy-transit` | All six one-way trips between Vulcanus, Fulgora and Gleba through Nauvis take 11,070 ticks; the recording spoil time stays 16,605 ticks |

The recording recipes required only the planet's magnetic field and a non-zero pressure. Gleba's magnetic field equals Vulcanus's, so either planet could have made the other's recording. Each recording now also requires its planet's exact pressure.

## Genetic archives

`gleba-genetic-archive-1` (61 assertions, tick 3,090) and `gleba-genetic-archive-2` (49 assertions, tick 4,290), Factorio 2.1.25: every archive recipe is locked before its research and open after it, and each makes its declared genomes and wastewater once in a nutrient nanofabricator on Gleba.

| Check | Result |
|---|---|
| `gleba-genetic-archive-1.args` | Bacteria, cyanobacteria, protist, algae and grass archive genomes close on the Gleba boundary at Genetic Archive 1 without electricity. At Zoology 3 they require Genetic Archive 1 |
| `gleba-genetic-archive-2.args` | Worm, tree, fish and arthropod archive genomes close on the Gleba boundary at Genetic Archive 2 without electricity. At Genetic Archive 1 they require Evolution 1, Evolution 2 and Genetic Archive 2 |
| `nauvis-genetic-archive-1.args` | With one barrel of engineered bacteria imported and wild culture forbidden, every Genetic Archive 1 genome closes on Nauvis. Without the import the bacteria and algae archive genomes do not resolve. At Zoology 3 they require Genetic Archive 1 and Gleba Radio Astronomy |
| `nauvis-genetic-archive-2.args` | With the same import, engineered bacteria propagation and every Genetic Archive 2 genome close on Nauvis without wild culture |

Cyanobacteria, protists and arthropods had no archive genome; each now has one.

## Ecology

Each Nauvis deployment follows its contained organism and the preceding deployment checkpoint. Ecology 3, 5 and 6 keep the 25%, 50% and 75% oxygen checkpoints, and Air Separation 5 keeps the 100% checkpoint.

| Research | Former prerequisites | Prerequisites | Packs |
|---|---|---|---|
| Ecology 1 | Botany 1, Zoology 1, Robot Cargo 2, Experimental Chemistry 2, Nitrogen Chemistry 3, Mining Productivity 17, Volcanism 2 | Biology 2, Orbital Construction | Biochemistry, microbiology |
| Ecology 2 | Algae checkpoint, Woodworking, Mining Productivity 19 | Botany 1, algae checkpoint, Nitrogen Chemistry 3 | Biochemistry, microbiology, botany |
| Ecology 3 | 25% oxygen checkpoint, Biochemistry 7 | Zoology 1, 25% oxygen checkpoint | Biochemistry, microbiology, botany, nematology |
| Ecology 4 | Worm checkpoint, Evolution 2, Solar Power 3 | Botany 2, worm checkpoint, Nitrogen Chemistry 3, Exploration 3 | Unchanged |
| Ecology 5 | 50% oxygen checkpoint | Zoology 2, 50% oxygen checkpoint, Exploration 3 | Unchanged |
| Ecology 6 | 75% oxygen checkpoint, Evolution 4, Cybernetics 6 | Zoology 3, 75% oxygen checkpoint, fish checkpoint, Exploration 3, Construction Robot 3 | Unchanged |

Nitrogen Chemistry 3 supplies fertilizer, Exploration 3 the second scout drone and Construction Robot 3 its bot. The algae, worm and oxygen checkpoints now follow only their deployment research; the six checkpoints after the algae one mark the physics tier instead of astronomy, which their closures no longer reach. The horticulture drone took boxed grass seeds, which Biochemistry 3 boxes; it now takes the same number of loose seeds, which Botany 1 makes.

| Check | Result |
|---|---|
| `nauvis-ecology-1.args` through `nauvis-ecology-6.args` | Each drone and the drone launcher close on the Nauvis boundary at their research from imported wild culture, progenitors and dormant forms; living drone inputs come from line recipes. At the preceding research each requires its Ecology research, and Ecology 2-6 also their contained organism |
| `gleba-ecology-1.args` | Algae progenitors, algae spores, bacteria barrels, the nutrient silo and rockets close on Gleba at Ecology 1 without electricity |
| `drone-recipes` | The horticulture drone crafts from loose grass seeds |

## Evolution

`gleba-evolution`, Factorio 2.1.25 (6,819 assertions, tick 25,090): every evolved-grade recipe is locked before its Evolution research and open after it. Each line's selected grade is screened fifty times and its evolved grade propagated ten times from partly spoiled stock on cleared Gleba ground without electricity; screened stock is at least as spoiled as the selected stock, evolved propagation passes on its parent's age, and each probabilistic product comes only in whole amounts. Each evolved harvest gives its declared outputs, and evolved stock spoils into culture sludge. With evolved propagation always fresh, the age checks fail for all six lines.

| Check | Result |
|---|---|
| `gleba-evolution-2.args` through `gleba-evolution-7.args` | Screening, evolved propagation and the evolved harvest close on the Gleba boundary at their Evolution research without electricity. At the preceding Evolution research each requires its own |
| `nauvis-evolution-1.args` through `nauvis-evolution-7.args` | Engineered bacteria, tier 3 open cultivation and the second progenitor recipes close on the Nauvis boundary at their Evolution research from imported wild culture, progenitors and dormant forms. At Genetic Archive 1, Evolution 1 also requires Ecology 1-3 |

Gleba line scenarios read their line specifications from `tests/scenarios/gleba-lines.lua`.

## Main-tree biology edges

| Research | Prerequisites now | Dropped | Evidence |
|---|---|---|---|
| Battery Storage 5 | Air Separation 5, antimatter checkpoint, solar panel checkpoint | Wildlife Management 2 | `antimatter-battery-closure.args` crafts battery 3 and recharges it from a spent battery burned in a placed burner; at the antimatter checkpoint it requires Battery Storage 5 |
| Rocket Science 3 | Antimatter checkpoint, Android 2 checkpoint | Wildlife Management 2 | `antimatter-probe-closure.args` crafts the probe; at the Android 2 checkpoint it requires Rocket Science 3 |
| Artificial Intelligence 2 | Cybernetics 6, Parallel Computing 4 | Locomotion 5 | `android-2-closure.args` crafts Android 2; at Cybernetics 6 it requires Artificial Intelligence 2 |
| Locomotion 6 | Locomotion 5, Android 2 checkpoint | none | Keeps its series |

Research after these moves stops requiring only what the dropped edges reached. Battery Storage 6, Broadcasting 5, Miniaturization 3 and Personal Transportation 5 lost that closure; `grid-battery-3-closure.args`, `relay-4-closure.args`, `miniaturization-3-closure.args` and `mecha-2-closure.args` craft every product they unlock, and each requires its own research at the preceding one. `check_research_changes.py` requires those contracts because each research lost closure since the last release. Victory needs Rocket Science 3, Ecology 6 and Carbon Sequestration 4, which Rocket Science 3 no longer implies.

## Research change coverage

`check_research_changes.py` compares the packaged tree with the last release's resolved prototypes. It fails when a recipe unlocked by new research, research with new prerequisites, or research that lost closure, or a recipe newly unlocked by other research, has no release contract that crafts it, or selects it for a target, with `--require-no-additional-technologies`. The contract may name only research in that research's closure; a correlation may also name its source planets' radio astronomy research.

| Contract | Closes | At the preceding research |
|---|---|---|
| `nauvis-biochemistry-2.args` through `nauvis-biochemistry-9.args` | Every Biochemistry unlock, including the harvests, fuels, pyrolysis and fermentation recipes, from imported progenitors and, at Biochemistry 4, 6 and 9, imported wild culture | Requires its own Biochemistry research |
| `gleba-biology-1.args` | Protocells, the bacteria genome and engineered bacteria on Gleba | Requires Biology 1 |
| `nauvis-ecology-1.args` through `nauvis-ecology-6.args` | Each drone | Requires its Ecology research |
| `antimatter-solar-panel-closure.args` | Solar panel 4 from imported antimatter | Requires Solar Power 4 |
| `antimatter-stabilizer-closure.args` | Stabilizer 2 and chassis 6 from imported antimatter | Requires Cybernetics 7 |
| `oxygen-separation-closure.args`, `sequestration-drone-closure.args`, `woodworking-closure.args`, `wildlife-management-2-closure.args` | Every unlock of Air Separation 5, Carbon Sequestration 4, Woodworking and Wildlife Management 2 | Requires its own research |
| `fertilizer-closure.args` | Fertilizer from grass cellulose | Requires Nitrogen Chemistry 3 |
| `gravel-leaching-closure.args` | Gravel leaching on Nauvis | Requires Alkali Processing |
| `gleba-biogeochemistry-closure.args` | Every Biogeochemistry unlock on Gleba in bioreactor and nutrient modes | Requires Biogeochemistry |
| `fulgora-air-separation-closure.args`, `fulgora-pressure-separation-closure.args`, `fulgora-hydrocarbon-protein-closure.args` | The new Fulgora unlocks on the Fulgora boundary | Requires its own research |
| `vulcanus-*-closure.args` | Bulk polymer-free parts 2 and 3, bulk refractory materials, high-temperature resin and gas decompression on the Vulcanus boundary | Requires its own research |

The coverage closed two regressions. Fertilizer takes cellulose, which now comes from Botany 1's grass, so Nitrogen Chemistry 3 requires Botany 1. Boxed optical cable and solar panels take Vulcanus epoxy and argon, so Bulk Polymer-Free Parts 2 requires High-Temperature Resin and Vulcanus Argon.

## Bioreactors

`bioreactor-modes`, Factorio 2.1.24 (71 assertions, tick 900):

| Check | Result |
|---|---|
| Unlock | No bioreactor mode before Nutrient Technology. Chemical plant 2 stays ordinary before Bioreactor Engineering 2 and while its construction recipe is disabled. A blueprinted hydro plant 3 bioreactor ghost reverts to the ordinary machine |
| Prototypes | Each chemical plant, hydro plant and flotation cell bioreactor burns goop at its tier multiple of the ordinary machine's power; none of these families has a nutrient mode |
| Production | 12 methanol crafts in a tier 1 bioreactor yield 28 methanol, two bonus crafts from tier 1 productivity, and burn the ordinary machine's energy from goop |
| Gleba mode | A Gleba hydro plant 1 switches to bioreactor mode and back, spilling its goop. A Gleba flotation cell bioreactor leaches ferric rock |
| Leaving | Switching back preserves health and spills the remaining goop and digestate |
| Cycles | Vulcanus chemical plant 1: ordinary, pneumatic, bioreactor, ordinary |

| Contract | Result |
|---|---|
| `bioreactor-goop-nauvis.args` | Single-cell protein closes at Nutrient Technology on the Nauvis boundary; 10 goop cost 252 MJ of machine energy against 80 MJ of fuel value |
| `bioreactor-goop-fulgora.args` | Hydrocarbon protein closes at its research on the Fulgora boundary; 10 goop cost 141 MJ against 80 MJ |
| `bioreactor-digestate.args` | Digestate dissolves into sludge at Nutrient Technology on the Nauvis boundary |

The energy bound counts every machine in the marginal manifest at its ordinary power, without modules.

## Planet comparison

Research bills use one speed-one lab, the default map multiplier, and one level per technology. A branch is every technology whose unit consumes the planet's packs. Mission research is what victory needs. Each mission goal names the items that can score it, and research is required when every unlock of every such item needs it. Post-game research is not required for victory, but needs all of the required research first; the rest is optional.

```
python tools/run_factorio_tests.py checkpoint-contracts --result-json SUITE.json
python tools/audit_factorio_research.py --runtime SUITE.json --output AUDIT.json
python tools/audit_factorio_research.py --read-report AUDIT.json --section pack_groups
```

Victory needs 511 technologies and 11,095 lab-hours. Post-game research is Cybernetics 7, Personal Transportation 5 and Solar Power 4.

| Branch | Scope | Technologies | Longest chain | Planet packs | Lab-hours |
|---|---|---:|---:|---|---:|
| Vulcanus | Optional | 25 | 5 | 9,235 metallurgic | 5.0 |
| Fulgora | Mission | 3 | 2 | 500 electromagnetic | 0.3 |
| Fulgora | Optional | 22 | 3 | 4,800 electromagnetic | 5.1 |
| Gleba | Mission | 31 | 13 | 1,901 biochemistry, 1,793 microbiology, 1,353 botany, 1,295 nematology, 1,080 dendrology, 1,130 ichthyology, 600 zoology | 231.7 |
| Gleba | Optional | 15 | 6 | 4,460 biochemistry, 3,040 microbiology, 3,290 botany, 3,640 nematology, 2,930 dendrology, 3,040 ichthyology, 4,060 zoology | 557.2 |
| Gleba | Post-game | 1 | 1 | 10,000 biochemistry, 10,000 dendrology, 20,000 zoology | 1,666.7 |

- Gleba's mission research costs 9,152 biology packs at 91 lab-seconds per pack. Its optional research (Evolution 2-7, Biochemistry 8 and 9, Locomotion 5 and 6, Wildlife Management 2, Artificial Intuition 1, the bioreactor tiers and Bulk Biogeochemistry) costs 24,460 at 82. Metallurgic research takes 2 lab-seconds per pack, electromagnetic research 4, and the whole mission 8.4. Biology research is bound by lab count rather than by pack supply.
- From Nutrient Technology to Zoology 3, the biology packs are 115 biochemistry, 167 microbiology, 80 botany, 80 nematology, 50 dendrology and 50 ichthyology. Physics takes 531 of the interval's 534 lab-hours.
- Reaching access costs 4.0 lab-hours for Nutrient Technology, against 1.75 for Pneumatic Technology and 1.76 for Primitive Filtration. From access to Orbital Construction, all three cost 567-569 lab-hours, with 53,520 chemical and 6,400 physics packs.

Industry scale uses the first-physics stage on each planet. Each plan supplies the six common packs, plus the planet's own pack, at the stated rate each. It uses the planet's second-tier machine catalog, guaranteed outputs and no beacons. Each resource can use any drill available before Physics, and the plan chooses among them; it picks Large Miner 1 for every solid resource. Every machine and recipe that accepts Efficiency Module 2 holds one in each slot, and the construction bill builds the modules. `gleba-efficiency-module` checks on Gleba that Efficiency Modules 2 and 3 cut a bioreactor's goop to the engine floor of a fifth.

```
python tools/plan_factorio_factory.py --config tests/progression/planner/industry-PLANET.json --output DIR/industry-PLANET.json
python tools/compare_factorio_industry.py --config tests/progression/planner/planet-industry-comparison.json --plan-directory DIR --output REPORT.json
python tools/plan_factorio_factory.py --config tests/progression/planner/industry-gleba-selected-strain.json --output SELECTED.json --overview
```

| Packs/min each | Nauvis | Vulcanus | Fulgora | Gleba | Gleba with Strain Selection |
|---:|---:|---:|---:|---:|---:|
| 60 | 600 | 784 | 736 | 1,248 | 685 |
| 120 | 924 | 1,291 | 1,225 | 2,231 | 1,100 |
| 240 | 1,587 | 2,316 | 2,217 | 4,205 | 1,929 |

| At 60/min | Nauvis | Vulcanus | Fulgora | Gleba | Gleba with Strain Selection |
|---|---:|---:|---:|---:|---:|
| Active machine equivalents | 340 | 524 | 503 | 996 | 426 |
| Energy | 77 MW electric | 92 MW heat and 80,356 compressed gas/min | 83 MW electric | 2,465 goop/min | 4,595 goop/min |
| Raw input/min | 2,536 ore and stone, 406 fumarole | 438 geyser | 7,272 vent | 2,078 rock, 2,000 mat samples | 1,211 rock, 630 mat samples |

- Research time is 16.5-16.7 hours on every planet at 60 packs per minute, in 40 labs.
- Efficiency modules change machine counts only where the plan makes its own fuel. With Small Miner 1 and no modules, the 60/min plans need 685 machines on Nauvis, 949 on Vulcanus, 1,824 on Gleba and 1,051 on Gleba with Strain Selection; Nauvis and Fulgora draw 166 and 240 MW. Vulcanus and Fulgora pump fluids with Extractor 1, the only fluid drill before Physics.
- Machine counts do not cover resource field area. Large miners need patches that hold their mining area.
- Gleba's guaranteed plan is 2.1-2.6 times the size of Nauvis's. Fuel still dominates it: ordinary chemosynthesis runs 273 active machines, wild culture propagation 100 and mat mining 44. Supplying goop from outside cuts the 60/min plan to 688 machines.
- Strain Selection is the designed route past tier 1 fixation. With sulfur oxidizer enrichment, screening and selected propagation counted at their expected returns, Gleba is 1.14-1.22 times Nauvis and 0.83-0.87 times Vulcanus. Its microbiology packs also open Tailings Bioleaching, which recovers iron and bauxite from the plan's industrial sludge with tier 2 bioreactor productivity; the plan counts no Bioleaching Productivity levels. Selected chemosynthesis nets 28.56 goop per batch from 15 crushed rock and one selected strain after its own fuel. Ordinary chemosynthesis nets 1.95 goop from 4 crushed rock and one wild culture.
- The planner sizes a single lab type. Strain Isolation and Strain Selection consume microbiology packs, which the nutrient lab cannot hold, so the matched comparison excludes them. The selected-strain plan's research schedule reports their supply as missing.
- Neither plan models lineage age; see the placed line in [Zoology 2](#zoology-2).
- The ichthyology plan uses 9 placed machines per pack per minute. The Nauvis first-physics factory uses 1.9 machines per pack per minute of each pack.

## Acceptance contracts

| Contract | Check |
|---|---|
| Surface | `surface-mapgen-contract` covers planet terrain and shows in the map settings exactly the autoplace controls a visible planet uses. On Gleba, doubled rock richness doubles every rock amount and zero mat size keeps only the landing mat patch. `gleba-activation` checks both resource patches and the absence of natural enemies |
| Surface conditions | Oxygen void, sulfur dioxide void, and electricity generators fail on Gleba; mat culture fails elsewhere; no biology recipe has a surface condition |
| Electricity | Every ground production closure on Gleba rejects electricity-required executors, as `vulcanus-launch-closure.args` |
| Seeds | On the Nauvis boundary without imports, no living product closes; with declared wild culture, the ordinary biology chain closes at its research |
| Life root | `check_life_root.py` over the exported living set: every recipe with a living product has a living ingredient, except wild culture isolation, and no non-living item spoils into a living one. Every listed living name must be a prototype. The grass, worm, tree, fish and arthropod progenitors failed it, made from genome, protocells and culture extracts alone; each now takes engineered bacteria as its chassis |
| Oxygen | Every Gleba recipe that makes oxygen has a sink that closes on the Gleba boundary at its research |
| Breeding cost | For each transition, the bred origin's expected cost per new stock, from its exact probabilities, is below the engineered origin's in machine time and fixed carbon |
| Selected yield | Selected propagation returns more stock per feed than base propagation after drift |
| Contaminant sink | Through the recipe filter API, sterilization is the only recipe that accepts a contaminant, and it has no product |
| Contaminant growth | `gleba-strain-isolation`: overgrowth strain grows in a chest until it is full and on a belt with room at the back of a lane; it stays single in a character, a car, a machine and on the ground; it turns a culture in its chest or on its belt into overgrowth strain and leaves a non-living item unchanged |
| Biology branch | `check_research_changes.py` checks in the release build that each biology research changed since the last release still closes its unlocks |
| Contained culture | Every biology pack closes on the Gleba boundary at the research that unlocks it |
| Randomness | Only living stock and contaminants are probabilistic results; `gleba-strain-isolation` checks that bred amounts come only in whole product amounts |
| Lineage age | `gleba-strain-isolation`: enrichment gives fresh strain from spoiled wild culture, propagation passes on its parent's age, and an unrenewed strain spoils into overgrowth strain |
| Spoiled fuel | `gleba-fuel-spoilage` checks spoiled goop in free and full burnt-result slots, inserter removal and the dead-culture route back to goop |
| Goop energy | A release check fails if a Nauvis or Fulgora goop recipe yields more fuel value than its organic inputs |
| Carbon | No Gleba recipe cycle, including the goop-digestate loop, returns more carbon than it consumes |
| Machine modes | Transitions between ordinary, nutrient, and bioreactor modes keep recipes and contents and never create energy or health |
| Bootstrap | Check that the starting inventory contains only the listed equipment. Harvest mat samples by hand and use the manual recipe to produce the first wild culture and nutrient goop. Use that batch and the wreck equipment to reproduce basic machines and logistics without imports. |
| Early research | From the equipment-only wreck, complete Wild Strain Cultivation in Lab 1. Build the biology lab from local materials and complete Biochemistry 1 there before chemical science. Record handcrafts and elapsed ticks. |
| Science | Supply all six normal packs, all seven biology packs and single-planet astronomy at their named research boundaries. Check the machines, fuel and ingredients with `--require-no-additional-technologies`. |
| Bioreactor closure | Goop on Nauvis and Fulgora closes on each boundary at the research that unlocks bioreactor tier 1 |
| Tailings bioleaching | `tailings-bioleaching.args` closes all three recipes on the Nauvis boundary at their research with imported wild culture. `tailings-bioleaching` runs one craft of each in tier 1 flotation cell bioreactors on Nauvis and checks every product |
| Bioleaching productivity | `bioleaching-productivity` researches levels in turn and checks each cost and the bonus on the three tailings recipes, none on rock or leach-residue leaching; after enough levels to pass the recipe cap, one craft of gravel and mineral dust bioleaching on Nauvis finishes one bonus craft that repeats the metal but not the dust or sand. With the cap removed the same run finishes a third craft |
| Harvest productivity | `harvest-productivity` checks that each line's research takes only its pack, costs its quadratic count per level and adds productivity to the line's base, selected and evolved harvest; that no other research targets those harvests and algae harvests take none; and that one grass cellulose harvest in a tier 1 bioreactor finishes one bonus craft after enough levels |
| Harvest loops | `gleba-harvest-ceiling-loop.json` adds hypothetical harvests at four times every shipping harvest, the engine's productivity ceiling, and plans wood, goop, cellulose and sugar at Evolution 7 with no rock or mat mining: every stage is infeasible. The same plan with the ichthyology plan's rock and mat miners is optimal and uses the hypothetical harvests |
| Transit | `astronomy-transit` measures the Gleba-Nauvis leg and the reference transit stays at its current value |
| Space logistics | From the probe boundary, finish Orbital Construction with locally earned checkpoints and packs. Launch a locally built platform, fill a cargo request, deliver to Nauvis and return using only Gleba supplies. |
| Spoiling exports | Every spoiling Gleba export outlasts the recording spoil time |

## Earlier biology requirements

Before Gleba cultivation the biology lab cost 3 Lab 2s, a Sensor Node 2, a
Nanofabricator 1, 2 Logistic Bot 2s and 10 boxes of insulation, and Biochemistry
1 cost 1,000 units after Physics and Organic Chemistry 6. The early lab now
replaces that construction gate on every surface. Biochemistry 1 now follows Wild
Strain Cultivation and Biogeochemistry and costs biochemistry and microbiology packs;
its industrial molecule syntheses and pack recipe moved to Organic Chemistry 6.
