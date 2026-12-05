#!/usr/bin/env python3
"""Check the structure of the resolved Nullius research tree.

Scope is the Nullius tree that hidden.lua leaves visible: a technology whose
name or order starts with "nullius-". Checkpoints complete by script, so their
packs only mark a tier; trigger technologies complete by an action; every other
technology is paid in labs.

Violations:
  unavailable_packs: a lab technology needs a pack with no recipe enabled or
    unlocked by its prerequisite closure on a planet that closure reaches.
  checkpoint_markers: a checkpoint marks a pack tier that its prerequisite
    closure cannot produce. Script-only checkpoint packs have no recipe.
  foreign_prerequisites: a Nullius technology depends on one outside the tree.
  effectless: a lab technology shows no effect; a scripted gate needs a
    "nothing" effect that describes it.
  orphan_checkpoints: a checkpoint gates no technology.
  detached_series: a numbered level outside its predecessor's dependents.
  tier_regressions: a series level that requires its predecessor needs only
    packs below one of the predecessor's packs. Pack A is below pack B when
    the earliest research unlocking A precedes the earliest unlocking B.
  hidden_unlocks: research unlocks a hidden recipe.
  redundant_unlocks: research unlocks a recipe that its own prerequisites
    already unlock. Independent unlockers are alternative entry points.
  never_unlocked: a disabled, visible Nullius recipe that no research unlocks.
  planet_unlocks: research unlocks a recipe that cannot run on the starting
    planet, and its closure opens none of the surfaces the recipe runs on.
    Planet research, after the ordinary research for the same capability,
    unlocks such recipes; a recipe that runs nowhere has an empty surface list.
  planet_boxed_bypasses: research unlocks a boxed recipe that cannot run on
    the starting planet, a boxed recipe that runs there makes the same items,
    and no research in the closure unlocks that counterpart. Packaging recipes,
    which box finished items, are not counterparts. Loose planet variants may
    precede their ordinary counterparts; bulk production never does.
  productive_reversals: a recipe takes exactly what another makes and makes
    what it takes, and either admits productivity, so cycling them duplicates
    their products.
  bulk_bypasses: research unlocks a bulk recipe without reaching research that
    unlocks an ordinary recipe with the same bill. Unboxing every boxed item by
    its unboxing recipe, the two take and make the same items in proportion and
    the same fluids, a compressed fluid counting as its plain form.

Surfaces are the planets and space platforms. A planet opens with research
unlocking its space location, platforms with research unlocking space
platforms, and the starting planet is always open. A recipe runs on a surface
when its surface conditions allow it, a character or a machine allowed there
has its category, and every fluid ingredient exists there. Fluids stay where a
recipe that runs there makes them; unbarrelling makes a barrelled fluid
wherever the unbarrelling recipe runs. Fluids from resources, tiles, offshore
pumps and entity outputs count as present on every surface.
"""
import argparse
from fractions import Fraction
import json
import re
import shutil
import sys
from collections import defaultdict
from pathlib import Path

import analyze_factorio_prereqs as prereqs

PREFIX = 'nullius-'
CHECKPOINT_PREFIX = 'nullius-checkpoint-'
BOX_PREFIX = 'nullius-box-'
COMPRESSED_PREFIX = 'nullius-compressed-'
PACKAGING = 'packaging'
STARTING_PLANET = 'nauvis'
SERIES = re.compile(r'^(?P<base>.+)-(?P<level>\d+)$')
# Numbered levels that deliberately do not follow their predecessor.
DETACHED_LEVELS = {
    # Fission cells follow uranium enrichment, not breeder cells and Astronomy.
    'nullius-nuclear-power-4',
}


def in_tree(technology):
    return technology['name'].startswith(PREFIX) or (technology.get('order') or '').startswith(PREFIX)


def is_checkpoint(name):
    return name.startswith(CHECKPOINT_PREFIX)


def unit_packs(technology):
    unit = technology.get('unit')
    return {} if unit is None else dict(unit['ingredients'])


