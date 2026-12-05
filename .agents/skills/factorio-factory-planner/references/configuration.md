# Configuration and queries

Use `tests/progression/planner/vulcanus.json` as the complete configuration
example. The schema version is `1`.

| Field | Meaning |
|---|---|
| `science_rates_per_minute` | Positive production rates to compare. |
| `fuel`, `lab` | Exact fluid fuel and lab prototype names. |
| `burner_fuel` | Exact item fuel for burner executors. The plan makes it, reports it in `burner_fuel_per_minute`, and returns its burnt result as a product. |
| `module_fill` | Module placed in every slot of each recipe machine, extractor, and lab that accepts it. A machine accepts it when its allowed effects cover every module effect and the recipe admits at least one; effects the recipe does not admit are dropped. Placement items include the modules, so construction builds them. Lab research productivity fails. Bootstrap fleets reject it. |
| `entrance_technologies` | Research already completed at the start. |
| `unavailable_science` | Exclude research that consumes these packs and all its dependent research. A stage can override this list. |
| `raw` | Explicit external material supplies. |
| `extractors` | Product to resource, candidate `machines`, and resource yield fraction. The flow solve chooses among the candidates. Every candidate must be allowed on the stage surface. |
| `prime_stock` | Finite starting material, separate from continuous supply. |
| `wreck_machines` | Placement items and counts already supplied. |
| `solid_discard` | Solid products that may leave the model as surplus. |
| `uncertain_outputs` | `exact` rejects uncertainty; `guaranteed` uses minimum outputs and excludes probabilistic returns. |
| `heat_controller` | Runtime source file whose heat constants the planner reads. Required only when a machine uses heat. |
| `stages` | Named production boundaries and targets. |
| `argon_comparison` | Recipe names and surface temperatures for the Vulcanus comparison. |
| `assumptions` | Interpretation supplied with the report. |

Each stage names a prerequisite `contract` argument file and a `products` map.
Each product amount multiplies the selected rate. A stage can supply
`technologies`, `research_roots`, `extra_machines`, and `raw` overrides.
`excluded_recipes` removes named recipes from both operating and construction
flows. Unknown names fail. Use this field to compare alternative production paths
under the same boundary. `construction_items` adds positive integer item counts
to the construction demand, for example the pipes and inserters of a test cell.
These counts are fixed; the production rate does not multiply them.
`executor_cycles` overrides the executor cycle count by recipe name.
The default is three cycles without productivity, or enough cycles to produce
one complete native productivity bonus.
`executor_transfers` lists solid products that must come from measured outputs
of other fixture machines, with no direct input supply. The first-physics fixture
uses these fields to assemble and unpack one batch into 125 physics packs.

`allow_all_pre_physics` opens the full research set that does not consume physics
science. This is a capacity comparison boundary, not a chronological unlock
schedule. The report includes the research required by selected recipes.

The planner includes native machine productivity, speed, fluid fuel, extraction,
spoilage, co-products, and the configured `module_fill`. Summed effects stop at
the engine floors: -80% consumption, speed, and pollution, zero productivity, and
the recipe's maximum productivity. It does not apply beacons or technology
productivity bonuses. Temperature-constrained fluid ingredients are excluded
and listed in `excluded.unsupported_fluid_temperature`. Supported process energy
sources are fluid, burner, heat, void, and electric with a declared external grid. Extend the model and its tests before making
claims that need other energy sources or excluded recipes.

## Inspect a saved plan

Use the script interface. Do not parse generated JSON with ad hoc commands.

```bash
python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-factory-plan.json --overview

python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-factory-plan.json \
  --stage pre-physics-industry --rate 60 --field factory.machines

python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-factory-plan.json \
  --stage pre-physics-industry --rate 60 --recipe nullius-condensation

python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-factory-plan.json \
  --stage first-physics --field blocked_inputs

python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-factory-plan.json --field argon_comparison
```

`--field` accepts a dot-separated dictionary path. Select a stage before a rate.
Use `--product NAME` with a stage to filter its blocked-input diagnostics.
Use `--summary-output PATH` to save the compact report and
`--markdown-output PATH` to save its generated table. Keep numeric findings
in generated output; do not replace the solver with hand calculations.

