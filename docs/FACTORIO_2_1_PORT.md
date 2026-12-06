# Factorio 2.1 port assessment

Support policy, 2026-12-06: Factorio 2.1 only, minimum 2.1.25. From 2026-09-30 the minimum was 2.1.20.
Fuel items use `fuel_categories` as required by 2.1.20.
Factory Planner requires version 2.1.16 or later for this engine API.
2.1.20 validation: 165 scenarios, 126 Python tests, and a clean locale audit.
The comparisons below record the earlier port checks.

## Factorio 2.1.23 check, 2026-10-23

Installed engine: 2.1.23, build 87750. The mod loads with the installed
dependencies, including Bob library 3.0.1 and Bob logistics 3.0.2.
Scenario tests: 177 pass across the full suite and focused reruns. The long
switched-grounding repeat was stopped before its shorter replacement passed.
Python tests: 140 pass. Locale audit: no missing names, missing keys, or unused
UI keys. The isolated compatibility suite passes. The strict prototype check
reports no ignored Nullius fields.

Changes since 2.1.20:

| Version | Engine change | Effect on this checkout |
|---|---|---|
| 2.1.21 | Electric buffer capacity now applies to crafting machines, labs, drills, and agricultural towers | Check native power scenarios; these Nullius machines do not set custom buffer capacities |
| 2.1.21 | Boiler filters cannot change at runtime; boiler target temperatures are validated | No runtime boiler-filter writes found; full prototype load passes |
| 2.1.22 | Fluid filters return a fluid ID; fluid-box temperature limits move to machine prototypes | Update the scenario fluid helper; production entity sources have no removed fluid-box temperature limits |
| 2.1.22 | Water texture fields and build-preview tint fields change | Full prototype load and strict Nullius field checks pass |
| 2.1.23 | Fix fuel inserters, mobile-roboport alerts, remote-view position events, and a desync | No mod code change required by these API changes |

