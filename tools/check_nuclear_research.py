#!/usr/bin/env python3
"""Check that fission research avoids Astronomy and that antimatter consumers follow its containment."""
import argparse
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs

ASTRONOMY = 'nullius-astronomy'
ANTIMATTER = 'nullius-antimatter-containment'
# Fission cells follow uranium enrichment, not the fusion ladder or Astronomy.
FISSION_BRANCH = ('nullius-seawater-uranium-adsorption', 'nullius-fluorine-chemistry', 'nullius-uranium-processing',
                  'nullius-uranium-enrichment', 'nullius-nuclear-power-4')
ANTIMATTER_ITEMS = ('nullius-antimatter', 'nullius-antimatter-trap')


def antimatter_consumer_violations(technologies, recipes):
    """Return research that unlocks a trap consumer without reaching Antimatter Containment."""
    violations = []
    for name, recipe in sorted(recipes.items()):
        if not any(ingredient['name'] in ANTIMATTER_ITEMS for ingredient in recipe.get('ingredients') or []):
            continue
        for technology in prereqs.recipe_unlockers(technologies, name):
            if ANTIMATTER not in prereqs.technology_closure(technologies, {technology}):
                violations.append(f'{technology} unlocks {name} without {ANTIMATTER}')
    return violations


def research_violations(technologies, recipes):
    """Return fission research that requires Astronomy and antimatter consumers before containment."""
    return ([f'{name} requires {ASTRONOMY}' for name in FISSION_BRANCH
             if ASTRONOMY in prereqs.technology_closure(technologies, {name})]
            + antimatter_consumer_violations(technologies, recipes))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        violations = research_violations(data['technology'], data['recipe'])
        if violations:
            raise prereqs.TestFailure('Nuclear research violations:\n' + '\n'.join(violations))
        print('fission avoids Astronomy; antimatter consumers follow containment')
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