## Validate selected executors

Export the first configured rate for the named stage. The fixture retains the
full declared technology closure, including entrance prerequisites:

```bash
python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-factory-plan.json \
  --stage pre-physics-industry \
  --executor-fixture tests/scenarios/planner-chemical-executors/fixture.lua \
  --overview
```

Run the scenario:

```bash
python tools/run_factorio_tests.py planner-chemical-executors -n auto
```
 The fixture
supplies declared recipe inputs, finite fuel, and controlled heat to separate
machines. Perishable fixture stock is delivered one recipe batch at a time. Its total
quantity remains finite. The fixture does not reset spoilage on inserted items.
It checks declared base cycles and guaranteed native-productivity
outputs. Fixture export also updates the scenario deadline from its native
cycle durations. Use a connected campaign scenario to measure the full material
and heat network, factory throughput, and elapsed progression time.

## Compare production paths

For local planetary industry, run each `industry-PLANET.json` configuration in
`tests/progression/planner`. Save each report as `industry-PLANET.json` in one
directory. These profiles exclude unavailable planetary science and use each
planet's disposal rules, including solid disposal into lava on Vulcanus.
Compare the reports with:

```bash
python tools/compare_factorio_industry.py \
  --config tests/progression/planner/planet-industry-comparison.json \
  --plan-directory /tmp --output /tmp/industry-comparison.json
```

Counts include labs and extraction. Each planet supplies the six common science
packs; Vulcanus also supplies metallurgic science and Fulgora supplies EM science
at the same rate. These are production-capacity comparisons, not equal research
budgets or elapsed campaign times.

```bash
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/vulcanus-quenching.json \
  --output /tmp/vulcanus-quenching.json \
  --comparison-output /tmp/vulcanus_quenching_plan.md --overview
```

The optional `comparison` object names a `title` and a `materials` list. Each
stage must have one target product, or `comparison.product` must select a target. `--comparison-output` reports the target rate, process machines,
active machine equivalents, gross material input, fuel, heat, and construction
status. Use this report for non-science products. Gross input includes material
circulation; it is not net extraction. The solver minimizes active machine time,
so a selected route can have more rounded stations than another route.

## Size research supply by science type

```bash
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/vulcanus-science-scale.json \
  --output /tmp/vulcanus-science-scale.json \
  --science-output /tmp/vulcanus_science_scale.md --overview
python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-science-scale.json --field science_analysis.budgets
python tools/plan_factorio_factory.py \
  --read-plan /tmp/vulcanus-science-scale.json --field science_analysis.production_lines
```

`science_analysis` declares `research_roots` by boundary name, `factory_stages`,
`packs`, comparison `rates`, and supply-window `hours`. The query separates direct
research closure from the research needed by selected production and construction
recipes. It reports totals, supply times, required rates, and the ten largest
technology costs per pack. Production rows include boxed producers and unpackers.
The Markdown report uses rates 60 and 120 and supply windows 4 and 8 hours; include
these comparison points in the configuration when using `--science-output`.
Standalone pack factories omit labs when they cannot supply the required research.
Do not add their station counts to estimate a factory that shares co-products.

## Nauvis and Vulcanus comparison

Use `tests/progression/planner/nauvis-science-scale.json` for the Nauvis
boundary. Set `electric_grid: true` to declare externally supplied electricity.
The planner reports active electric demand and drain for rounded installed
stations. It does not count generation, storage, or distribution. This is a
continuous average load model; it does not resolve synchronized machine peaks.
Electric labs and ore miners use resolved energy and speed values. Mining that
requires fluid fails until a fluid-input contract is implemented. A stage can
set `machines` to replace the contract executor catalog.

Both planet configurations subtract the same pneumatic technology prerequisite
closure. The comparison therefore measures the same remaining research. It does
not measure Nauvis progression from a new game.

