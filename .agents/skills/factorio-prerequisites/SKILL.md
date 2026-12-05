---
name: factorio-prerequisites
description: Analyze Factorio item or production-cell reachability from resolved prototypes, including recursive intermediates, recipe research, crafting providers, explicit raw resources, and bootstrap machines. Use for prerequisite, buildability, progression-closure, or scalable-factory questions; use scenario tests instead for tick behavior, throughput, or layout validation.
---

# Factorio Prerequisites

Run the repository checker from the repository root:

```bash
python3 tools/analyze_factorio_prereqs.py [BOUNDARIES] ITEM[=COUNT] [ITEM[=COUNT] ...]
```

Omit `--data-raw` when checking the current checkout so the tool loads the
actual mod set in Factorio and creates a fresh resolved prototype dump. Reuse a
dump with `--data-raw PATH` only for repeated queries against the same Factorio
version, mod versions, and startup settings.

Target Factorio 2.1. Select a matching installation
and mod set with `--factorio`, `--mod-under-test`, and
`--dependency-mod-directory`. A schema check does not prove that the full mod
loads on that engine. For schema or executor changes, run
`python -m pytest tests/test_analyze_factorio_prereqs.py tests/test_plan_factorio_factory.py`
and the `planner-*-executors` scenarios with `tools/run_factorio_tests.py` on 2.1.
Older schema readers serve historical fixtures only.
Recipe categories are alternatives; exact quantities reject both independent
and shared probability. A hidden technology never supplies a recipe unlock; a
disabled one may, because scripts enable optional research. Burnt results are
not modelled; declare a burner's spent item with `--available` and target the
fuel it comes from.

Use repeatable `--describe-product ITEM` to inspect every resolved producer,
including byproduct recipes, exact inputs and outputs, categories, surface
conditions, and unlock technologies. Use `--describe-recipe RECIPE` when the
exact recipe prototype is already known. Use `--describe-technology TECHNOLOGY`
for its prerequisites, direct dependents, research cost or trigger, and effects
contract.
Use repeatable `--describe-consumers ITEM` to inspect every resolved recipe
that consumes an item or fluid, including the amount returned by the same
recipe, its net consumption per cycle, compatible executor entities, and
whether every compatible executor requires electricity.

Declare the starting contract explicitly:

- `--technology TECH` assumes that technology and its prerequisite closure are
  researched. Repeat it for independent starting technologies.
- `--raw ITEM` permits extraction only when the resolved prototypes contain a
  natural minable source. Do not infer planet availability from the existence
  of a prototype; choose raw boundaries from the scenario or campaign contract.
- `--available ITEM` is an existing consumable/item boundary and stops tracing
  that item.
- `--available-machine ITEM` permits that bootstrap machine to execute recipes
  without treating the machine item as a consumable input. Use this for wreck
  or starting equipment.
- `--recipe PRODUCT=RECIPE` selects the intended route when several recipes
  produce the same product.
- `--craft RECIPE` requires one batch of that recipe to be craftable at the
  boundary: its research, surface, ingredients, and executor. The recipe does
  not become the producer of its products, so use it for an unlock contract
  whose recipe feeds its own inputs, such as a waste treatment that returns the
  material it disposes of.
- `--find-dependency ITEM` reports recursive ingredient paths from every target
  to that item at the declared technology and surface boundary. Repeat it for a
  material family. Implicit routes follow only a recipe's primary product; use
  `--recipe PRODUCT=RECIPE` to select an intentional byproduct route.
- `--executor CATEGORY=ENTITY` selects the exact runtime entity whose crafting
  speed and energy source define the manifest. Repeat it to allow several
  entities for one category; each recipe uses one whose fluid ports fit its
  fluid ingredients and results. No entity runs a recipe without fitting
  ports, and hand crafting never takes or makes fluids.
