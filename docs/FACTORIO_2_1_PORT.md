# Factorio 2.1 port

## Support policy

Nullius* supports Factorio 2.1 only. The minimum engine and dependency versions
are the dependencies in `nullius-star/info.json`; `REQUIREMENTS` in
`tools/factorio_package.py` must name the same minimums, since it rewrites them
into development packages. Older-engine fixtures stay only for historical comparisons and upgrades
from earlier releases.

## Engine behaviour

Rules the 2.1 port established for mod and scenario code:

| Area | 2.1 behaviour | Rule |
|---|---|---|
| Script disable | `LuaEntity.active` is read-only | Write `disabled_by_script` |
| Fluid access | `LuaEntity.fluidbox` is gone; name-based removal uses `extract_fluid` | Use `get_fluid_filter`/`set_fluid_filter` and the scenario `fluid-api.lua` |
| Crafter inventories | Assembler input inventory is `crafter_input` | Scenarios use `inventory-api.lua` |
| Recipe categories | Recipes carry a `categories` list | Read and write the list; planners treat categories as alternatives |
| Statistics | Flow and build statistics read the change on the next tick | Assert one tick after the change |
| Fluid buffers | Ingredient and product buffer multipliers default to 3 | Size pneumatic startup, starvation and throughput contracts with it |
| Void recipes | A recipe may have no results | Chimneys, outfalls and turbine vents have no output slot |
| Mirroring | Crafting machines use `use_mirroring` | Mirrored recipe ports follow the native flip axes |
| Hidden fluid connections | The hidden flag sits on each pipe connection | Set it per connection |
| Quality | Incompatible with Nullius*; Space Age still requires Recycler | Suppress generated recycling recipes and keep Nullius recovery recipes |
| Science packs | Labs still use tool durability | Packs stay tools |

## Dependencies

Bob's Logistics needs `tools/patch_boblogistics_tungsten.py`, which selects
Bob's tungsten technology when present and Space Age's otherwise. The tool
writes a separate patched archive and reports the source and patch hashes.

```bash
python tools/patch_boblogistics_tungsten.py --source /path/to/original/boblogistics.zip --output /path/to/staged/boblogistics.zip
python tools/test_boblogistics_tungsten.py --factorio /path/to/factorio --dependency-mod-directory /path/to/original/dependencies
```

Configurable Valves is registered in `data.lua` and `scripts/turbine.lua`; check
that contract against each new valves release. Its old keypad key bindings map
to `KP_MINUS` and `KP_PLUS`.

## Upstream progression review

Upstream fixes arrive by cherry-pick from `origin/2.1`. Nauvis follows upstream
for these changes.

| Upstream change | Decision | Local result |
|---|---|---|
| Boxing, `646d16f` | Adopted | Generated recipes preserve local recipe and research contracts. |
| Tank tiers, `1888803` | Adopted | Add Small Tank 3 and Medium Tank 4 at Plumbing 6. Large Tank 3 uses the new medium tanks. Saved machines keep the old recipe. |
| Hydrogen checkpoint, `365cea4`, `5cf1b74` | Rejected | Keep the current energy-storage checkpoint. |
| Diesel, `ad1c4b4`, `f4d01e8` | Adopted | Rename the fuel and containers. Add synthetic diesel and Hydrocarbon Combustion 3. Preserve saved fuel and fix excess fuel from canister flushing. |
| Solar thermal, `91ae21c`, `5ca89b1`, `3cd29bd`, `0bf3743` | Adopted | Use fluid-powered heat production and the upstream light curve. Keep same-tier neighbour connections. Set each collector's health from its tier. |
| Robot radar, `cd97b84` | Adopted | Remove radar coverage from hangars, relays, and chargers. |
| Assembler offsets, `dbf2b9d` | Adopted | Native layer offsets scale with the sprite, so small and large assemblers no longer sit slightly off-centre. |
| Arboriculture, `06a1836` | Adopted with approved tree placement and species changes | See below |
| Launcher ammunition, `b88d662` | Adopted with an approved save break | One slot holds 30 drones in tier 1 and 50 in tier 2; the automatic ammunition limit stays at 10. Loading removes ammunition from deleted slots; the first slot survives. No migration |

The fuel plans use shipping recipes and local material supply, including waste
processing, process energy and machine construction. Fulgora uses an external
grid. Only named probabilistic recipes use mean outputs. The plans exclude
layout, modules, beacons and startup scheduling.

```bash
REPORT_DIR=$(mktemp -d)
python tools/plan_factorio_factory.py --config tests/progression/upstream/fulgora-fuels.json --output "$REPORT_DIR/fulgora-fuels.json" --overview
python tools/plan_factorio_factory.py --config tests/progression/upstream/vulcanus-fuels.json --output "$REPORT_DIR/vulcanus-fuels.json" --overview
```

### Upstream help and presentation

- Import German translations from `origin/main`, Russian diesel and oil fixes,
  and the corrected cloning achievement text. Remove obsolete translated keys.
- Import the tips from `add82b4` and the path fix from `f2b59bf`. Adapt liquid
  disposal, power priorities, pump modes, and solar neighbours to Nullius*.
- Import cellulose icons (`29c7617`, `16ae155`), research icons (`0726476`), and
  checkpoint number formatting (`a387b14`). Checkpoint requirements stay the same.
- Import the repaired menu saves and the train and early-power scenes
  (`7f824cf`, `da605b3`, `968858b`).

`tools/check_factorio_help.py` checks tip links and German keys against resolved
prototypes. `tools/check_factorio_simulations.py` runs the saved scenes in the
native simulation environment on a private virtual display; it covers scene
loading, initialization and 60 ticks, not factory throughput.

### Arboriculture measurement

Against the previous code, 17 of 40 comparisons changed: 64 trees changed species,
and 124 positions were replaced. The new code queries 16 climate samples once per
effect and interpolates at tree positions. The previous code queried the selected
nearby tile exactly. Changed planting decisions also change later random draws
and positions.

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
the corresponding instrumented forest. The approved port accepts these differences
for faster planting.

```bash
python tools/assess_arboriculture.py --output "$REPORT_DIR/arboriculture.json" --overview
python tools/assess_arboriculture.py --baseline-ref 516046c --output "$REPORT_DIR/arboriculture.json" --overview
```

The contract and compact results are in `tests/experiments/arboriculture*.json`.

Keep the declared optional-mod integrations and exclude replacement forks. GCKI
changes require a tested 2.1 package. Optional integration checks use contract
fixtures where the external package is absent.