```bash
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/nauvis-science-scale.json \
  --output /tmp/nauvis-science-scale.json --overview
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/vulcanus-science-scale.json \
  --output /tmp/vulcanus-science-scale.json --overview
python tools/compare_factorio_factory_plans.py \
  --config tests/progression/planner/planet-science-comparison.json \
  --first-plan /tmp/nauvis-science-scale.json \
  --second-plan /tmp/vulcanus-science-scale.json \
  --output /tmp/planet-science-comparison.json \
  --markdown-output /tmp/planet_science_comparison.md
python tools/plan_factorio_factory.py \
  --read-plan /tmp/nauvis-science-scale.json --stage first-physics \
  --executor-fixture tests/scenarios/planner-nauvis-physics-executors/fixture.lua \
  --field name
python tools/run_factorio_tests.py planner-nauvis-physics-executors -n auto
```

The Nauvis executor fixture supplies a declared electric generator interface.
The base game's tertiary electric interface cannot supply surge machines.
This test checks recipe execution, not connected factory throughput or electric
peak demand.


## Local tier 2 science

Set `prototype_overlay` to a repository JSON file to add candidate prototypes.
The planner uses the prerequisite checker's additive overlay loader. It refuses
to replace resolved prototypes and records the overlay hash in plan provenance.
Candidate recipes are assumed available. An overlay does not prove technology
unlock timing or Factorio runtime execution. Executor export rejects overlay
plans so that a hypothetical recipe cannot be presented as a shipping test.

The local tier 2 recipes are shipping prototypes. Their inspection contract
checks ordinary and boxed recipes. The capacity configurations force local tier 2
science on Vulcanus and ordinary tier 2 science on Nauvis. Supply and construction
use the declared pre-physics catalog. The second Nauvis configuration changes
solid extraction to small miner 2. The additive overlay interface remains
available for separate hypothetical experiments.

```bash
python tools/analyze_factorio_prereqs.py \
  @tests/progression/planner/science-tier2-inspection.args
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/vulcanus-science-tier2.json \
  --output /tmp/vulcanus-tier2.json --overview
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/nauvis-science-tier2.json \
  --output /tmp/nauvis-tier2.json --overview
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/nauvis-science-tier2-miners.json \
  --output /tmp/nauvis-tier2-miners.json --overview
python tools/compare_factorio_factory_plans.py \
  --config tests/progression/planner/science-tier2-comparison.json \
  --first-plan /tmp/nauvis-tier2.json --second-plan /tmp/vulcanus-tier2.json \
  --output /tmp/tier2-comparison.json \
  --markdown-output /tmp/science_tier2_experiment.md
python tools/compare_factorio_factory_plans.py \
  --config tests/progression/planner/science-tier2-miners-comparison.json \
  --first-plan /tmp/nauvis-tier2-miners.json --second-plan /tmp/vulcanus-tier2.json \
  --output /tmp/tier2-miners-comparison.json \
  --markdown-output /tmp/science_tier2_miners.md
```

Comparison reports can omit `research_stage` for capacity experiments.
`machine_detail_stage` selects installed machine counts at `detail_rate`.
`materials` selects gross recipe-input rates. `combined_stage` and
`independent_stages` compare a shared flow with the sum of separate lines.
A shared flow can have more rounded stations because the solver minimizes
active machine time. Do not describe either count as the integer minimum.


The Vulcanus balance tables are in `docs/validation/vulcanus.md`.
Use `--update-vulcanus-doc docs/validation/vulcanus.md` with the tier 2 comparison
command to replace its marked capacity table. Use the same option with the
factory planner and `vulcanus-science-scale.json` to refresh the marked physics
tables. Each updater requires one ordered marker pair and preserves other text.
Full JSON and detailed Markdown reports are disposable build outputs.

## Fixed starter inventory

Use the bootstrap planner for batches that share a fixed fleet and one android:

```bash
python tools/plan_factorio_bootstrap.py \
  --config tests/progression/planner/fulgora-bootstrap-timing.json \
  --output /tmp/fulgora-bootstrap-timing.json --table
```

The configuration declares placement-item counts, arrival research, independent
batch targets, finite final-fluid buffers, and sensitivity cases. Research targets
include prerequisite costs after the arrival closure. Production retains arrival
recipes unless `boundary.technologies` declares a later recipe boundary.
Solid surplus is stored; the report gives its stack count.
`buffer_allocation` maps each fluid to tank entity names and integer counts;
for example, `{"nullius-water": {"nullius-small-tank-1": 2, "storage-tank": 1}}`.
Tank capacities come from resolved prototypes.
`expected_recipes` opts named independent random outputs into mean-yield analysis.
All other uncertain outputs use the guaranteed policy. Exact prerequisite
manifests still reject probability. Mean-yield work is not expected completion time.