class Tree:
    def __init__(self, data):
        self.all = data['technology']
        self.recipes = data['recipe']
        self.names = sorted(n for n, t in self.all.items() if in_tree(t))
        self.closures = {n: prereqs.technology_closure(self.all, {n}) for n in self.all}
        self.children = defaultdict(list)
        for name in self.names:
            for prerequisite in self.all[name].get('prerequisites') or []:
                self.children[prerequisite].append(name)
        self.owners = defaultdict(list)
        for name in self.names:
            for effect in self.all[name].get('effects') or []:
                if effect['type'] == 'unlock-recipe':
                    self.owners[effect['recipe']].append(name)
        self.makers = defaultdict(list)
        for name in sorted(self.recipes):
            for product in prereqs.recipe_results(self.recipes[name]):
                if not prereqs.possible_product(product):
                    continue
                self.makers[product['name']].append(name)
        self.planets = {name: prereqs.resolve_surface(data, planet.get('surface_properties') or {})
                        for name, planet in data.get('planet', {}).items()}
        self.platforms = {name: prereqs.resolve_surface(data, surface.get('surface_properties') or {})
                          for name, surface in data.get('surface', {}).items()}
        self.surfaces = {**self.planets, **self.platforms}
        self.machines = defaultdict(list)
        for prototype_type in ('assembling-machine', 'furnace', 'rocket-silo'):
            for machine in data.get(prototype_type, {}).values():
                for category in machine.get('crafting_categories') or []:
                    self.machines[category].append(machine)
        self.hand_categories = {category for character in data.get('character', {}).values()
                                for category in character.get('crafting_categories') or []}
        self.recipe_surfaces = self.planet_fixpoint(data)
        self.labs = [n for n in self.names if not is_checkpoint(n) and self.all[n].get('unit')]
        self.packs = sorted({p for n in self.labs for p in unit_packs(self.all[n])})
        self.first_unlocks = {pack: self.earliest_unlocks(pack) for pack in self.packs}

    def earliest_unlocks(self, item):
        """Return unlockers of item recipes that require no other unlocker."""
        unlockers = {o for r in self.makers.get(item, []) for o in self.owners.get(r, [])}
        return sorted(u for u in unlockers if not any(o in self.closures[u] - {u} for o in unlockers))

    def opened_planets(self, technologies):
        """Return the names of the starting planet and the planets these technologies unlock."""
        names = {STARTING_PLANET} | {effect['space_location'] for t in technologies
                                     for effect in self.all[t].get('effects') or []
                                     if effect['type'] == 'unlock-space-location'}
        return names & self.planets.keys()

    def opened_surfaces(self, technologies):
        """Return the opened planets and, once space platforms unlock, the platform surfaces."""
        platforms = any(effect['type'] == 'unlock-space-platforms' for t in technologies
                        for effect in self.all[t].get('effects') or [])
        return self.opened_planets(technologies) | (set(self.platforms) if platforms else set())

    def reachable_planets(self, technologies):
        """Return the surfaces of the starting planet and the planets these technologies unlock."""
        return [self.planets[n] for n in sorted(self.opened_planets(technologies))]

    def executable_surfaces(self, recipe):
        """Return the surfaces where the recipe and a machine or character for it may run."""
        categories = recipe.get('categories') or [recipe.get('category', 'crafting')]
        return {name for name, surface in self.surfaces.items()
                if prereqs.allowed_on_surface(recipe, surface)
                and any(category in self.hand_categories
                        or any(prereqs.allowed_on_surface(m, surface) for m in self.machines[category])
                        for category in categories)}

    def planet_fixpoint(self, data):
        """Return the surfaces each recipe runs on once its fluid ingredients are present."""
        everywhere = set(self.surfaces)
        fluids = defaultdict(set)
        for fluid in natural_fluids(data):
            fluids[fluid] = set(everywhere)
        executable = {name: self.executable_surfaces(recipe) for name, recipe in self.recipes.items()}
        inputs = {name: [i['name'] for i in recipe.get('ingredients') or [] if i.get('type') == 'fluid']
                  for name, recipe in self.recipes.items()}
        outputs = {name: [r['name'] for r in prereqs.recipe_results(recipe) if r.get('type') == 'fluid']
                   for name, recipe in self.recipes.items()}
        planets = {}
        changed = True
        while changed:
            changed = False
            for name in self.recipes:
                found = set(executable[name])
                for fluid in inputs[name]:
                    found &= fluids[fluid]
                planets[name] = found
                for fluid in outputs[name]:
                    if not found <= fluids[fluid]:
                        fluids[fluid] |= found
                        changed = True
        return planets

    def available_before(self, item, name):
        """Return whether research before name makes item on a planet it can reach."""
        earlier = self.closures[name] - {name}
        planets = self.reachable_planets(earlier)
        return any((self.recipes[r].get('enabled', True) or earlier.intersection(self.owners.get(r, [])))
                   and any(prereqs.allowed_on_surface(self.recipes[r], planet) for planet in planets)
                   for r in self.makers.get(item, []))

    def pack_at_most(self, lower, upper):
        return lower == upper or any(u in self.closures[v] for u in self.first_unlocks[lower]
                                     for v in self.first_unlocks[upper])


def series_pairs(tree):
    """Yield (level, predecessor) for each numbered lab technology whose predecessor exists."""
    for name in tree.labs:
        match = SERIES.match(name)
        previous = match and f"{match['base']}-{int(match['level']) - 1}"
        if previous and previous in tree.all:
            yield name, previous


