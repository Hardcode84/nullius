---
name: factorio-mod-release
description: Build, validate, and locally tag a Factorio mod release ZIP from this repository. Use when preparing, cutting, or auditing a release artifact; do not use for ordinary feature validation or uploading releases.
---

# Factorio Mod Release

Run from the repository root. Do not discard or overwrite user changes to make
the checkout clean. Stop after producing the validated ZIP and manifest and
creating the local tag. Do not upload the archive, publish a portal release, or
push the tag.

## Release contract

| Field | Assertion |
|---|---|
| Mod identity | `info.json`, archive name, and archive root agree |
| Version | Numeric `major.minor.patch` |
| Git tag | Annotated `v<version>` tag resolves to the commit recorded in the release manifest |
| Maturity | Alpha, beta, or stable status is declared |
| Playable endpoint | Last supported progression boundary is declared |
| Save lineage | Supported and unsupported upgrade paths are declared |
| Multiplayer | Support is declared only when server/client validation passes |
| Factorio version | Declared version is included in the tested version matrix |

## Changelog policy

Include only changes that players can observe in the released mod in
`nullius-star/changelog.txt`.

- Include gameplay features, balance changes, bug fixes, graphics, interface
  changes, translations, and changes to performance or supported saves and mods.
- Describe the effect on the player. For a fix, name the affected action and
  the corrected behavior.
- Exclude tests, test results, documentation, development tools, build and
  release scripts, code cleanup, and internal refactoring.
- If an internal change also changes player behavior, describe only that
  behavior. Do not add the implementation or validation work as separate entries.
- Do not copy the commit list into the changelog. Omit changes with no effect
  on players. Keep validation results in the release report or manifest.
- Mention save compatibility in release notes only when a breaking change
  affects existing saves. Do not announce routine compatible upgrades.

Review each entry before the candidate gate. The version check does not check
whether an entry belongs in the changelog.

## Candidate gate

Require a clean checkout, then run:

```bash
python tools/build_release.py -n auto
```

The only release target is Factorio 2.1, at the `base` minimum in `info.json`. Select matching
`--factorio` and `--dependency-mod-directory` paths. Use `--upgrade-factorio`
and `--upgrade-dependency-mod-directory` for historical 2.0 fixtures. Use
`--upgrade-factorio-2-1` when the 0.0.4 fixture needs its original 2.1 engine.
The prior payload stays unchanged.

The command must pass every gate and produce a ZIP plus JSON manifest.

| Gate | Assertion |
|---|---|
| Checkout | No tracked or untracked changes |
| Metadata | Name, Factorio version, dependencies, and numeric mod version are valid |
| Changelog | First `Version` equals `info.json` version |
| Unit tests | Every repository unit test passes |
| Payload | Every archive member is a tracked regular file under `<mod-name>/` |
| Payload safety | No executable, script, cache, secret, or parent-directory archive entry |
| Reproducibility | Stable file ordering, timestamp, permissions, and compression |
| Dependency isolation | Exactly one installed archive for each tested dependency |
| Prototype load | Exact release ZIP loads with `--check-unused-prototype-data` |
| Prototype strictness | No unused prototype-data warnings |
| New game | Exact release ZIP creates a fixed-seed map |
| Save/load | New map reloads and advances ticks |
| Progression | Every declared progression contract passes against packaged prototypes |
| Locale | Resolved prototype locale audit has zero findings |
| Scenarios | Headless and optional graphical scenarios pass against the packaged mod |
| Simulations | The graphical client runs the packaged menu and tip scenes |
| Output | ZIP and JSON manifest contain matching name, version, commit, size, and SHA-256 |

A failed gate blocks tagging. Investigate the exact failure, fix the cause,
and rerun the candidate gate. Continue routine fixes within the release task.
Stop only when a concrete blocker needs user input or unavailable resources.
Report that blocker and the candidate artifact state. Never tag a failed candidate.

## Progression checks

`tests/progression/release.json` declares the release checks. Do not glob every
`.args` file: the directory also contains inspection queries, shared boundaries,
and arrival-only diagnostics that intentionally report missing research.
Preserve each diagnostic's assumptions.

Fulgora must pass `audit_factorio_building_bootstrap.py` with its maintained
building-bootstrap config. Use the exact packaged prototype dump for both the
factory plan and bootstrap audit. Require no blocked targets or unreached
research. The audit must start with the wreck equipment and entrance research,
then unlock recipes and machines in dependency order. Do not replace this with
all-research access or require all equipment to be craftable on arrival.

Keep scenario wall-clock limits from each `test.json`. Repeat only checks made
stale by a correction during diagnosis; the final candidate gate validates the
complete packaged payload.

## Correctness review

| Area | Assertion |
|---|---|
| Progression | Every reachable path through the declared endpoint is buildable |
| Endpoint | Unfinished paths are unreachable or explicitly terminate |
| Runtime state | Hidden entities and ownership mappings survive save/load, cloning, destruction, and configuration changes |
| Surfaces | Surface properties, map-generation settings, placement restrictions, and checkpoints behave on every supported surface |
| Multiplayer | Force, player, join, late-join, reconnect, and save/reload scenarios pass |
| Dependencies | Minimum and current required dependency combinations pass |
| Optional integrations | Every declared integration has an identified code path and passing test |
| Upstream delta | Relevant upstream crash, migration, API, and compatibility changes are audited |
| Performance | Declared tick, wall-time, and update-time limits pass |

## Release sequence

1. Review the changelog against the changelog policy.
2. Run the candidate gate.
3. Review the generated ZIP and manifest.
4. Create and verify the annotated tag on the manifest commit.
5. Report the ZIP path, manifest path, SHA-256, commit, and local tag.

| Tag operation | Command |
|---|---|
| Create | `git tag --annotate "v<version>" "<manifest-commit>" --message "Release <version>"` |
| Verify target | `test "$(git rev-parse "v<version>^{commit}")" = "<manifest-commit>"` |

## Upgrade gate

Apply this gate when the release declares compatibility with prior versions.

| Gate | Assertion |
|---|---|
| Upgrade fixtures | Saves from every supported prior version load |
| Migration result | Entities, recipes, technologies, forces, and hidden runtime state remain valid |
| Dependency candidates | Minimum and current supported dependency combinations pass |
| Factorio candidate | Current supported and proposed versions produce equivalent required behavior |
