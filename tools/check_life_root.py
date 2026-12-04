#!/usr/bin/env python3
"""Check the life root: life comes only from life.

The mod exports its living items and fluids as the nullius-living mod data. Every recipe
with a living product must take a living ingredient, except the listed origins of life
from non-living matter, and no non-living item may spoil into a living one.
"""
import argparse
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs


def living_set(data):
    """Return the exported living set as (type, name) pairs and the origin recipes."""
    living = data['mod-data']['nullius-living']['data']
    parts = {('item', name) for name in living['items']} | {('fluid', name) for name in living['fluids']}
    errors = [f'living {kind} {name} is not a prototype' for kind, name in sorted(parts)
              if name not in data[kind]]
    errors += [f'life origin {name} is not a recipe' for name in living['origins'] if name not in data['recipe']]
    if errors:
        raise prereqs.TestFailure('\n'.join(errors))
    return parts, set(living['origins'])


def violations(data):
    """Return recipes and spoil results that make life from non-living matter."""
    living, origins = living_set(data)
    errors = []
    for name in sorted(data['recipe']):
        recipe = data['recipe'][name]
        made = sorted({part['name'] for part in prereqs.recipe_results(recipe)
                       if (part['type'], part['name']) in living})
        alive = any((part['type'], part['name']) in living for part in recipe.get('ingredients', []))
        if made and not alive and name not in origins:
            errors.append(f'recipe {name} makes {", ".join(made)} without a living ingredient')
        if name in origins and (alive or not made):
            errors.append(f'life origin {name} is not an origin of life')
    for name in sorted(data['item']):
        result = data['item'][name].get('spoil_result')
        if result and ('item', result) in living and ('item', name) not in living:
            errors.append(f'non-living {name} spoils into {result}')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        errors = violations(data)
        if errors:
            raise prereqs.TestFailure('\n'.join(errors))
        print('life root holds')
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
