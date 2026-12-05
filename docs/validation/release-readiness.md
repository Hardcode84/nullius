# Release audit, 2026-12-05

The last Nullius* release was `v0.0.7` at `94a97cd7`. The audit covered the
96 commits through `2cae7663`. They changed 576 files, including 91 in the
mod. Hold the next release until the research check passes and the release
has its own version and changelog. The documented Gleba campaign also has
two progression gaps.

## Changes for players

| Area | Change since 0.0.7 |
|---|---|
| Gleba | A probe opens the planet. Players harvest microbial mats, make their first fuel by hand and run machines on nutrient goop. Local factories can make ordinary science packs and launch a rocket. |
| Biology | Gleba cultures supply the biology tree. Players breed plant and animal lines, sequence genomes and deploy organisms on Nauvis. Living stock spoils, including boxed stock. Existing biology factories need fresh supplies. |
| Research and resources | Gleba joins radio astronomy. Tailings bioleaching recovers metals. Repeatable research raises metal and harvest yields. Map settings include controls for Gleba rock and mats. |
| Other planets | Vulcanus and Fulgora research now controls planet recipes. Mining checkpoints accept molten blooms. Barrel recycling returns iron. The mod removes its SafeFill and Train Upgrader integrations. |

## Open findings

| Finding | Evidence | Release condition |
|---|---|---|
| Sodium Processing and Bulk Alkali Processing unlock recipes too early | The research tree check found two violations. Loose and boxed carbothermic sodium run only on Gleba and Vulcanus. Neither research opens either planet. | Preserve independent routes on Gleba and Vulcanus. At each unlock, require access to a planet with a usable executor. Check both the loose and boxed recipes. |
| The first local Gleba platform request cannot run as designed | On cleared concrete, Factorio rejected manual placement of the clockwork roboport, clockwork logistic robot and primitive storage chest on Gleba. It accepted all three on Vulcanus. Their minimum ambient temperature is 100. The surfaces have values of 25 and 200. The Gleba silo scenario calls `launch_rocket()` directly. | To claim local orbital cargo, supply a local unlock, a construction route and equipment that works on Gleba. Verify that robots deliver local cargo to a real platform request. The tested silo endpoint is a rocket launch. |
| The documented landing starts before the first handcraft | With only Gleba probe research and its prerequisites, the landing contract needs 17 more technologies for `nullius-isolate-wild-culture`. They include the limestone, plumbing and compressed nitrogen checkpoints. With Nutrient Technology, it needs zero more. | State Nutrient Technology as the departure requirement in the campaign and player instructions, or supply and test a way to start from the probe alone. |
| The package still has the released version | Both the package and changelog say 0.0.7. The builder accepted a different ZIP with the same name as the tagged ZIP. Its publication step can replace the archive and manifest at that name. | Set the next version, write the player changelog, and run the complete gate on that commit. Protect the tagged artifacts from replacement by a different commit. |

## Validation

| Check | Result |
|---|---|
| Engine | Factorio 2.1.25, build 88022, with the installed required dependencies. This audit did not exercise the declared minimum 2.1.20 or the optional-mod matrix. |
| Repository and packaged mod | The Python unit suite, deterministic archive step, strict prototype load, map creation and reload, locale audit, menu and tip simulations, and Fulgora bootstrap check passed. |
| Scenarios | 307 of 307 passed in 6 min 4.9 s, including 24 multiplayer cases. |
| Progression contracts | After the manifest correction, all 226 passed against the packaged prototypes. |
| Changed research | The first run reported three uncovered Tailings Bioleaching recipes. Adding the existing contract to the release list cleared all three. The comparison reported 76 new technologies or technologies with changed direct prerequisites, and one removed technology. |
| Save upgrades | The 0.0.1 through 0.0.5 fixtures expected Vulcanus recipes but omitted Pneumatic Technology. Adding it to the fixture forces preserved all recipe assertions. All seven tagged saves loaded and reloaded on 2.1.25 with a temporary package marked 0.0.8. The 0.0.7 fixture also checks the force that lacks the planet research. |

The package used for the upgrade check differed from the audited mod only
in its version. The official 0.0.7 ZIP has SHA-256
`cc5a2536feabb06ae8de57552cbde760cc8f6e762c684b334a62987648026a3a`.
The dry run at `2cae7663` built a ZIP with SHA-256
`bffd17bae830ebd339296080e37a83597e1373e021cee659c51c1f6084ad2da2`.

Run the same package checks with the 2.1.25 installation and the historical
engines for the tagged saves.

```bash
python tools/build_release.py --dry-run -n auto \
  --factorio "$FACTORIO_2_1_25" --dependency-mod-directory "$MODS_2_1" \
  --upgrade-factorio "$FACTORIO_2_0_77" --upgrade-dependency-mod-directory "$MODS_2_0" \
  --upgrade-factorio-2-1 "$FACTORIO_2_1_19"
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
