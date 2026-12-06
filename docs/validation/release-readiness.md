# Release audit, 2026-12-06

**Hold publication.** The full package check passed on Factorio 2.1.25. The package still
uses the version and changelog of the tagged release. The publisher can replace that release.
Four dependency minimums also refer to packages for Factorio 2.0.

| Audit range | Value |
|---|---|
| Last Nullius* release | Annotated tag `v0.0.7`, commit `94a97cd7`, 2026-11-10. The tag on the fork and the local release manifest agree. |
| Tested commit | `69734f73`. The range contains 106 commits and changes 605 files, including 100 under `nullius-star/`. |
| Upstream | The upstream `main` and `2.1` branches still point to `ea449208` and `5256360d`, both dated 2026-10-28. |

## Changes for players

| Area | Change since 0.0.7 |
|---|---|
| Gleba | A probe opens the planet. Players harvest microbial mats, make their first fuel by hand and run machines on nutrient goop. Local factories can make ordinary science packs and launch a rocket. Gleba robots float on grown bladders, never need a charge and sometimes fail. New in-game tips explain nutrient machinery, culture, waste and robots. |
| Biology | Gleba cultures supply the biology tree. Players breed plant and animal lines, sequence genomes and deploy organisms on Nauvis. Living stock spoils, including boxed stock. Existing biology factories need fresh supplies. |
| Research and resources | Gleba joins radio astronomy. Tailings bioleaching recovers metals. Repeatable research raises metal and harvest yields. Map settings include controls for Gleba rock and mats. Carbothermic sodium runs in ordinary furnaces on any planet. |
| Other planets | Vulcanus and Fulgora research now controls planet recipes. Mining checkpoints accept molten blooms. Barrel recycling returns iron. The mod removes its SafeFill and Train Upgrader integrations. |

## Open findings

| Finding | Evidence | Release condition |
|---|---|---|
| The next package has the same identity as the released ZIP | The dry run accepted version 0.0.7. In a temporary directory, `publish_release` replaced a copy of the tagged ZIP and its manifest with the audit build under the same name. The original release pair is intact. See the hashes below. | Set a new version, add the player changelog, declare release maturity and the supported endpoint, then run the gate on that commit. Reject a release tag that points to another commit and protect an existing release pair from replacement with a different build. |
| Four declared dependency minimums fail on 2.1 | Factorio 2.1.25 rejected Alien Biomes 0.7.4 and Angels refining, smelting and petrochem graphics 2.0.0, 2.0.0 and 2.0.1. Each archive requires Factorio 2.0. The associated Alien Biomes graphics 0.7.1 has the same restriction. | Set and test 2.1-compatible minimums. The passing installations used Alien Biomes 0.8.1 with graphics 0.8.0, Angels refining 2.1.0, smelting 2.1.1 and petrochem 2.1.0, Bob logistics 3.0.2 with library 3.0.1, and Configurable Valves 2.0.2. The optional package combinations still need separate tests. |

| ZIP named `nullius-star_0.0.7.zip` | SHA-256 |
|---|---|
| Tagged release | `cc5a2536feabb06ae8de57552cbde760cc8f6e762c684b334a62987648026a3a` |
| Audit build | `11d173bed06dffd5066379783d461221a0fac7b2159ac75b8299128881753d6e` |

## Resolved findings

