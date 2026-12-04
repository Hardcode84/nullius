#!/usr/bin/env python3
"""Check the move of Nauvis biology research onto Gleba lines.

Each moved technology has its prerequisites, unlocks and biology pack bill from
the Gleba design. Every other technology keeps the prerequisite closure it had
before the move.
"""
import argparse
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs

BIOCHEMISTRY_1 = 'nullius-biochemistry-1'
BIOLOGY_1 = 'nullius-biology-1'
BIOLOGY_2 = 'nullius-biology-2'
NANOTECHNOLOGY_1 = 'nullius-nanotechnology-1'
BIOCHEMISTRY_PACK = 'nullius-biochemistry-pack'
MICROBIOLOGY_PACK = 'nullius-microbiology-pack'
PREREQUISITES = {BIOLOGY_1: [BIOCHEMISTRY_1, NANOTECHNOLOGY_1]}
# Single-layer Materials supplied the physics packs of the former bacteria genome.
FORMER_PREREQUISITES = {BIOLOGY_1: [BIOCHEMISTRY_1, 'nullius-single-layer-materials']}
PACKS = {BIOLOGY_1: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK], BIOLOGY_2: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK]}
# Bacteria propagation feeds on cellulose, whose solvent needs Organic Chemistry 4; Biology 2
# reaches it, Biology 1 does not.
RECIPE_UNLOCKS = {
    'nullius-protocell': BIOLOGY_1,
    'nullius-bacteria-genome': BIOLOGY_1,
    'nullius-bacteria': BIOLOGY_1,
    'nullius-bacteria-2': BIOLOGY_2,
    'nullius-cellulose': BIOLOGY_2,
    'nullius-box-cellulose': BIOLOGY_2,
    'nullius-unbox-cellulose': BIOLOGY_2,
}


def violations(technologies):
    """Return moved research placement, unlock, pack and dependent closure violations."""
    errors = [f'{name} prerequisites: expected {sorted(expected)}, found {sorted(technologies[name]["prerequisites"])}'
              for name, expected in PREREQUISITES.items()
              if sorted(technologies[name].get('prerequisites') or []) != sorted(expected)]
    for name, expected in PACKS.items():
        found = sorted(pack for pack, _ in technologies[name]['unit']['ingredients'])
        if found != sorted(expected):
            errors.append(f'{name} packs: expected {sorted(expected)}, found {found}')
    for recipe, expected in RECIPE_UNLOCKS.items():
        unlockers = prereqs.recipe_unlockers(technologies, recipe)
        if unlockers != [expected]:
            errors.append(f'{recipe}: expected {expected}, found {unlockers}')
    return errors + prereqs.moved_research_violations(technologies, FORMER_PREREQUISITES, set(PREREQUISITES))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        errors = violations(data['technology'])
        if errors:
            raise prereqs.TestFailure('\n'.join(errors))
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
