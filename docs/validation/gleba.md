# Gleba measurements

Scenarios, progression contracts and release checks are the pass/fail record.
This file keeps measurements that no check asserts and the commands that regenerate them.

## Early campaign

`gleba-cultivation` starts from the wreck with one hand isolation and the two landing patches.

| Event | Tick |
|---|---:|
| First biochemistry pack reaches Lab 1 | 6,075 |
| Wild Strain Cultivation finishes | 19,980 |
| The biology lab accepts a local microbiology pack | 27,000 |

The run fixed goop from rock in 17 batches, recycled digestate in 5 batches and ended with
less than one recycling batch of digestate.

## Engine behaviour

The engine applies recipe surface conditions only when a recipe is chosen:

| Path | Result |
|---|---|
| Hand crafting, furnace selection, blueprint ghost built on a forbidden surface | The recipe does not run, or the built machine has none |
| Machine fixed recipe | Runs: a nutrient air filter fixed to `nullius-air` finished 3 cycles on Gleba with the recipe limited to `nullius-hydrogen-sulfide <= 0` |
| Script `set_recipe` | Runs: an ordinary distillery on Nauvis finished 2 cycles of `nullius-gleba-air-separation` |

The nutrient filter's fixed recipe therefore selects Gleba air, and scenarios give distilleries their recipe through blueprint ghosts.

## Robots

[Gleba robot design](../PLANET_GLEBA.md#robots). One-off probes, not checked in:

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

## Checkpoint reachability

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

## Biochemistry pack routes

Marginal manifests for 10 biochemistry packs on the Gleba boundary at Biochemistry 1, with hand-isolated wild culture:

| Route | Machine ticks | Wild culture | Gleba rock |
|---|---:|---:|---:|
| `nullius-gleba-biochemistry` assay | 22,560 | 45 | 8 |
| `nullius-biochemistry-pack-2` from culture extracts | 15,900 | 28 | 2 |

## Fish line

`tests/progression/planner/gleba-ichthyology.json` plans 10 ichthyology packs per minute at Zoology 2 on the Gleba boundary.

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

`gleba-fish-line` places the plan's living-stock core in bioreactor mode without electricity. It has three algae, two worm and three fish propagation machines, one fish oil harvest and three pack cells. Nutrient inserters move stock between them. A feed belt carries algae and worms, and a fish belt carries fish; each belt ends in a sink chest. One pipe takes oil from the harvest to the pack cells. Goop, leach residue, sand, digestate and every gas and water come from declared infinity sources. Fresh seed stock goes in at tick 1.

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
- Neither plan models lineage age; see the [placed fish line](#fish-line).
- The ichthyology plan uses 9 placed machines per pack per minute. The Nauvis first-physics factory uses 1.9 machines per pack per minute of each pack.
