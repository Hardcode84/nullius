# Release audit, 2026-12-06

The last Nullius* release was `v0.0.7` at `94a97cd7`. The audit covered the
102 commits through `059a0a48`. They changed 597 files, including 95 in the
mod. Hold the next release: the research tree check fails on two sodium
unlocks, the package still carries the released version and changelog, and
the release builder can replace a tagged archive. The documented Gleba
campaign also has one progression gap.

## Changes for players

| Area | Change since 0.0.7 |
|---|---|
| Gleba | A probe opens the planet. Players harvest microbial mats, make their first fuel by hand and run machines on nutrient goop. Local factories can make ordinary science packs and launch a rocket. Gleba robots float on grown bladders, never need a charge and sometimes fail. |
| Biology | Gleba cultures supply the biology tree. Players breed plant and animal lines, sequence genomes and deploy organisms on Nauvis. Living stock spoils, including boxed stock. Existing biology factories need fresh supplies. |
| Research and resources | Gleba joins radio astronomy. Tailings bioleaching recovers metals. Repeatable research raises metal and harvest yields. Map settings include controls for Gleba rock and mats. |
| Other planets | Vulcanus and Fulgora research now controls planet recipes. Mining checkpoints accept molten blooms. Barrel recycling returns iron. The mod removes its SafeFill and Train Upgrader integrations. |

## Open findings

| Finding | Evidence | Release condition |
|---|---|---|
| Sodium Processing and Bulk Alkali Processing unlock recipes too early | `check_research_tree.py` on the packaged prototypes reports `planet_unlocks`: `nullius-carbothermic-sodium` at Sodium Processing and `nullius-boxed-carbothermic-sodium` at Bulk Alkali Processing run only on Gleba and Vulcanus, and neither research opens either planet. The release gate fails on it. | Preserve independent routes on Gleba and Vulcanus. At each unlock, require access to a planet with a usable executor. Check both the loose and boxed recipes. |
| The documented landing starts before the first handcraft | With only Gleba probe research and its prerequisites, the landing contract needs 17 more technologies for `nullius-isolate-wild-culture`. They include the limestone, plumbing and compressed nitrogen checkpoints. With Nutrient Technology, it needs zero more. | State Nutrient Technology as the departure requirement in the campaign and player instructions, or supply and test a way to start from the probe alone. |
| The package still has the released version | `info.json` and the changelog say 0.0.7, the tagged version. The dry run accepted it. `publish_release` links an existing archive aside and replaces it, so a build at 0.0.7 would overwrite the tagged ZIP name. | Set the next version, write the player changelog, and run the complete gate on that commit. Refuse a version that has a tag, and refuse to replace an existing archive. |

## Resolved findings

| Finding | Resolution |
|---|---|
| Local checks built their prototype dump with the test-support mod, whose test machines run gameplay recipe categories without surface conditions. On that dump the research tree check passed while the packaged prototypes failed it, and contracts, the checkpoint audit and the planner saw machines the release does not ship | `analyze_factorio_prereqs.py` dumps without test support. The local research tree check now reports the same sodium violations as the gate; all 227 contracts and the Gleba checkpoint audit still pass on the corrected dump |
| `gleba-robotics.args` did not count as coverage for the research change check, which credits only pinned or crafted recipes | The contract pins the bladder, frame and robot recipes; the check passes against 0.0.7 with 77 changed technologies and one removed |
| The first local Gleba platform request could not run as designed: clockwork robots, roboports and primitive storage chests cannot be placed on Gleba, and the Gleba silo scenario called `launch_rocket()` directly | [Gleba robots](../PLANET_GLEBA.md#robots) replace clockwork logistics on Gleba. `gleba-robot-platform-request` has Gleba robots load the nutrient silo for a platform request; the silo launches without a script call ([validation](gleba.md#robots)) |

## Validation

| Check | Result |
|---|---|
| Engine | Factorio 2.1.25 with the installed required dependencies. This audit did not exercise the declared minimum 2.1.20 or the optional-mod matrix. |
| Gate | `build_release.py --dry-run` passed checkout and metadata, the Python unit suite and the deterministic archive, then failed packaged validation only on the research tree and research change checks; no archive was published. |
| Scenarios | 309 of 309 passed in 6 min 4.7 s on the packaged mod. |
| Progression contracts | 227 of 227 pass. |
| Changed research | After the contract pins, every changed unlock is covered against the 0.0.7 prototypes: 77 changed technologies, one removed. |
| Research tree | Two `planet_unlocks` violations, the sodium finding; no other violation. |
| Save upgrades | Passed in the gate for the tagged saves, with the historical engines below. |

Run the same package checks with the 2.1.25 installation and the historical
engines for the tagged saves.

```bash
python tools/build_release.py --dry-run -n auto \
  --upgrade-factorio "$FACTORIO_2_0_77" --upgrade-dependency-mod-directory "$MODS_2_0" \
  --upgrade-factorio-2-1 "$FACTORIO_2_1_19_TARBALL"
```

Use the same resolved prototypes for both landing checks. The first command
reports the missing technologies. The second passes.

```bash
python tools/analyze_factorio_prereqs.py --data-raw "$PACKAGED_DUMP" \
  @tests/progression/gleba-landing-boundary.args \
  --technology nullius-probe-gleba --craft nullius-isolate-wild-culture
python tools/analyze_factorio_prereqs.py --data-raw "$PACKAGED_DUMP" \
  @tests/progression/gleba-landing-boundary.args \
  --technology nullius-nutrient-technology --craft nullius-isolate-wild-culture
```
