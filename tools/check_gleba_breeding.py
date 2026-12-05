#!/usr/bin/env python3
"""Check that each Gleba line's bred origin costs less than its engineered origin.

For every line, two checked-in contracts price the same expected stock: one through
the bred origin, the other through genome, progenitor and founding. The bred route
must close and use fewer machine seconds and less of every raw input.
"""
import argparse
import json
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs

CONTRACTS = Path(__file__).resolve().parents[1] / 'tests/progression'
LINES = ['cyanobacteria', 'protist', 'algae', 'grass', 'worm', 'tree', 'fish', 'arthropod']


def route_cost(data, contract):
    """Return the machine seconds and raw inputs of a closed expected manifest, fuel included."""
    args = prereqs.parse_arguments(['@' + str(contract)])
    quantities = dict(args.targets)
    # The route must also make the fuel its burners consume.
    args.targets = list(quantities) + [fuel for fuel in args.fuel if fuel not in quantities]
    report = prereqs.analyze(data, args)
    if report['unresolved'] or report['required_technologies']:
        raise prereqs.TestFailure(f'Unclosed breeding contract: {contract.name}')
    manifest = prereqs.build_production_manifest(data, report, quantities, args.fuel, {}, args.marginal,
                                                 args.expected)
    # Spoilage and burning turn one item into another without a crafting machine.
    seconds = sum(step['cycles'] * step['seconds_per_cycle'] for step in manifest['steps']
                  if not prereqs.transition_step(step))
    return {'machine_seconds': seconds, 'raw_inputs': manifest['raw_inputs']}


def violations(costs):
    """Return lines whose bred origin is not cheaper than the engineered origin."""
    errors = []
    for line, routes in costs.items():
        bred, engineered = routes['bred'], routes['engineered']
        if bred['machine_seconds'] >= engineered['machine_seconds']:
            errors.append(f'{line}: bred origin takes {bred["machine_seconds"]} machine seconds, '
                          f'engineered {engineered["machine_seconds"]}')
        for name in sorted(set(bred['raw_inputs']) | set(engineered['raw_inputs'])):
            if bred['raw_inputs'].get(name, 0) >= engineered['raw_inputs'].get(name, 0):
                errors.append(f'{line}: bred origin uses {bred["raw_inputs"].get(name, 0)} {name}, '
                              f'engineered {engineered["raw_inputs"].get(name, 0)}')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        costs = {line: {route: route_cost(data, CONTRACTS / f'gleba-{line}-{route}.args')
                        for route in ('bred', 'engineered')} for line in LINES}
        print(json.dumps(costs, indent=2, sort_keys=True))
        errors = violations(costs)
        if errors:
            raise prereqs.TestFailure('\n'.join(errors))
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
