#!/usr/bin/env python3
"""Print a member contract from the installed Factorio runtime or prototype API."""
import argparse
import json
from run_factorio_tests import default_factorio

# Each API names its owners, their member lists, and its standalone types.
STAGES = {
    'runtime': ('runtime-api.json', 'classes', ('methods', 'attributes'), 'concepts'),
    'prototype': ('prototype-api.json', 'prototypes', ('properties',), 'types'),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('class_name')
    parser.add_argument('member', nargs='*')
    parser.add_argument('--search', help="list members of the class, or of every class with '*', whose name or description contains this text")
    parser.add_argument('--stage', choices=sorted(STAGES), default='runtime')
    args = parser.parse_args()
    filename, owners, fields, types = STAGES[args.stage]
    path = default_factorio().resolve().parents[2] / 'doc-html' / filename
    api = json.loads(path.read_text())
    classes = {c['name']: c for c in api[owners]}

    def declared_members(cls):
        return (member for field in fields for member in cls.get(field, []))

    def effective_members(name):
        members = {}
        while name:
            cls = classes[name]
            for member in declared_members(cls):
                members.setdefault(member['name'], member)
            name = cls.get('parent')
        return members

    if args.search:
        needle = args.search.lower()
        if args.class_name == '*':
            candidates = ((name, m) for name, cls in classes.items() for m in declared_members(cls))
        elif args.class_name in classes:
            candidates = ((args.class_name, m) for m in effective_members(args.class_name).values())
        else:
            parser.error('Unknown class: ' + args.class_name)
        print(json.dumps(sorted(f"{name}.{m['name']}" for name, m in candidates
                                if needle in m['name'].lower() or needle in m.get('description', '').lower()),
                         indent=2))
        return
    if not args.member:
        matches = [c for c in [*api[types], *api.get('events', [])] if c['name'] == args.class_name]
        if not matches:
            parser.error('Supply a class and member names, or a type or event name')
        print(json.dumps(matches[0], indent=2))
        return
    if args.class_name not in classes:
        parser.error('Unknown class: ' + args.class_name)
    members = effective_members(args.class_name)
    if any(name not in members for name in args.member):
        parser.error('Unknown members: ' + ', '.join(n for n in args.member if n not in members))
    print(json.dumps({'version': api['application_version'], 'members':
                     {name: members[name] for name in args.member}}, indent=2))


if __name__ == '__main__':
    main()
