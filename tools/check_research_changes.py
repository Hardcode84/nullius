#!/usr/bin/env python3
"""Check that research changed since the last release still closes its unlocks.

The check fails when a recipe unlocked by research that is new, has new
prerequisites, or lost research from its closure, or newly unlocked by other
research, has no release contract that crafts it, or selects it for a target,
with --require-no-additional-technologies at that research: the contract names
the research and only research in its closure. A correlation recipe may also name
the radio astronomy research of its source planets, so Astronomy shows the
complete correlation ladder. Research that only gained closure keeps what it
could craft.
"""
import argparse
import json
from pathlib import Path

import analyze_factorio_prereqs as prereqs

REPOSITORY = Path(__file__).resolve().parents[1]
CONTRACTS = REPOSITORY / 'tests/progression'
CORRELATION, RADIO_ASTRONOMY = 'nullius-correlate-', '-radio-astronomy'


def prerequisites(technologies, name):
    return set(technologies[name].get('prerequisites') or [])


def unlocks(technology):
    return {effect['recipe'] for effect in technology.get('effects') or [] if effect['type'] == 'unlock-recipe'}


def contract_coverage(technologies, contracts):
    """Return the recipes each technology's release contracts close without further research.

    A contract closes a recipe it crafts, or one it selects for a product it targets, at
    each research it names whose closure holds the rest of what it names.
    """
    covered = {}
    for path in contracts:
        args = prereqs.parse_arguments([f'@{path}'])
        if not args.require_no_additional_technologies:
            continue
        targets = {name for name, _ in args.targets}
        recipes = set(args.craft) | {recipe for product, recipe in args.recipe if product in targets}
        named = set(args.technology)
        for technology in named:
            beyond = named - prereqs.technology_closure(technologies, {technology})
            radio = all(name.endswith(RADIO_ASTRONOMY) for name in beyond)
            covered.setdefault(technology, set()).update(
                recipe for recipe in recipes if not beyond or (radio and recipe.startswith(CORRELATION)))
    return covered


def violations(baseline, current, covered):
    """Return unlocks of changed research that no release contract closes."""
    errors = []
    for name in sorted(current):
        changed = (name not in baseline or prerequisites(baseline, name) != prerequisites(current, name)
                   or prereqs.technology_closure(baseline, {name}) - prereqs.technology_closure(current, {name}))
        for recipe in sorted(unlocks(current[name])):
            if (changed or recipe not in unlocks(baseline[name])) and recipe not in covered.get(name, set()):
                errors.append(f'{name} unlocks {recipe} without a closing release contract')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path, required=True)
    parser.add_argument('--baseline-data-raw', type=Path, required=True,
                        help='resolved prototypes of the last release')
    args = parser.parse_args()
    baseline = json.loads(args.baseline_data_raw.read_text())['technology']
    current = json.loads(args.data_raw.read_text())['technology']
    contracts = [CONTRACTS / name for name in json.loads((CONTRACTS / 'release.json').read_text())['contracts']]
    errors = violations(baseline, current, contract_coverage(current, contracts))
    if errors:
        raise prereqs.TestFailure('Research change violations:\n' + '\n'.join(errors))
    print(json.dumps({'changed': sum(1 for name in current if name not in baseline
                                     or prerequisites(baseline, name) != prerequisites(current, name)),
                      'removed': len(baseline.keys() - current.keys())}))


if __name__ == '__main__':
    main()