- `--machine-category CATEGORY` forbids hand crafting for that category.
- `--surface-property NAME=VALUE` excludes recipes and machines incompatible
  with a declared surface property. Undeclared properties use the prototype
  `default_value`, as Factorio does; an unknown property name fails. A contract
  that uses a planet-specific or platform-only machine must declare that
  surface. One contract models one surface; import goods made elsewhere with
  `--available`.
- `--forbid-product ITEM_OR_FLUID` rejects a selected dependency, even when
  that material is available at the declared research boundary.
- `--forbid-category CATEGORY` excludes an operation unavailable at the
  campaign boundary even when a shared machine item can execute it elsewhere.
  For example, forbid `seawater-pumping` on a surface without seawater while
  retaining the same intake item's lava-pumping mode.
- `--require-no-additional-technologies` makes undeclared research a failing
  contract. Without it, the report lists the additional research closure.

Use `--manifest` with counted targets and `--fuel NAME` to calculate integer
recipe batches, exact deterministic inputs and outputs, byproducts, executor
ticks, fuel demand, heat requirements, and the aggregate raw/available
boundaries. Repeat `--fuel` for each fuel: every fluid-burning executor takes the
one declared fluid it burns, and every burner the one declared item fuel of its
categories, whose burnt result returns to stock. The fuel recipe is part of the
graph and is sized by net output after powering itself. The checker fails instead of averaging probabilistic or
ranged results. Put a repeatable contract in an argument file and invoke it as
`@path/to/file.args`. Release contracts are listed in
`tests/progression/release.json`; `python tools/run_progression_contracts.py`
runs all of them against one fresh dump of the checkout.

Add `--marginal` to price a steady material flow through machines that already
stand. The route still requires each executor and its research at the boundary,
but it neither builds nor counts the machines.

Add `--expected` to a marginal manifest to price every product at its mean
yield from its exact probabilities; only a declared expected contract may use
those means. `--line PRODUCT=RECIPE` prices a self-propagating line at its net
growth per cycle: the product's `--recipe` pin is the seed, which the route
must close once, and the line's own stock is never demanded again.
`--recipe-executor RECIPE=ENTITY` runs one recipe on an exact machine instead of
its category's executors. `--require-fuel-value-above-energy` fails unless the
targets hold more fuel value than every burner step burns, after effectivity;
each step must burn the targets' fuel category.

Declare finite bootstrap material with `--stock ITEM=COUNT`. Unlike
`--available`, stock is consumed and the checker expands production after it is
exhausted. Stock also lets a machine start on its fuel in the closure. A
self-powered fuel recipe must name the first-cycle prime this way;
net-positive steady state does not prove startup from an empty pipe.

Use `--prototype-overlay PATH` only to quantify a deliberately specified
prototype that has not been implemented. An overlay may add prototypes but
cannot replace resolved ones, so implementation forces the contract to be
reconciled rather than silently masking production data.

Use `--json` when another script or test consumes the report. A successful
query proves an acyclic material route and an executor for every selected
recipe. A producer that needs a product still being resolved, its executor's
machine included, gives way to the next; when every producer closes a loop, the
product is unresolved and the report names each loop. A burner or
fluid-burning executor runs only once a fuel it burns is reachable without it,
from the boundary, stock, or a producer that does not need that executor; the
step reports the fuel and its own route is resolved separately. A hidden recipe
counts only as the fixed recipe of a machine, such as the Vulcanus gas vent. In manifest mode it also proves the reported arithmetic for that exact
route and executor selection. Unknown raw declarations and unresolved products
fail with a nonzero exit status. Do not replace those failures with guessed
recipes or injected items.

Treat the default result as a reachability witness and the manifest as a static
production contract. A manifest's single-executor tick totals do not model
parallel machine scheduling, fluid transfer, heat propagation, placement, or
runtime control behavior; prove those in Factorio scenario tests. For a
production cell, pass every machine and logistics item that the cell must
reproduce as a target, rather than querying only its final product.

When changing the checker, run:

```bash
python3 -m unittest tests/test_analyze_factorio_prereqs.py
```

Also run at least one fresh-dump query representative of the changed behavior.
