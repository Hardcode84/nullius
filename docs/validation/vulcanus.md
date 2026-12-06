# Vulcanus measurements

Scenarios, progression contracts and release checks are the pass/fail record.
This file keeps planner measurements and the commands that regenerate them.

## Tier 2 capacity

<!-- tier2-capacity:start -->

| Line | Packs/min each | Nauvis stations | Vulcanus stations | Nauvis electric MW | Vulcanus fuel gas/min | Vulcanus heat MW |
|---|---:|---:|---:|---:|---:|---:|
| geology | 120 | 61 | 55 | 9.96 | 15,634 | 2.76 |
| geology | 240 | 96 | 71 | 19.69 | 31,268 | 5.51 |
| climatology | 120 | 48 | 35 | 14.93 | 27,592 | 0.88 |
| climatology | 240 | 85 | 55 | 29.57 | 55,185 | 1.76 |
| combined | 120 | 88 | 77 | 22.91 | 39,684 | 3.32 |
| combined | 240 | 156 | 109 | 45.46 | 79,368 | 6.63 |
<!-- tier2-capacity:end -->

The comparison permits all pre-physics supply recipes and the declared machine
catalog. It measures industrial capacity, not the equipment available at the
instant the Vulcanus tier 2 recipes unlock. Nauvis uses second-tier solid miners
and first-tier gas extractors. Both planets use ordinary and boxed tier 2 science
routes. Each science is supplied at the stated rate in a combined row.

Nauvis receives external electricity. Its generator, accumulator and electric
distribution counts are excluded. Vulcanus includes fuel-gas production. Process
heat demand is internal heat delivery, not a separate fuel addition. Both exclude
belts, pipes, inserters, storage, and a placed layout. Counts include extraction
and separate rounded stations for each recipe. No modules, beacons or research
productivity bonuses are applied; native machine effects are included.

The solver minimizes active machine time, not integer station count. It can
select a shared route with more rounded stations than separate factories.
Nauvis can use 88 stations as independent lines at 120/min, versus 93 in the
combined active-time solution. Vulcanus can share support production in 86
stations at that rate. These are feasible configurations, not integer minima.

Glass can use a simple silica route or a more efficient bulk route that also
needs alumina, lime, soda ash and sodium sulfate. That bulk route adds several
low-duty stations to Vulcanus geology. Climatology avoids large wastewater
production: its independent local chain at 120/min consumes 400 water/min and
2,400 nitrogen/min, compared with 12,000 wastewater/min and 24,000 nitrogen/min
for Nauvis climatology 2. These are gross recipe inputs, including circulation.

## Physics capacity and research time

<!-- physics-capacity:start -->

| Packs/min each | Stations | Labs | Fuel gas/min | Process heat MW | Supply hours | Scheduled hours |
|---:|---:|---:|---:|---:|---:|---:|
| 60 | 954 | 40 | 540,685 | 111.70 | 16.571 | 16.623 |
| 120 | 1631 | 80 | 1,081,370 | 223.41 | 8.285 | 8.311 |
| 240 | 2996 | 160 | 2,162,739 | 446.81 | 4.143 | 4.156 |

Research for the 120/min factory, including selected recipe and construction unlocks:

| Science | Required packs |
|---|---:|
| nullius-chemical-pack | 48,272 |
| nullius-climatology-pack | 58,444 |
| nullius-electrical-pack | 52,348 |
| nullius-geology-pack | 59,654 |
| nullius-mechanical-pack | 56,842 |
| nullius-metallurgic-pack | 1,410 |

Largest geology and climatology research costs:

| Science | Technology | Packs |
|---|---|---:|
| nullius-geology-pack | nullius-land-fill-4 | 3,200 |
| nullius-geology-pack | nullius-geothermal-power-2 | 1,800 |
| nullius-geology-pack | nullius-mining-productivity-14 | 1,200 |
| nullius-climatology-pack | nullius-solar-thermal-power-2 | 1,500 |
| nullius-climatology-pack | nullius-physics | 1,200 |
| nullius-climatology-pack | nullius-empiricism-4 | 1,100 |
<!-- physics-capacity:end -->

The first-physics plan supplies seven science types, including physics and local
metallurgic science. It includes reserved labs. Research starts after the
pneumatic technology prerequisite closure. Shared research on another planet
reduces the remaining budget. Supply bounds assume all configured lines and labs
are available at time zero. Checkpoints and research triggers are assumed complete
when reached. These times do not measure wreck-to-physics player completion.

Heat assumes continuous duty and ideal delivery. Extraction assumes the declared
geyser yield and does not prove site availability on a particular map. Startup
reachability is separate from proof that the finite seed stock can commission the
whole factory. Construction flow is a fractional batch bound, not a build schedule.

## Regenerate

```bash
python tools/plan_factorio_factory.py --config tests/progression/planner/vulcanus-science-tier2.json --output /tmp/vulcanus-tier2.json --overview
python tools/plan_factorio_factory.py --config tests/progression/planner/nauvis-science-tier2-miners.json --output /tmp/nauvis-tier2.json --overview
python tools/compare_factorio_factory_plans.py --config tests/progression/planner/science-tier2-miners-comparison.json --first-plan /tmp/nauvis-tier2.json --second-plan /tmp/vulcanus-tier2.json --output /tmp/science-comparison.json --update-vulcanus-doc docs/validation/vulcanus.md
python tools/plan_factorio_factory.py --config tests/progression/planner/vulcanus-science-scale.json --output /tmp/vulcanus-science.json --update-vulcanus-doc docs/validation/vulcanus.md --overview
```