Source: [Factorio 2.1 release history](https://wiki.factorio.com/Version_history/2.1.0).

Corrected test contracts: gypsum and borate reclamation, purified-water recovery,
five starter extractors, Fulgora well exclusion, three overload checks, and
flipped extractor/well sprites. Power audit scenarios use 60 seconds of warmup
and 30 seconds per day/night sample, with a 180-second wall-clock limit. They
check native capture, network isolation, and circuit switching. Earlier
ten-minute measurements remain separate balance evidence. Switched grounding
passes 7,625 assertions in 53.4 seconds; the power audit passes 2,661 assertions
in 17.9 seconds.
The isolated pump test now loads the production
fluid wagon. The recipe-display test disables only the cleanup under test.

The Vulcanus physics contract now declares pressure 4000 and magnetic field 25.
Regenerate its executor fixture with the factory planner. This excludes Fulgora
recipes from that production plan.

The Bob logistics 3.0.1 patch test requires the original 3.0.1 archive. The
installed 3.0.2 archive fails that test's input-version check.

Checked 2026-09-22: Nullius* `8faa697`, Factorio 2.0.77 and 2.1.19.
The staged 2.1 mod loads, renders, and passes multiplayer checks. Full
compatibility is not established. The original audit found 38 failing
scenarios. Subsequent scenario API corrections are listed below.

## Scenario API corrections

All 27 scenario input-inventory accesses now use `inventory-api.lua`.
The seven inventory-blocked scenarios pass on 2.1. The nanofabricator test
also uses `fluid-api.lua`; its 98 assertions pass on both engines.

All 41 entity `active` assignments now use the inverse `disabled_by_script`
value. Both engines support this field. The 2.0 `active` setter changes only
this flag, so no version branch is required. Test timing and production
assertions are unchanged.

Scenario fluid access now uses `fluid-api.lua`, including pipe connections.
Both engines pass 600 mirrored pipe target and transfer checks. The full 2.0
suite passes all 127 scenarios. The fresh full 2.1 run also passes all 127.
Both engines pass 175 thermal technology assertions and 108 hot-casting
assertions. Name-based gas removal
uses `extract_fluid` on 2.1 and `remove_fluid` on 2.0. The roboport experiment
passes 19 assertions at tick 1391 on both engines, including charging,
blackout, and recovery. The checkpoint rerun passes 42 assertions on each
engine: next-tick build/removal attribution and scheduled checkpoint completion.
The separate timing witness passes two assertions on each engine.

Both hot volcanic rocks now use the ordinary volcanic-rock mining drops and
have no destruction loot. The rock test covers 40 types on 2.1 and 38 on 2.0,
with 64 mining and destruction samples per type. Configurable Valves now uses
the native 2.1 source listed below; the pneumatic-heat scenario passes 126
assertions on both engines.

The five finite-stock lava tests now feed through pipes. The old nearly empty
bulk tank left only 71.631107 of 100 lava in the iron input at tick 60 on 2.1,
versus 86.197913 on 2.0. The pipe feed delivers the full batch by tick 60 on
both engines; each test checks this before it enables crafting. Stock, recipe
deadlines, yields, and fuel checks are unchanged. The gas test completes two
cycles by tick 305 with 105.986668 gas left and no electric feed pump.
All five tests pass 208 assertions on each engine.

## Original full audit

| Check | Result |
|---|---|
| Full 2.0 scenario suite | 126 pass, 0 fail |
| Full 2.1 scenario suite | 88 pass, 38 fail |
| 2.1 isolated compatibility suite | Pass, including native recipe execution, fluid preservation, mining, power, and recipe UI checks |
| Fresh full-mod plans | Vulcanus progression through physics, plus Nauvis and Vulcanus tier-2 science plans complete |
| Locale, both engines | No missing prototype names, missing keys, or unused UI keys |
| Strict 2.1 prototype check | 2,131 ignored fields on Nullius prototypes; see below |
| Release metadata | The package now targets 2.1 and requires engine 2.1.25, Bob library 3.0.0, Bob logistics 3.0.1, and Configurable Valves 2.0.2 |
| Published 2.1 dependencies | Download retry returns HTTP 403; the full published set is not tested |

The full suites use the same source and 126 scenario contracts. The 2.1 set
uses Bob library 3.0.0 and logistics 3.0.1, plus six installed dependencies
with changed manifests. The locale scanner now follows staged directory
links and visits each physical directory once. This removes 74 false unused
keys. Fresh audits pass on 2.0 and the linked 2.1 subject; 12 unit tests pass.

| First 2.1 failure | Scenarios | Required correction |
|---|---:|---|
| Writes to read-only `LuaEntity.active` | 18 | Use the native script-disable flag; retain timing and throughput assertions |
| Removed `LuaEntity.fluidbox` | 8 | Use the shared version-specific fluid API |
| Removed assembler inventory indices | 7 | Select `crafter_input` on 2.1 |
| Removed recipe `category` | 2 | Check the native category list |
| Old `remove_fluid` call signature | 1 | Port the pneumatic-roboport experiment call |
| Missing hot-rock contracts | 1 | Add `big-volcanic-rock-hot` and `huge-volcanic-rock-hot` and test mining and destruction |
| Immediate build-statistics assertions | 1 | Read after the next tick; retain both surface attribution checks |

The separate `flow-statistics-timing` witness passes on both engines. After
`on_flow(+1)` and `on_flow(-1)`, 2.1 reads 0/0 in the same tick and 1/1 in
the next tick. The 2.0 values are 1/1 in both ticks. This confirms a test
timing error, not lost build counts. Other failures can hide later assertions;
the full suite must run again after the test APIs are ported.

Fresh strict checks report no ignored Nullius prototype fields on either
engine. The final recipe pass clears the two removed display fields on 2.1.
All 3,091 recipes on 2.0 match the baseline; all 3,084 recipes on 2.1 differ
only by those removals. Pump connector frame counts are set only on 2.0.
The three geothermal drills have no base picture; their unused base layer
fields are removed on both engines.

## Required changes

| Area | Evidence | Required work |
|---|---|---|
| Multiplayer support overlay | The overlay extends the private staged directory and keeps its generated manifest | Unit tests cover both version manifests, settings, deadlines, and conflicts. All three scenarios pass on both engines, including shared-body save/reload. The 2.1 run passes 287 assertions |
| Assembler sprite layouts | All eight definitions use native 2.1 layers scaled about the machine centre with the Nullius cycle duration; every native offset scales with its sprite | The 2.1 client renders and crafts with 16 assertions. Checks include each layer's scaled offset, status lights, frozen overlays, and inherited variants |
| Distillery sprite layouts | All three tiers and their pneumatic variants use complete native 2.1 refinery graphics with their tier colours | Both clients render and craft in all four directions: 48 assertions each. Native layers, smoke, lights, and frozen overlays match. The full 2.0 prototype dump is unchanged |
| Pumpjack sprite layouts | Wells and extractors use native 2.1 arm shadows; custom coloured arms stay unchanged | Shadow scale and timing match each arm. Both clients render all eight definitions in four directions and produce water: 64 assertions each. The full 2.0 prototype dump is unchanged |
| Chemical-plant sprite layouts | All three tiers and their pneumatic variants use native 2.1 body layers with Nullius scale, offsets, and colours | Both clients render and craft in all four directions: 48 assertions each. Checks preserve animation timing and recipe effects and include frozen overlays. The full 2.0 prototype dump is unchanged |
| Configurable Valves key bindings | The old keypad defaults map to `KP_MINUS` and `KP_PLUS` on 2.1 | Fresh full dumps show exactly two changed defaults on 2.1 and no changes on 2.0. Native multiplayer clients accept the bindings |
| Hidden upgrade targets | Cleanup checks build items across all item types and the first explicit `placeable_by` entry | Ten native cases pass on each engine. Full-mod 2.0 data is unchanged. Removing nine invalid rolling-stock links lets the staged 2.1 prototype dump pass |
| Rocket-silo crafting graphics | The silo copies the base graphics set with its working sound | Both engines and full Nullius 2.0 pass 30 assertions: rocket construction, launch, and 100 astronomy boxes at tick 26,700. Mission startup accepts zero players and uses the cargo pod force |
| Logistic network connections | Robotics 1 and Primitive robotics grant `unlock-logistic-network` on 2.1 | Native checks pass on both engines: independent forces, recipe unlocks, personal requests, and effect reset |
| Recipe categories | Full staged 2.1 data loads and native recipe execution checks pass | Two scenario category reads still use the removed runtime field |
| Recipe presentation | The final recipe pass clears obsolete display flags on 2.1, including generated boxed recipes | Full recipe comparisons preserve every other field, including names, icons, products, and costs. The 2.0 display flags are unchanged |
| Product amounts | Full staged 2.1 validation and native recipe checks pass | Add the two new hot-rock contracts to complete the full-mod rock test |
| Industrial metallurgic science | The second barrel return uses the engine-specific 90% probability field | Both engines retain five science packs, one guaranteed barrel, and one 90% barrel return. Native tests verify that productivity doubles science but does not duplicate barrels |
| Pump wagon reach | Five pump definitions use the native arm reach on 2.1; alignment tolerances and the Mini Trains override apply only on 2.0 | Headless tests cover 64 aligned, offset, and out-of-reach placements per engine. Tests check inherited pneumatic settings and the Mini Trains override branch. Actual Mini Trains wagon tests require its archive; authenticated downloads returned HTTP 403 |
| Hidden fluid connections | A shared helper retains the box-level flag on 2.0 and sets it on each connection on 2.1 | Full-mod 2.0 resolved data matches the baseline exactly. Native fixtures check 60 fluid boxes and 121 connections on both engines, including linked ports and inherited variants |
| Crafting-machine mirroring | All 15 declarations retain `forced_symmetry` on 2.0 and use `use_mirroring` on 2.1 | Isolated native assemblers use 29 resolved recipe-port layouts, including thermal and pneumatic variants. Both engines pass 116 mirrored orientations and 600 pipe-flow checks. 2.1 also checks both native flip axes and fluid preservation; fixtures use base graphics and void power |
| Optional mod recipe definitions | `prototypes/mods.lua` uses native categories and removes obsolete display fields on 2.1 | Native fixtures craft 174 recipes on both engines and compare recipes and technologies with the original 2.0 source across 12 configurations. Legacy Crafting Combinator item names contain `:` and fail native validation on both engines; their external port must supply valid names before the integration can load |
| Optional mod overrides | All remaining recipe categories in `override_mod.lua` use the native schema; removed display fields are version-gated, cargo drone friction uses `friction_force`, and obsolete depot-fluid fields are removed | Both engines craft 18 Text Plates recipes and 25 transport recipes with declared external prototypes. Tests check exact costs, yields, categories, depot volumes, and optional guards; full Nullius 2.0 passes the absent-mod cases |
| Induction Charging recipe category | The override replaces inherited categories with the native small-crafting field | Both engines pass 93 assertions for crafting, inherited output/unlock, five research definitions, item properties, and the absent-mod guard. External prototypes are declared fixtures; full Nullius 2.0 passes the absent-mod case |
| GCKI car-key recipe category | The optional recipe selects the native schema | Both engines pass 28 assertions with declared external prototypes: crafting, broadcasting unlock, exact costs and time, category rejection, and both guards. Full Nullius 2.0 passes the GCKI-absent guard; the external GCKI mod is not included in this test |
| Generated barrel recipe categories | Fill and empty overrides select the native schema and replace the generated category | Both engines and full Nullius 2.0 pass 141 assertions for water, fuel, steam, and cold gas. Native fill/empty cycles preserve quantities, temperatures, barrel returns, enabled states, and exclusive machine categories |
| Vulcanus processing recipes | The complete file selects native recipe categories and removes obsolete presentation fields on 2.1 | Both engines match 136 recipe contracts and six items from a fresh full-mod 2.0 capture, and craft all 108 generated recipes. Tests include boxed variants, fluid temperatures, catalysts, and both alignment settings |
| Vulcanus entity recipe categories | All five recipes select the native schema; entity and resource definitions stay unchanged | Both engines and full Nullius 2.0 pass 117 assertions for costs, yields, times, categories, and enabled states. Circuit selection rejects radiator recipes at temperature 99 and accepts them at 100; thermal-machine and gas-vent scenarios pass |
| Primitive robotics recipe categories | The generator selects the native schema for all five recipes; item definitions and crafting categories stay unchanged | Both engines and full Nullius 2.0 craft all five with exact costs, times, and outputs. The full-mod primitive robotics scenario also passes |
| Intermediate recipe categories | All 291 ordinary, boxed, and alternative recipes select the native schema; items and recipe quantities stay unchanged | Both engines and full Nullius 2.0 craft all 291 with exact inputs, outputs, times, temperatures, catalyst balances, and category rejection |
| Fluid recipe categories | All 223 recipes select the native schema; fluid definitions and optional AAI fuel handling stay unchanged | Both engines and full Nullius 2.0 check native crafting, exact yields, temperatures, canister returns, and explicit fluid ports. Ingredient-free recipes check output backpressure on each engine |
| Biology recipe categories | All 152 unique recipes select the native schema; the redundant oil-incineration declaration is removed with the effective recipe unchanged | Both engines and full Nullius 2.0 craft every recipe with exact ingredients, products, times, and category rejection. Tests check finite fluid feeds, returned catalysts, and multiple fluid outputs |
| Equipment recipe categories | All 157 ordinary, boxed, and legacy recipes select the native schema in both registration lists; armor, items, and optional reskins stay unchanged | Both engines and full Nullius 2.0 craft all 157 with exact inputs, outputs, times, and category rejection, including battery recharging, chlorine by-products, and generator reprioritization |
| Building recipe categories | All 137 ordinary, boxed, and legacy recipes select the native schema; item and optional reskin definitions stay unchanged | Both engines and full Nullius 2.0 craft all 137 with exact materials, yields, times, and category rejection. Tests connect finite lubricant, epoxy, and argon feeds |
| Plumbing recipe categories | All 113 ordinary, boxed, and legacy recipes select the native schema; items and optional reskins stay unchanged | Both engines and full Nullius 2.0 craft all 113 with exact inputs, outputs, times, and category rejection. Tests connect finite epoxy, water, gas, and lubricant feeds |
| General recipe categories | All 66 construction, logistics, and barrel recipes select the native schema; legacy recipes and the conditional Bob inserter item stay unchanged | Both engines and full Nullius 2.0 craft all 66 with exact inputs, outputs, times, and category rejection. Full Nullius also checks 25 recipe renames |
| Landfill recipe categories | All 30 ordinary, boxed, composting, sink, and dumping recipes select the native schema; tiles stay unchanged | Both engines and full Nullius 2.0 craft all 30 with exact inputs, fluid by-products, yields, times, and category rejection |
| Weapon recipe categories | All 17 recipes select the native schema; gun and ammunition categories stay unchanged | Both engines and full Nullius 2.0 craft ordinary and boxed recipes, with three separate fluid feeds, exact wastewater/sludge outputs, and category rejection |
| Drone recipe categories | All 50 recipes select the native schema; ammunition types, legacy visibility, and returns stay unchanged | Both engines craft all 50 with exact inputs, outputs, times, and category rejection. Terrain checks retain bulk quantities and color mappings; full Nullius 2.0 checks terrain unlocks and the android recipe rename |
| Alignment recipe categories | Nine recipes select the native schema; seven research unlock sets and the startup toggle stay unchanged | Both engines and full Nullius 2.0 craft all nine recipes. Isolated checks verify research costs and exclusion when alignment is disabled |
| Module recipe categories | All 46 ordinary, boxed, and coprocessor recipes select the native schema; 18 module categories and effects stay unchanged | Both engines and full Nullius 2.0 run every recipe and check exact materials, outputs, times, and category rejection |
| Boxing recipe categories | The generator selects the native category schema for box and unbox recipes; item-type selection is unchanged | Both engines test 16 stack/type cases. Full Nullius 2.0 runs all 258 standard pairs before and after the change: 1,290 crafts and 7,999 assertions |
| Wreck-repair recipe categories | Ten repairs select the native category schema; solar-panel repair retains `hand-casting` | Both engines and full Nullius 2.0 run ten repairs and check inputs, outputs, times, and rejection by the other category |
| Turbine recipe categories | All 26 fuel conversions and 12 ordinary/boxed assembly recipes select the native category schema | Both engines run all 38 recipes and check exact inputs, outputs, times, categories, and turbine icons; full Nullius 2.0 also passes |
| Disposal recipe categories | All 42 recipes select the native category schema; names and icons match category sets | Tests load the complete production file, check exact categories and decoration, and run 210 disposal crafts on each engine |
| Void recipe products | All 42 liquid, gas, and energy disposal recipes use the engine-specific zero-probability field | Native tests run 210 disposal crafts on each engine and in full Nullius 2.0. All input fluid is consumed; output inventories stay empty. Input amounts and craft times are unchanged. Superseded on 2.1: void recipes have no result, and chimneys, outfalls and turbine vents have no output slot |
| Fluid resource products | Fumarole, optional offshore vent, and Vulcanus geyser omit redundant `probability = 1` | Both engines use guaranteed output. Native extraction checks retain 10 units, 200°C volcanic gas, and the default HCl temperature; full Nullius 2.0 checks cover the fumarole and geyser |
| Asteroid-miner returns (asteroid mining since removed) | Both return tables select the engine's probability field | All twelve products retain their amounts and probabilities. Resolved checks pass: 62 assertions on 2.0, 74 on 2.1, and 62 in full Nullius 2.0; 2.1 checks confirm independent rolls |
| Rock drops | Both engines use their native loot and mining probability fields | Checks cover all 38 mineable rock types: base, Alien Biomes, crystal, Vulcanus, and Fulgora. Mining yields stay unchanged. Generated destruction bounds round down to integers on both engines; some destruction yields decrease. Vulcanus has no destruction loot. Rock rewrites exclude shells |
| Assembler pipe pictures | Four calls use `prototypes/entity/assembler-pipe-pictures.lua` | Both engines load the fixture geometry; directional sprite data matches each engine and copies are independent |
| Turbine generator pictures | One helper selects the engine picture schema for all 18 variants | Both engines retain sprites, tints, frame counts, and two-direction behavior. Native tests check 36 isolated grids, tier power caps, priorities, and fuel conversion; full Nullius 2.0 also passes |
| Vehicle forces | Three cars and two trucks use numeric `braking_force` and `friction_force` on both engines | Braking force is the former power in watts divided by 60; friction is unchanged. Native tests check resolved values, coasting, and braking. The 2.0 reference uses the original fields |
| Logistic chest doors | All 15 logistic chests select the engine's door schema and inherited sound/duration | Both engines load all 17 chests. Checks cover animation layers/frames, capacities, trash slots, upgrade links, modes, circuit counts, and robot delivery. Isolated tests use Bob's graphics only; full Nullius 2.0 also passes |
| Miner circuit connectors | Six electric miners keep draw orders 14/30/30/30 on both engines | Checks cover four directions, sprite and wire geometry, base connector isolation, and optional reskin tables. The 2.1 settings use private connector sprites |
| Extractor foundations | Both tiers use directional working visualisations on 2.1 | Checks preserve the foundation scale, placement, and layer; shadow frames use the 2.1 dimensions and origin. Eight native extraction cases retain tier rates. The gas-vent drill remains invisible |
| Water-well shadows | Both tiers and their legacy copies select the engine shadow frames and origin | Checks cover all 16 directional shadows and native water output. Scales, animation timing, and well speeds stay unchanged |
| Lab-wreck salvage research | The mining trigger selects `entity` on 2.0 and `entities` on 2.1 | Native character mining checks reject another entity, retain all salvage items, complete salvage research, and permit geology research |
| Pump wagon connectors | Five definitions select native connector graphics; only 2.0 sets the legacy frame count | Checks cover all ten normal and pneumatic pumps, plus 64 wagon placements per engine. Wagon transfer and pneumatic heat pass 1,230 assertions on 2.0 and 1,262 on 2.1 |
| Nuclear-reactor neighbours | The 2.1 connection points use a private Nullius category | 32 layouts check bonuses, heat output, rotation, gaps, mixed prototypes, and neighbour removal. Different reactor prototypes give no bonus, as on 2.0 |
| Solar-collector neighbours | Each tier has four 2.1 connection points around its 5×4 footprint and a separate category | 144 layouts check same-tier bonuses, mixed-tier exclusion, gaps, offsets, neighbour removal, and native plus scripted heat in daylight and darkness |
| Geothermal build graphics | Removed three unused base layer fields | Fresh resolved-prototype comparisons on both engines confirm that all other drill fields, including graphics, are unchanged. The strict 2.1 check reports no ignored Nullius entity fields |
| Runtime fluid preservation | Version-specific fluid access; snapshots retain their slot count | 61 assertions pass on each engine: replacement, empty slots, fluid identity, amount, temperature, and rejection of missing occupied slots |
| Runtime mining flags | Four helper creation paths use `minable_flag` on both engines | 45 assertions per engine verify protection and cleanup; full Nullius heat and gas-vent scenarios pass 160 assertions |
| Mining drone refresh | Uses `update_connections()` without activation writes | 18 assertions pass per engine and in full Nullius 2.0: ore pickup, disabled-state preservation, and mining after explicit re-enable |
| Prototype recipe filtering | Both `hidden.lua` passes use `prototypes/recipe-visibility.lua` | Category sets preserve testing-tool exemptions; full-mod filter and checkpoint scenarios pass 223 assertions |
| Runtime recipe filtering | Startup uses the dual-version `scripts/recipe_filter.lua` | 174 assertions per engine cover prototype visibility, product visibility, exemptions, locked recipes, broken counts, and repeated filtering; full-mod force creation also passes |
| Test code | The full 2.1 suite fails 38 scenarios; the full 2.0 suite passes | Port the API calls, add hot-rock contracts, and defer statistics assertions by one tick. Preserve fluid, heat, and throughput checks |
| Recipe productivity families | Matcher accepts both category schemas | Verified on 2.0.77 and 2.1.19: three sorted effects, no duplicates, zero-cap exclusion, and +1% research bonuses |
| Analysis and release tools | Dual-schema planners, UI audit, test overlays, and release metadata checks | Historical 2.0 and 2.1 checks; current target is 2.1 |

Counts are lexical source matches, not resolved prototype counts or an edit
budget. Comments and non-entity fields can match. In particular, a logistic
section's `active` field must not receive the entity API conversion.

## Tool checks

| Check | Result |
|---|---|
| Python tool tests | 105 pass, plus 10 subtests |
| Fresh Nullius 2.0 Vulcanus plan | Completes; regenerated executor fixture is unchanged |
| Nullius 2.0 chemical executors | 1,927 assertions pass |
| Nullius 2.0 manifest executors | Three scenarios; 1,705 assertions pass |
| Nullius 2.0 productivity fixtures | Two scenarios; 51 assertions pass |
| Isolated 2.0.77 and 2.1.19 tool fixtures | Both pass: fresh dump, category selection, exact/guaranteed yields, native item/fluid crafting, and recipe UI audit |

Use `--factorio`, `--mod-under-test`, and `--dependency-mod-directory`
with the planner or prerequisite analyzer to select a matching installation
and mod set. Test-support manifests follow the subject mod version. Release
metadata requires 2.1. Older fixtures remain available for upgrade checks.
External packages remain unchanged.

### Package targets

Source metadata and all new packages target Factorio 2.1.

```bash
python tools/factorio_package.py
```

ZIPs go to `release/packages/2.1/`. The command does not change source metadata,
validate a release, or create a tag. Use `--mod-under-test` to test the ZIP with
Factorio 2.1 and matching dependencies. The 2.0 and `both` targets are rejected.

During the port, both package targets passed all 128 scenarios on 2.0.77 and 2.1.19, plus strict
prototype loading, new-map creation, and reload. The 2.1 checks use the staged
dependencies listed below. The 2.1 override omits `max_fluid_flow` and moves
the Configurable Valves connection flag to each pipe connection.

The planners treat categories as alternatives. A forbidden category removes
that executor path. Exact amounts reject independent and shared probability.
Guaranteed amounts omit uncertain products. The fluid matcher reserves
additional ports; shared executor helpers use each engine's native fluid API.

The fresh full-mod 2.1 plans also complete with the staged dependencies.
These solver results do not prove a connected factory or the failing scenario
contracts.

```bash
python tools/test_vulcanus_recipe_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_vulcanus_recipe_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_vulcanus_processing_compatibility.py --factorio-2-0 /path/to/factorio-2.0 --factorio-2-1 /path/to/factorio-2.1
python tools/test_barrel_recipe_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_barrel_recipe_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_car_key_recipe_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_car_key_recipe_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_induction_recipe_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_induction_recipe_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_textplate_recipe_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_textplate_recipe_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_optional_override_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_optional_override_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_logistic_unlock_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_logistic_unlock_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_silo_compatibility.py --factorio /path/to/factorio-2.0
python tools/test_silo_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_hidden_upgrade_compatibility.py --factorio /path/to/factorio-2.0 --compare-full-mod
python tools/test_hidden_upgrade_compatibility.py --factorio /path/to/factorio-2.1 --staged-full-mod --dependency-mod-directory /path/to/staged/mods
python tools/test_assembler_graphics_compatibility.py --factorio /path/to/factorio-2.1
python tools/test_distillery_graphics_compatibility.py --factorio-2-0 /path/to/factorio-2.0 --factorio-2-1 /path/to/factorio-2.1 --staged-dependency-mod-directory /path/to/staged/mods
python tools/test_recipe_display_compatibility.py --factorio /path/to/factorio --dependency-mod-directory /path/to/dependency/mods
python tools/test_geothermal_graphics_compatibility.py --factorio /path/to/factorio --dependency-mod-directory /path/to/dependency/mods
python tools/test_pumpjack_graphics_compatibility.py --factorio-2-0 /path/to/factorio-2.0 --factorio-2-1 /path/to/factorio-2.1 --staged-dependency-mod-directory /path/to/staged/mods
python tools/test_chemical_plant_graphics_compatibility.py --factorio-2-0 /path/to/factorio-2.0 --factorio-2-1 /path/to/factorio-2.1 --staged-dependency-mod-directory /path/to/staged/mods
python tools/test_valve_input_compatibility.py --factorio-2-0 /path/to/factorio-2.0 --factorio-2-1 /path/to/factorio-2.1 --staged-dependency-mod-directory /path/to/staged/mods
python tools/test_mod_recipe_compatibility.py --factorio-2-0 /path/to/factorio-2.0 --factorio-2-1 /path/to/factorio-2.1
python tools/probe_factorio_loot_fractions.py --factorio /path/to/factorio-2.0
```

## Published dependencies

The Mod Portal reports 2.1 releases for all eight installed dependencies.

| Dependency | Installed | 2.1 release |
|---|---|---|
| alien-biomes | 0.7.4 | 0.8.0 |
| alien-biomes-graphics | 0.7.1 | 0.8.0 |
| angelspetrochemgraphics | 2.0.1 | 2.1.0 |
| angelsrefininggraphics | 2.0.0 | 2.1.0 |
| angelssmeltinggraphics | 2.0.0 | 2.1.0 |
| boblibrary | 2.0.3 | 3.0.0 |
| boblogistics | 2.0.6 | 3.0.1 |
| configurable-valves | 0.3.3 | 2.0.2 |

Upgrade dependencies before porting Nullius prototypes. Check the configurable
valves registration contract in `data.lua` and `scripts/turbine.lua` against its
new release. A published release does not prove integration compatibility.

## Executed witnesses

| Probe | Result |
|---|---|
| Retarget only installed manifests to 2.1 | Bob's Logistics 2.0.6 fails at `entity/inserter.lua:97`: removed global `assembler3pipepictures` |
| Use Bob library 3.0.0 and logistics 3.0.1 source | Nullius fails at `entity/assembler.lua:111`: removed global `assembler2pipepictures` |
| Replace four assembler picture calls in the staged copy | Lua data stages complete; prototype validation rejects `nullius-asteroid-miner-1.rocket_launch_products[0].probability` |
| Feed a declared 2.1 recipe to the planner | Preserves `categories=["chemistry"]`; rejects the 50% product as an exact amount |
| Current source with the staged Bob 3.0 dependency set | Full 2.1 prototype dump passes after the hidden upgrade-target fix; no temporary prototype edits are needed |

Portal archive download returned HTTP 403 with the installed credentials. The
Bob probe uses public tag `v3.0-patch1`, commit
`41ecd658bc63ab69c96315c260276d4d82134198`. Configurable Valves uses native 2.1
source, version 2.0.2, at commit
[`af08520b8f4e887517799b15751d92673b656e03`](https://github.com/heinwessels/factorio-configurable-valves/tree/af08520b8f4e887517799b15751d92673b656e03).
This replaces the retargeted 0.3.3 archive that crashed on valve revival.
It is a source archive, not the Portal release ZIP. The other five dependencies
remain manifest-retargeted installed versions. The current source passes
the full 2.1 prototype dump with this staged set. The full suite passes all
127 scenarios. All three multiplayer scenarios pass. Fresh full-mod plans
and the isolated compatibility suite pass.

Bob's 3.0.1 needs `tools/patches/boblogistics-tungsten-prerequisites.patch`.
The two updates select Bob's tungsten technology when present, otherwise
Space Age's. Native Space Age and declared Bob-only, both-provider, and
no-tungsten fixtures pass. The archive tool preserves the source archive and
manifest; it writes a separate patched archive and reports source/patch hashes.
The patched full mod has no missing-prerequisite warnings, no ignored Nullius
prototype fields, and passes all 127 scenarios on 2.1.

```bash
python tools/patch_boblogistics_tungsten.py --source /path/to/original/boblogistics_3.0.1.zip --output /path/to/staged/boblogistics_3.0.1.zip
python tools/test_boblogistics_tungsten.py --factorio /path/to/factorio-2.1 --dependency-mod-directory /path/to/original/dependencies
```

## Behavior and validation

- Fluid ingredient/product buffer multipliers now default to 3. Recheck
  pneumatic startup, starvation, fluid capacity, and throughput contracts.
- Quality is incompatible with Nullius*. Space Age still requires Recycler.
  Suppress generated recycling recipes and retain Nullius recovery recipes.
- Science packs can remain tools: 2.1 still uses tool durability for labs.
  Converting every pack into an item is not required.
- Body ownership, personal autocrafting, and probe alignment pass their real
  multiplayer scenarios, including shared-body save/reload.
- Acceptance requires fresh resolved prototypes, recipe/locale audits, planner
  contracts, and every discovered scenario. Preserve ingredients, yields, machine
  eligibility, and the Nauvis/Vulcanus research supply comparison.

Fulgora uses aggregate network flow for [overload protection and metered
grounding](PLANET_FULGORA.md#lightning-and-overload).

## Reproduce

```bash
git clone https://github.com/heinwessels/factorio-configurable-valves.git "$VALVES_SOURCE"
git -C "$VALVES_SOURCE" checkout --detach af08520b8f4e887517799b15751d92673b656e03
python tools/assess_factorio_port.py --factorio-version 2.1 --dependency-mod-directory "$STAGED_DEPS" --dependency-source "configurable-valves=$VALVES_SOURCE" --destination "$VALVE_ASSESSMENT"

python tools/run_factorio_tests.py --suite all --factorio "$FACTORIO_2_1" --mod-under-test "$STAGED_MOD" --dependency-mod-directory "$STAGED_DEPS" --keep-run-directory --result-json "$AUDIT_DIR/scenarios.json" -n auto > "$AUDIT_DIR/scenarios.log" 2>&1
python tools/run_factorio_tests.py flow-statistics-timing --factorio "$FACTORIO_2_1" --mod-under-test "$STAGED_MOD" --dependency-mod-directory "$STAGED_DEPS" --json
python tools/summarize_factorio_test_log.py "$AUDIT_DIR/scenarios.log" --groups-only
"$FACTORIO_2_1" --config "$STAGED_CONFIG" --mod-directory "$STAGED_MODS" --dump-data --check-unused-prototype-data > "$AUDIT_DIR/unused.log" 2>&1
python tools/summarize_factorio_test_log.py "$AUDIT_DIR/unused.log" --unused-prototypes
python tools/test_hidden_connections_compatibility.py --factorio-2-0 "$FACTORIO_2_0" --factorio-2-1 "$FACTORIO_2_1"
python tools/test_machine_mirroring_compatibility.py --factorio-2-0 "$FACTORIO_2_0" --factorio-2-1 "$FACTORIO_2_1"
python tools/assess_factorio_port.py --factorio-version 2.1 --portal-only
python tools/assess_factorio_port.py --factorio-version 2.1 --source-audit tests/compatibility/factorio-2.1-source-audit.json --report ../nullius-source-audit.json
python tools/assess_factorio_port.py --factorio-version 2.1 --planner-schema-witness tests/compatibility/factorio-2.1-planner-witness.json
python tools/assess_factorio_port.py --factorio-version 2.1 --destination ../nullius-port-assessment
```

`--dependency-source` archives committed `HEAD` files, records the commit,
and rejects a source manifest for another engine version. Use
`$VALVE_ASSESSMENT/mods` for the refreshed dependency set.

Run the staged checkout's scenario runner with the candidate `--factorio` and
staged `--dependency-mod-directory`. `--apply-probe-edits` accepts
`tests/compatibility/factorio-2.1-probe-edits.json` for the bounded assembler
repair. `--baseline-api` and `--candidate-api` compare shipped runtime API files;
the result lists lexical references for manual receiver-type review.

Authorities: shipped 2.1.19 changelog and API docs,
[Mod Portal API](https://wiki.factorio.com/Mod_portal_API),
[Bob's source tag](https://github.com/modded-factorio/bobsmods/tree/v3.0-patch1),
[2.1 item science capacity](https://lua-api.factorio.com/latest/prototypes/ItemPrototype.html#science_capacity).

## Upstream progression review

Ported on Factorio 2.1.24. Nauvis follows upstream for these changes.

| Upstream change | Decision | Local result |
|---|---|---|
| Boxing, `646d16f` | Adopted | Generated recipes preserve local recipe and research contracts. |
| Tank tiers, `1888803` | Adopted | Add Small Tank 3 and Medium Tank 4 at Plumbing 6. Large Tank 3 uses the new medium tanks. Saved machines keep the old recipe. |
| Hydrogen checkpoint, `365cea4`, `5cf1b74` | Rejected | Keep the current energy-storage checkpoint. |
| Diesel, `ad1c4b4`, `f4d01e8` | Adopted | Rename the fuel and containers. Add synthetic diesel and Hydrocarbon Combustion 3. Preserve saved fuel and fix excess fuel from canister flushing. |
| Solar thermal, `91ae21c`, `5ca89b1`, `3cd29bd`, `0bf3743` | Adopted | Use fluid-powered heat production and the upstream light curve. Keep same-tier neighbour connections on 2.1. Set each collector's health from its tier. |
| Robot radar, `cd97b84` | Adopted | Remove radar coverage from hangars, relays, and chargers. |
| Assembler offsets, `dbf2b9d` | Adopted | Native layer offsets scale with the sprite, so small and large assemblers no longer sit slightly off-centre. |

Checks:

```bash
REPORT_DIR=$(mktemp -d)
python tools/run_factorio_tests.py solar-neighbours upstream-progression-audit fluid-recipes biology-recipes plumbing-recipes -n auto
python tools/test_upstream_progression_upgrade.py
python tools/check_factorio_locale.py
python tools/plan_factorio_factory.py --config tests/progression/upstream/fulgora-fuels.json --output "$REPORT_DIR/fulgora-fuels.json" --overview
python tools/plan_factorio_factory.py --config tests/progression/upstream/vulcanus-fuels.json --output "$REPORT_DIR/vulcanus-fuels.json" --overview
```

The fuel plans use shipping recipes and local material supply. They include waste
processing, process energy, and machine construction. Fulgora uses an external
grid. Only named probabilistic recipes use mean outputs. The plans exclude
layout, modules, beacons, and startup scheduling.

### Upstream help and presentation

- Import German translations from `origin/main`, Russian diesel and oil fixes,
  and the corrected cloning achievement text. Remove obsolete translated keys.
- Import the tips from `add82b4` and the path fix from `f2b59bf`. Adapt liquid
  disposal, power priorities, pump modes, and solar neighbours to Nullius*.
- Import cellulose icons (`29c7617`, `16ae155`), research icons (`0726476`), and
  checkpoint number formatting (`a387b14`). Checkpoint requirements stay the same.
- Import the repaired menu saves and the train and early-power scenes
  (`7f824cf`, `da605b3`, `968858b`).

Use `tools/check_factorio_help.py` to check tip links and German keys against
resolved prototypes. Use `tools/check_factorio_simulations.py` to run the saved
scenes in the native simulation environment on a private virtual display. This
check covers scene loading, initialization, and 60 ticks; it does not measure
factory throughput. Normal game-save loading is not a simulation test.

### Arboriculture assessment

Port `06a1836` with the approved changes to tree placement and species.
In the comparison against the previous code on Factorio 2.1.24,
17 of 40 comparisons changed: 64 trees changed species, and 124 positions were
replaced. The new code queries 16 climate samples once per effect and interpolates
at tree positions. The previous code queried the selected nearby tile exactly.
Changed planting decisions also change later random draws and positions.

| Site | Previous median | Upstream median | Trees, four seeds: previous / upstream |
|---|---:|---:|---:|
| Nauvis grass | 44.989 ms | 1.522 ms | 122 / 125 |
| Nauvis grass with obstacles, worms, and ore | 210.677 ms | 5.447 ms | 690 / 692 |
| Vulcanus native terrain | 0.524 ms | 1.794 ms | 0 / 0 |
| Fulgora native terrain | 4.211 ms | 5.242 ms | 0 / 0 |

The experiment uses fixed map settings, independent seeded engine random streams,
native placement, and three timing samples per seed. Query counters run separately
from timing. It measures the effect body, excluding drone flight, mission credit,
and interactions with the shared map random generator. All timed runs reproduce
the corresponding instrumented forest.

Run `tools/assess_arboriculture.py --output "$REPORT_DIR/arboriculture.json" --overview`
to compare the working tree with upstream. Add `--baseline-ref 516046c` to repeat
the before-and-after measurement. The original acceptance gate requires unchanged
forests; the approved port accepts these differences for faster planting.
The contract and compact results are in `tests/experiments/arboriculture*.json`.

### Launcher ammunition

Port `b88d662`: one slot holds 30 drones in tier 1 and 50 in tier 2.
The automatic ammunition limit stays at 10. The approved save break removes
ammunition from deleted slots; the first slot survives. No migration is added.

`drone-launchers` checks capacity and native firing for both tiers.
`tools/test_drone_launcher_upgrade.py` checks the accepted save break:
20 drones survive and 60 are removed from the populated legacy fixture.

The 0.0.6 changelog warns that loading older saves removes drones from the
deleted launcher slots.

### Integrated upstream validation

Validated on Factorio 2.1.24 after the launcher port.

| Check | Result |
|---|---|
| Focused native scenarios | 20 passed, including multiplayer, boxing, fuel recovery, and neighbour bonuses |
| Python unit tests | 151 passed |
| Strict prototype load, fresh map creation, and save load | Passed |
| Prototype locale and help links | No missing, unused, or invalid keys |
| Native menu and tip simulations | All 13 passed |
| Diesel, tank, and solar save upgrade | Passed |
| Launcher save upgrade | Confirmed the approved ammunition loss |
| Planet contracts | Fulgora basic/electrical and Vulcanus construction/titanium passed |
| Ordinary and boxed recipe inspection | Fresh resolved data checked |
| Combined source review | No upstream namespace or package metadata imported |

Keep the hydrogen checkpoint unchanged. Keep the declared optional-mod
integrations and exclude replacement forks. GCKI changes require a tested 2.1
package. Optional integration checks use contract fixtures where the external
package is absent.
