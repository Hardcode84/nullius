# Repository rules

## Repository layout

| Content | Location |
|---|---|
| Distributable Nullius* mod | `nullius-star/` |
| Design documents and measurements | `docs/` |
| Factorio scenario tests | `tests/scenarios/` |
| Prerequisite argument contracts | `tests/progression/` |
| Test-support mod | `tests/factorio-test-support/` |
| Python unit tests | `tests/test_*.py` |
| Development commands and analyzers | `tools/` |
| Repository skills | `.agents/skills/` |

- Keep documentation, scenarios, fixtures, test support, and unit tests out of
  `nullius-star/`; that directory is packaged as the released mod.
- Scenario code may import shared scenario modules through the
  `__nullius-star__/scenarios/` namespace. The external runner supplies that
  namespace only in its temporary test overlay.

## Supported engine

- Target Factorio 2.1 only; the minimum version is the `base` dependency in
  `nullius-star/info.json`. Do not repeat exact engine versions in documents.
- Build release packages and validate new changes on 2.1. Do not add 2.0 compatibility.
- Retain older-engine fixtures only for historical comparisons and prior-release upgrades.

Save compatibility applies between releases. Compare changes with the last released
version before adding a migration or an upgrade test.

Keep each planet design in its planet document. Record implementation status in
`docs/IMPLEMENTATION_PLAN.md`. Scenarios, progression contracts and release
checks are the pass/fail record; do not restate their cases, assertion counts
or ticks in documents. `docs/validation/` keeps only measurements that no check
asserts, with the command that regenerates each.
Link to the owning document when another planet uses the same mechanic.

## Communication

- Lead with concrete results.
- Minimize prose.
- Prefer YAML, JSON, tables, schemas, command lines, and exact assertions.
- Use semantic names; avoid numbered milestone names such as `V0` or `Phase 1`.
- Do not add introductions, aspirations, roadmaps, future-work sections, or
  restatements of the task.
- Name exact failures, mechanisms, inputs, outputs, ticks, counts, and paths.
- Do not use `known limitation`, `pre-existing`, `unrelated`, or equivalent
  language to dismiss a problem.

## Changelog

- Write short, plain-language entries for players. State the feature or benefit.
- Never include implementation details, internal names, timing rules, control
  behavior, recipe quantities, or lists of research unlocks.
- Do not turn entries into instructions. Keep usage details in in-game help.
- Combine small interface and help additions with their main feature.
- Exclude tests, documentation, tools, refactoring, and validation results.
- Mention save compatibility only for breaking changes.
- These rules take precedence over the technical-detail guidance above.

## Prototype changes

- Change a Nullius prototype in the file that defines it. Do not redefine it
  from `data-final-fixes` or another later file. Later stages may add
  prototypes or run passes that need the complete prototype set.
- Released data-stage code must not require test-support files. Runtime test
  hooks extend the script's existing test-support remote interface.
- Item weights come from `prototypes/item-weights.lua`. Change the rule or
  declare a weight there; do not tune recipe flags to move rocket cargo.
- Every recipe a technology unlocks must be craftable at that technology. Cover
  each unlocked product with a progression contract that uses
  `--require-no-additional-technologies`. Correlation recipes are the exception:
  each closes at Astronomy plus the radio astronomy research of its source
  planets, so Astronomy can show the complete correlation ladder.
- When research moves, state what each dependent technology must keep, and
  check it with a release tool.

## Data access

- Use repository scripts, Factorio's Lua API, or resolved-prototype tools.
- Do not manually parse generated or resolved data files with `jq`, `rg`,
  one-off Python, shell pipelines, or similar ad hoc queries.
- Source-code search with `rg` is allowed.
- If a required data query has no script interface:
  1. stop the data investigation;
  2. specify the missing query, inputs, and output schema;
  3. propose a reusable script or an extension to an existing script;
  4. continue only after the script exists.
- Keep repeatable queries in checked-in argument/configuration files.
- Fail on unknown, ambiguous, probabilistic, or ranged values when an exact
  contract is required; do not guess or average.

## Factorio prerequisite analysis

- Use `.agents/skills/factorio-prerequisites/SKILL.md` for reachability,
  production closure, recipe selection, machine selection, and quantities.
- Run `tools/analyze_factorio_prereqs.py` against a fresh Factorio dump unless
  an explicitly matching cached dump is part of the test fixture.
- Declare all boundaries: technologies, raw resources, bootstrap stock,
  available machines, surface properties, recipes, executors, and fuel.
- Include machines and logistics in production-cell targets; a final product
  alone does not prove scalability.
- Model startup stock separately from steady-state net-positive production.
- For every new or changed recipe path, inspect both the unboxed product and
  its `nullius-box-*` product with resolved-prototype tools. If an unboxed
  alternative removes an unavailable ingredient, add or verify the equivalent
  boxed bulk recipe; ordinary packaging is not a substitute for boxed recipe
  parity.
- Never add item counts to fluid units, or imported inputs to local ones, in a
  cost or ratio. Report and bound each raw class separately.

## Prototype locale audit

- Run `python tools/check_factorio_locale.py` after adding, removing, or
  renaming player-visible prototypes or English locale entries.
- The checker uses Factorio's resolved data, prototype-locale dump, and shipped
  prototype API. Do not replace it with source-text matching.
- `missing` and `unused` apply to prototype UI sections. Scripted GUI, control,
  objective, and narrative locale sections are outside this check.

## Test model

```yaml
layers:
  feature:
    scope: one mechanic or recipe
    fixture: declared inputs and placements
    execution: Factorio ticks
    assertions: Lua API and result JSON
  campaign:
    scope: progression boundary
    map: fixed
    execution: real recipes, entities, fluids, heat, spoilage, logistics
    assertions: semantic state
independence:
  save_inheritance: false
  parallel: true
  prior_stage_output: copied-fixture-contract
```

- Use `given`, `place`, `connect`, `act`, `run`, and `expect` for scenario
  specifications.
- Declare every debug/infinity input; never inject an undeclared intermediate
  or target.
- Use production statistics to distinguish crafted equipment from bootstrap
  inventory.
- Test heat/fluid connections through placed entities, including geometry and
  delayed connection where relevant.
- Use semantic assertions, not state hashes.
- Test the player-facing path, not only a script shortcut. For example, robots
  filling a platform request, not only `launch_rocket`.
- Avoid per-tick script work; schedule checks at required ticks or terminal
  events.
- `script.on_nth_tick(n, handler)` also fires at tick 0, so every handler
  registered at load runs then, before any earlier setup handler has placed
  anything. Each such handler starts with
  `if event.tick == 0 then return end`.
- Stage duration is a test contract, not shared orchestration machinery.
- Encode each default deadline in the scenario's `test.json`.
- Use the headless suite for routine tests. Run graphical clients only on
  explicit request or during release validation.
- Run independent scenarios in parallel with `-n auto` unless debugging one
  case.

## Completion

- Do not add tool options, baselines, or computations that no checked-in caller
  uses.
- Run focused tests and fresh resolved-prototype checks appropriate to the
  change.
- Update stale references in adjacent documentation.
- End with a clean worktree unless preserved user changes prevent it.
