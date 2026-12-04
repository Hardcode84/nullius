"""Regression tests for the move of Nauvis biology research onto Gleba lines."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_biology_research import (BIOCHEMISTRY_1, BIOLOGY_1, BIOLOGY_2, FORMER_PREREQUISITES, NANOTECHNOLOGY_1,
                                    PACKS, RECIPE_UNLOCKS, violations)

SINGLE_LAYER = FORMER_PREREQUISITES[BIOLOGY_1][1]
FILTRATION = 'nullius-filtration-2'


def tree():
    # Biology 2 keeps Single-layer Materials through its own industrial prerequisite.
    parents = {BIOCHEMISTRY_1: [], NANOTECHNOLOGY_1: [], SINGLE_LAYER: [NANOTECHNOLOGY_1],
               FILTRATION: [SINGLE_LAYER], BIOLOGY_1: [BIOCHEMISTRY_1, NANOTECHNOLOGY_1],
               BIOLOGY_2: [BIOLOGY_1, FILTRATION]}
    technologies = {name: {'name': name, 'prerequisites': list(prerequisites), 'effects': [],
                           'unit': {'count': 1, 'time': 1, 'ingredients': [[pack, 1] for pack in PACKS.get(name, [])]}}
                    for name, prerequisites in parents.items()}
    for recipe, technology in RECIPE_UNLOCKS.items():
        technologies[technology]['effects'].append({'type': 'unlock-recipe', 'recipe': recipe})
    return technologies


class BiologyResearchTest(unittest.TestCase):
    def test_moved_tree_passes(self):
        self.assertEqual(violations(tree()), [])

    def test_former_prerequisites_are_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_1]['prerequisites'] = list(FORMER_PREREQUISITES[BIOLOGY_1])
        self.assertIn(f'{BIOLOGY_1} prerequisites: expected {sorted([BIOCHEMISTRY_1, NANOTECHNOLOGY_1])}, '
                      f'found {sorted(FORMER_PREREQUISITES[BIOLOGY_1])}', violations(technologies))

    def test_dependent_losing_single_layer_materials_is_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_2]['prerequisites'] = [BIOLOGY_1]
        self.assertIn(f"{BIOLOGY_2} closure: lost {[SINGLE_LAYER]}, gained []",
                      violations(technologies))

    def test_ordinary_pack_bill_is_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_1]['unit']['ingredients'] = [['nullius-biochemistry-pack', 1]]
        self.assertIn(f"{BIOLOGY_1} packs: expected {sorted(PACKS[BIOLOGY_1])}, found ['nullius-biochemistry-pack']",
                      violations(technologies))

    def test_cellulose_at_biology_1_is_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_1]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-cellulose'})
        self.assertIn(f'nullius-cellulose: expected {BIOLOGY_2}, found {sorted([BIOLOGY_1, BIOLOGY_2])}',
                      violations(technologies))


if __name__ == '__main__':
    unittest.main()