def tier_regressions(tree):
    rows = []
    for name, previous in series_pairs(tree):
        if previous not in tree.closures[name]:
            continue
        current, prior = unit_packs(tree.all[name]), unit_packs(tree.all[previous])
        above = sorted(p for p in prior if all(q != p and tree.pack_at_most(q, p) for q in current))
        if above:
            rows.append({'technology': name, 'previous': previous, 'higher_previous_packs': above,
                         'packs': sorted(current)})
    return rows


def natural_fluids(data):
    """Return fluids that resources, tiles, offshore pumps and entity outputs provide."""
    fluids = {tile['fluid'] for tile in data.get('tile', {}).values() if tile.get('fluid')}
    for resource in data.get('resource', {}).values():
        fluids |= {r['name'] for r in (resource.get('minable') or {}).get('results') or [] if r.get('type') == 'fluid'}
    for kind, prototypes in data.items():
        if kind == 'recipe' or not isinstance(prototypes, dict):
            continue
        for prototype in prototypes.values():
            if not isinstance(prototype, dict):
                continue
            output = prototype.get('output_fluid_box') or (kind == 'offshore-pump' and prototype.get('fluid_box')) or {}
            if output.get('filter'):
                fluids.add(output['filter'])
    return fluids


def boxed(recipe):
    return any(entry['name'].startswith(BOX_PREFIX) and entry.get('type', 'item') == 'item'
               for entry in [*(recipe.get('ingredients') or []), *prereqs.recipe_results(recipe)])


def planet_only(tree):
    """Return the unlocked recipes that cannot run on the starting planet."""
    return {name: tree.recipe_surfaces[name] for name in sorted(tree.owners)
            if STARTING_PLANET not in tree.recipe_surfaces[name]}


def planet_unlocks(tree):
    return [{'recipe': name, 'technology': owner, 'surfaces': sorted(surfaces)}
            for name, surfaces in planet_only(tree).items() for owner in tree.owners[name]
            if not surfaces & tree.opened_surfaces(tree.closures[owner])]


def planet_boxed_bypasses(tree):
    def products(recipe):
        return frozenset(r['name'] for r in prereqs.recipe_results(recipe) if r.get('type', 'item') == 'item')
    ordinary = defaultdict(list)
    for name, recipe in tree.recipes.items():
        categories = recipe.get('categories') or [recipe.get('category', 'crafting')]
        if (STARTING_PLANET in tree.recipe_surfaces[name] and boxed(recipe) and not recipe.get('hidden')
                and PACKAGING not in categories):
            ordinary[products(recipe)].append(name)
    rows = []
    for name in planet_only(tree):
        if not boxed(tree.recipes[name]):
            continue
        counterparts = sorted(ordinary.get(products(tree.recipes[name]), []))
        if not counterparts or any(tree.recipes[c].get('enabled', True) for c in counterparts):
            continue
        unlockers = {o for c in counterparts for o in tree.owners.get(c, [])}
        rows += [{'recipe': name, 'technology': owner, 'counterparts': counterparts,
                  'counterpart_unlocks': sorted(unlockers)}
                 for owner in tree.owners[name] if not unlockers & tree.closures[owner]]
    return rows


def categories(recipe):
    return recipe.get('categories') or [recipe.get('category', 'crafting')]


def bulk_counterparts(tree):
    """Return each bulk recipe's ordinary counterparts: recipes without boxed items with the same bill."""
    contents = {}
    for recipe in tree.recipes.values():
        inputs, outputs = recipe.get('ingredients') or [], prereqs.recipe_results(recipe)
        if (PACKAGING in categories(recipe) and len(inputs) == 1 and len(outputs) == 1
                and inputs[0]['name'].startswith(BOX_PREFIX)):
            contents[inputs[0]['name']] = (outputs[0]['name'],
                                           Fraction(outputs[0]['amount']) / Fraction(inputs[0]['amount']))

    def bill(recipe):
        items, fluids = {}, set()
        for side, entries in (('in', recipe.get('ingredients') or []), ('out', prereqs.recipe_results(recipe))):
            for entry in entries:
                if entry.get('type', 'item') == 'fluid':
                    fluids.add((side, entry['name'].replace(COMPRESSED_PREFIX, PREFIX, 1)))
                    continue
                if entry.get('amount') is None:
                    return None
                name, scale = contents.get(entry['name'], (entry['name'], 1))
                items[side, name] = items.get((side, name), 0) + Fraction(entry['amount']) * scale
        if not items:
            return None
        unit = min(items.values())
        return tuple(sorted((key, amount / unit) for key, amount in items.items())), tuple(sorted(fluids))

    def has_boxes(recipe):
        return any(entry['name'] in contents for entry in [*(recipe.get('ingredients') or []),
                                                            *prereqs.recipe_results(recipe)])

    candidates = {name: recipe for name, recipe in tree.recipes.items()
                  if PACKAGING not in categories(recipe) and not recipe.get('hidden')}
    ordinary = defaultdict(list)
    for name, recipe in sorted(candidates.items()):
        if not has_boxes(recipe) and (key := bill(recipe)):
            ordinary[key].append(name)
    return {name: ordinary[key] for name, recipe in sorted(candidates.items())
            if has_boxes(recipe) and (key := bill(recipe)) and key in ordinary}


