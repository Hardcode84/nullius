"""Regression tests for the deep copper supply productivity check."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_deep_copper_supply import FIXED_SUPPLY, violations

RESEARCH = 'nullius-mining-productivity-1'


def data():
    return {'technology': {RESEARCH: {'name': RESEARCH, 'prerequisites': [], 'effects': []}},
            'recipe': {name: {'name': name, 'allow_productivity': False} for name in FIXED_SUPPLY}}


class DeepCopperSupplyTest(unittest.TestCase):
    def test_supply_without_productivity_passes(self):
        self.assertEqual(violations(data()), [])

    def test_deep_filtration_productivity_is_rejected(self):
        prototypes = data()
        prototypes['recipe']['nullius-deep-slurry-filtration']['allow_productivity'] = True
        self.assertEqual(violations(prototypes), ['nullius-deep-slurry-filtration permits productivity'])

    def test_productivity_research_on_deep_supply_is_rejected(self):
        prototypes = data()
        prototypes['technology'][RESEARCH]['effects'].append(
            {'type': 'change-recipe-productivity', 'recipe': 'nullius-boxed-deep-slurry-filtration', 'change': 0.01})
        self.assertEqual(violations(prototypes),
                         [f'{RESEARCH} changes nullius-boxed-deep-slurry-filtration productivity'])


if __name__ == '__main__':
    unittest.main()