| Finding | Resolution |
|---|---|
| The local prototype dump included test machines with unrestricted recipe categories | The prerequisite checker now dumps the shipped prototypes. The release gate runs the research and progression checks against the packaged mod. |
| The probe opens Gleba before the player can start cultivation | `gleba-shared-body` passed 265 assertions. The player can visit Gleba and return to Nauvis while research continues. Nutrient Technology unlocks the first handcraft. The local cultivation tests start with Nutrient Technology. |
| Sodium Processing and Bulk Alkali Processing unlocked carbothermic sodium before a suitable furnace was available | Ordinary medium and large furnaces now run the loose and boxed recipes, respectively. Both Nauvis contracts passed at their unlocks. |
| The research change check missed the Gleba robot recipes | The robotics contract pins the bladder, frame and robot recipes. The changed-research check passed against 0.0.7. |
| Clockwork logistics could not fill a platform request on Gleba | Gleba robots filled the nutrient silo. The rocket launched automatically and the hub received all 10 Gleba rock at tick 7,020. The test starts with a platform in orbit. [Robot validation](gleba.md#robots) |

## Gleba cargo flight

| Check | Result |
|---|---|
| Local equipment | At Orbital Construction, Gleba Robotics and Biogeochemistry, the [equipment contract](../../tests/progression/gleba-orbital-equipment.args) found 253 production steps for 17 targets. The targets include the starter pack, thruster, loose and boxed hydrogen canisters, solar panel, silo, rocket, robot, Hangar 2 and storage chest. The raw resources were Gleba rock and mat samples. The contract uses the declared bootstrap machines and nutrient goop. All targets closed without extra research or electricity. |
| Flight | A headless audit fixture started with a platform above Gleba and finite cargo in its hub. It built the ship, reached Nauvis at tick 6,960, delivered 10 Gleba rock, and returned 35 empty canister boxes to Gleba by tick 13,620. It made propellant on board. All 28 assertions passed. The fixture stopped the chemical plant on return and let the output inserter finish before counting the boxes. |
| Campaign boundary | The equipment check assumes research. The flight starts with supplies in orbit. The [local campaign](../PLANET_GLEBA.md#from-local-labs-to-space-logistics) specifies only the probe at transfer. At the probe boundary, the first wild culture handcraft needs 17 more technologies, including three checkpoints. At Nutrient Technology, it needs zero more. To test continuous local play, settle the starting research, earn the later research locally, and launch the platform and supplies from the surface factory. |

## Package validation

| Check | Result at `69734f73` |
|---|---|
| Full gate | Factorio 2.1.25, 6 min 32.2 s, dry run. Strict prototype load, map creation and reload, locale, menu and tip simulations, and Fulgora bootstrap passed. |
| Unit tests and scenarios | 277 Python tests passed. All 309 packaged scenarios passed in 6 min 6.5 s, including the multiplayer cases. |
| Progression | All 229 release contracts passed. The research tree had 625 technologies and zero violations. The changed-research check covered 77 changed technologies and one removal. |
| Save upgrades | The gate passed all seven fixtures from 0.0.1 through 0.0.7. A separate 0.0.7 upgrade used the same mod files with a temporary version of 0.0.8. The upgraded save reloaded with its probe bodies, beacon fields, machine recipes, planet research, and biology unlocks. |
| Minimum engine | Official 2.1.20 headless build 87512 loaded the audit ZIP with the installed 2.1 dependencies. Strict prototype load, seed-0 map creation and a 10-tick save reload passed. All 229 progression contracts passed on the 2.1.20 dump. The robot, platform request, planet tips and sodium scenarios passed 264, 14, 120 and 202 assertions, respectively. |
| Dependency diagnostics | On 2.1.20, Bob logistics 3.0.2 tried to add the missing `bob-tungsten-processing` prerequisite to `bob-robots-3` and `bob-repair-pack-5`. Bob library logged both calls. A runtime check confirmed that both technologies are disabled and hidden for the player. |

Run the equipment check from the repository root.

```bash
python tools/analyze_factorio_prereqs.py @tests/progression/gleba-orbital-equipment.args
```

Run the same package checks with the 2.1.25 installation and the historical
engines for the tagged saves.

```bash
python tools/build_release.py --dry-run -n auto \
  --upgrade-factorio "$FACTORIO_2_0_77" --upgrade-dependency-mod-directory "$MODS_2_0" \
  --upgrade-factorio-2-1 "$FACTORIO_2_1_19_TARBALL"
```
