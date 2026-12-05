#!/usr/bin/env python3
"""Check that deep copper supply stays without productivity."""
import argparse
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs

# Productivity on these would multiply a vent's fixed deep supply.
FIXED_SUPPLY = ['nullius-deep-drilling', 'nullius-deep-slurry-filtration',
                'nullius-boxed-deep-slurry-filtration']


def violations(data):
    """Return fixed-supply recipes that permit or receive productivity."""
    errors = [f'{name} permits productivity' for name in FIXED_SUPPLY
              if data['recipe'][name].get('allow_productivity', False)]
    for technology, prototype in sorted(data['technology'].items()):
        for effect in prototype.get('effects') or []:
            if effect['type'] == 'change-recipe-productivity' and effect['recipe'] in FIXED_SUPPLY:
                errors.append(f'{technology} changes {effect["recipe"]} productivity')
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
        print('deep copper supply has no productivity')
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
