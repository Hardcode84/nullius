#!/usr/bin/env python3
"""Check radio astronomy recordings, planetary production, media cost, and correlation yields."""
import argparse
import itertools
import json
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs
from check_launch_vehicle import material_cost

ROOT = Path(__file__).resolve().parents[1]
PLANETS = ('fulgora', 'gleba', 'nauvis', 'vulcanus')


def planet_surface(planet):
    return planet if planet == 'nauvis' else 'nullius-' + planet


def recording_violations(data):
    """Return recordings whose surface conditions admit another array planet or not their own."""
    errors = []
    surfaces = {planet: prereqs.resolve_surface(data, data['planet'][planet_surface(planet)].get('surface_properties') or {})
                for planet in PLANETS}
    for planet in PLANETS:
        recipe = data['recipe'][f'nullius-{planet}-interferometric-recording']
        admitted = sorted(other for other, surface in surfaces.items() if prereqs.allowed_on_surface(recipe, surface))
        if admitted != [planet]:
            errors.append(f'{planet} recording is admitted on {admitted}')
    return errors


def ladder_violations(data):
    """Return errors in the resolved distinct-planet correlation ladder.

    Each correlation takes equal recordings of distinct planets, returns a blank
    module per recording, and yields more astronomy packs per recording than every
    smaller array.
    """
    errors = []
    expected_names = set()
    smaller = 0
    for size in range(1, len(PLANETS) + 1):
        yields = []
        for planets in itertools.combinations(PLANETS, size):
            name = 'nullius-correlate-' + '-'.join(planets)
            expected_names.add(name)
            recipe = data['recipe'].get(name)
            if not recipe:
                errors.append('Missing ' + name)
                continue
            inputs = {i['name']: i['amount'] for i in recipe['ingredients']}
            recordings = sum(inputs.values())
            if (set(inputs) != {f'nullius-{p}-interferometric-recording' for p in planets}
                    or len(set(inputs.values())) != 1):
                errors.append(name + ': unequal or repeated source planets')
            products = {p['name']: p['amount'] for p in recipe['results']}
            if set(products) != {'nullius-blank-recording-module', 'nullius-astronomy-pack'}:
                errors.append(name + ': unexpected products')
                continue
            if products['nullius-blank-recording-module'] != recordings:
                errors.append(name + ': blank media not returned')
            if recipe.get('maximum_productivity') != 0:
                errors.append(name + ': productivity permitted')
            ratio = products['nullius-astronomy-pack'] / recordings
            if ratio <= smaller:
                errors.append(name + ': no benefit from larger array')
            yields.append(ratio)
        smaller = max(yields, default=smaller)
    actual = {name for name in data['recipe'] if name.startswith('nullius-correlate-')}
    if actual != expected_names:
        errors.append('Unexpected correlation recipes: ' + str(actual - expected_names))
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        errors = ladder_violations(data) + recording_violations(data)
        # A returned recording rides the rocket as a new blank module would.
        blank = data['item']['nullius-blank-recording-module']['weight']
        for planet in PLANETS:
            if data['item'][f'nullius-{planet}-interferometric-recording']['weight'] != blank:
                errors.append(f'{planet} recording weighs other than blank media')
        ordinary = data['recipe']['nullius-blank-recording-module']
        bulk = data['recipe']['nullius-boxed-blank-recording-module']
        bulk_inputs = {}
        for item in bulk['ingredients']:
            unbox = data['recipe'][item['name'].replace('nullius-box-', 'nullius-unbox-', 1)]
            product = unbox['results'][0]
            bulk_inputs[product['name']] = item['amount'] * product['amount']
        if bulk_inputs != {i['name']: i['amount'] * 5 for i in ordinary['ingredients']}:
            errors.append('Boxed media ingredients do not match ordinary media')
        results = {}
        for contract in sorted((ROOT / 'tests/progression').glob('*astronomy-closure.args')):
            parsed = prereqs.parse_arguments(['@' + str(contract)])
            parsed.targets = [name for name, _ in parsed.targets]
            report = prereqs.analyze(data, parsed)
            results[contract.stem] = {key: report[key] for key in
                ('unresolved', 'required_technologies', 'invalid_raw', 'blocked_recipes')}
            if report['unresolved'] or report['required_technologies'] or report['invalid_raw']:
                errors.append(contract.stem + ': production does not close')
        results['media_cost'] = {}
        for planet in PLANETS:
            raw = set(prereqs.parse_arguments(['@' + str(ROOT / f'tests/progression/{planet}-astronomy-boundary.args')]).raw)
            costs = {kind: material_cost(data, ROOT / f'tests/progression/astronomy-cost-{planet}-{kind}.args', raw,
                                        mineral_boundary=planet == 'fulgora') for kind in ('media', 'return')}
            ratios = {kind: costs['media'][kind] / costs['return'][kind]
                      for kind in ('ore', 'gas') if costs['return'][kind] > 0}
            if any(ratio <= 1 for ratio in ratios.values()):
                errors.append(planet + ': new media is cheaper than its rocket return')
            results['media_cost'][planet] = dict(costs=costs, new_media_to_return_ratio=ratios)
        results['violations'] = errors
        args.output.write_text(json.dumps(results, indent=2) + '\n')
        print(json.dumps(results, indent=2))
        if errors:
            raise prereqs.TestFailure('; '.join(errors))
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