def bulk_bypasses(tree):
    rows = []
    for name, counterparts in bulk_counterparts(tree).items():
        if any(tree.recipes[c].get('enabled', True) for c in counterparts):
            continue
        unlockers = {o for c in counterparts for o in tree.owners.get(c, [])}
        rows += [{'recipe': name, 'technology': owner, 'counterparts': counterparts,
                  'counterpart_unlocks': sorted(unlockers)}
                 for owner in tree.owners.get(name, []) if not unlockers & tree.closures[owner]]
    return rows


def productive(recipe):
    return recipe.get('allow_productivity', False) and recipe.get('maximum_productivity') != 0


def productive_reversals(recipes):
    """Return recipe pairs that undo each other where either admits productivity."""
    by_sides = defaultdict(list)
    for name, recipe in sorted(recipes.items()):
        taken = frozenset(entry['name'] for entry in recipe.get('ingredients') or [])
        made = frozenset(entry['name'] for entry in prereqs.recipe_results(recipe))
        if taken and made and not recipe.get('hidden'):
            by_sides[taken, made].append(name)
    return [{'recipe': name, 'reverse': reverse}
            for (taken, made), names in sorted(by_sides.items(), key=lambda item: item[1])
            for name in names for reverse in by_sides.get((made, taken), [])
            if name < reverse and (productive(recipes[name]) or productive(recipes[reverse]))]


def violations(data):
    tree = Tree(data)
    technologies = tree.all
    checkpoints = [n for n in tree.names if is_checkpoint(n)]
    unavailable = []
    for pack in tree.packs:
        users = [n for n in tree.labs if pack in unit_packs(technologies[n])]
        unavailable += [{'technology': n, 'pack': pack} for n in users
                        if not any(u in tree.closures[n] - {n} for u in users)
                        and not tree.available_before(pack, n)]
    return {
        'unavailable_packs': unavailable,
        'checkpoint_markers': [{'checkpoint': n, 'packs': packs} for n in checkpoints
                               if (packs := sorted(p for p in unit_packs(technologies[n])
                                                   if tree.makers.get(p)
                                                   and not tree.available_before(p, n)))],
        'foreign_prerequisites': [{'technology': n, 'prerequisites': foreign} for n in tree.names
                                  if (foreign := sorted(p for p in technologies[n].get('prerequisites') or []
                                                        if not in_tree(technologies[p])))],
        'effectless': [n for n in tree.labs if not technologies[n].get('effects')],
        'orphan_checkpoints': [n for n in checkpoints if not tree.children.get(n)],
        'detached_series': [{'technology': n, 'previous': p} for n, p in series_pairs(tree)
                            if p not in tree.closures[n] and n not in DETACHED_LEVELS],
        'tier_regressions': tier_regressions(tree),
        'hidden_unlocks': sorted(r for r in tree.owners if tree.recipes[r].get('hidden')),
        'redundant_unlocks': [{'recipe': r, 'unlocked_by': o, 'redundant': later}
                              for r, o in sorted(tree.owners.items())
                              if (later := [a for a in o if any(b in tree.closures[a] - {a} for b in o)])],
        'never_unlocked': sorted(n for n, r in tree.recipes.items()
                                 if n.startswith(PREFIX) and r.get('enabled', True) is False
                                 and not r.get('hidden') and n not in tree.owners),
        'planet_unlocks': planet_unlocks(tree),
        'planet_boxed_bypasses': planet_boxed_bypasses(tree),
        'bulk_bypasses': bulk_bypasses(tree),
        'productive_reversals': productive_reversals(tree.recipes),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        found = {kind: rows for kind, rows in violations(data).items() if rows}
    finally:
        if temporary:
            shutil.rmtree(temporary)
    if found:
        raise prereqs.TestFailure('Research tree violations:\n' + json.dumps(found, indent=2))
    print(json.dumps({'technologies': len([n for n, t in data['technology'].items() if in_tree(t)]),
                      'violations': 0}))
    return 0


if __name__ == '__main__':
    sys.exit(main())