The solver minimizes elapsed work subject to shared machine capacity and material
balance. It allows fractional crafts and immediate recipe changes. It does not
schedule startup, use newly produced machines, or measure placement and lightning.
The android uses solid recipes in its resolved crafting categories. No inventory
items are consumed from the starter kit. Fluid limits apply to final surplus,
not peak inventory; a feasible result is not a finite-inventory runtime proof.

Read a saved result with `--read-plan PATH`, `--target NAME`, `--case NAME`, and
`--field FIELD`. Useful fields are `bottlenecks`, `stored_surplus`, `machine_work`,
and `research`. Pass `--table` for the compact timing table. Pass
`--update-fulgora-doc docs/validation/fulgora.md` to refresh its marked table.
Run `python -m unittest discover -s tests -p 'test_plan_factorio_bootstrap.py'`
after solver changes. The vent coverage scenario supplies the survey yield cases.

Set a case's `expected_output_amount` to a positive integer to compare
absolute successful-drop amounts in the named `expected_recipes`. The calculation retains
probability, craft time, and input amounts, and covers ordinary and boxed recipes.
The report marks changed yields as hypothetical. Gameplay prototypes are unchanged.
Use `--compare-cases 1x-recovery-starter 2x-recovery-starter starter 4x-recovery-starter`
for the recovery comparison. It reports production work, not research completion.

## EM science batch comparison

`fulgora-em-capacity.json` compares final assembly at 30, 60, and 120 packs/min.
`fulgora-em-bootstrap.json` compares 12-pack batches with the supplied fleet.
Both files are in `tests/progression/planner/`. Candidate recipes are additive
hypotheses; the basic stage uses the shipping recipe.

The bootstrap planner accepts `machine_modes`, a map from a supplied fleet item
to its entity mode. The mode must use the same build item. All supplied machines
of that item use the selected mode. It also accepts `prototype_overlay` and
records its hash. Neither option supplies extra machines or materials.

```bash
python tools/plan_factorio_factory.py \
  --config tests/progression/planner/fulgora-em-capacity.json \
  --output /tmp/fulgora-em-capacity.json --overview
python tools/plan_factorio_bootstrap.py \
  --config tests/progression/planner/fulgora-em-bootstrap.json \
  --output /tmp/fulgora-em-bootstrap.json --compare-cases starter half-power-duty
```

## Fulgora through physics

`fulgora-science-scale.json` checks local physics, the preceding science factory,
an isolated climatology line, local tier-2 overcharged assembly, and a
supplied-boric-acid reference at
30, 60, 120, and 240 packs/min. Borate leaching closes the local material route;
checkpoint completion remains a separate contract.
`expected_recipes` permits mean independent drops only for the named crude
filtration recipes. All other uncertain outputs retain the guaranteed policy.
The report separates expected-output recipes from guaranteed-output recipes.
Research budgets do not prove checkpoint completion. Infeasible production
stages are listed in `science_analysis.infeasible_stages`.

```bash
python tools/plan_factorio_factory.py --config tests/progression/planner/fulgora-science-scale.json --output /tmp/fulgora-science.json --overview
python tools/analyze_fulgora_industry.py --plan /tmp/fulgora-science.json --output /tmp/fulgora-industry.json --table
python tools/analyze_fulgora_industry.py --read-report /tmp/fulgora-industry.json --output /tmp/fulgora-industry.json --stage first-physics --rate 60 --field machines
```

The industry report requires a fresh matching prototype dump. It reports gross
material flow, process stations, construction inputs, electric priorities, and
full-storage requirements. Installed power assumes every rounded station works
at once. Batteries cover primary and secondary consumers only. Tertiary machines
need generation. Ideal strike rates exclude clipped energy, grounding losses,
and charging congestion. A storage-gap input does not establish a storm interval.
The maintained conclusions are in `docs/PLANET_FULGORA.md`.
