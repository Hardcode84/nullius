"""Regression tests for the life-root check."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from analyze_factorio_prereqs import TestFailure
from check_life_root import violations

ORIGIN = 'isolate'


def part(kind, name):
    return {'type': kind, 'name': name, 'amount': 1}


def data(recipes, items=None, living_items=('culture', 'stock')):
    """Return resolved data with the given recipes; mats and culture are always items."""
    all_items = {'mats': {}, 'culture': {}, 'stock': {}, 'sugar': {}}
    all_items.update(items or {})
    return {
        'mod-data': {'nullius-living': {'data': {'items': list(living_items), 'fluids': ['bacteria'],
                                                 'origins': [ORIGIN]}}},
        'item': all_items,
        'fluid': {'bacteria': {}},
        'recipe': {ORIGIN: {'ingredients': [part('item', 'mats')], 'results': [part('item', 'culture')]},
                   **recipes},
    }


class LifeRootTest(unittest.TestCase):
    def test_life_from_life_passes(self):
        recipes = {'grow': {'ingredients': [part('fluid', 'bacteria'), part('item', 'sugar')],
                            'results': [part('item', 'stock')]},
                   'harvest': {'ingredients': [part('item', 'stock')], 'results': [part('item', 'sugar')]}}
        self.assertEqual(violations(data(recipes)), [])

    def test_life_from_non_living_matter_is_rejected(self):
        recipes = {'synthesize': {'ingredients': [part('item', 'sugar')],
                                  'results': [part('item', 'stock'), part('item', 'sugar')]}}
        self.assertEqual(violations(data(recipes)), ['recipe synthesize makes stock without a living ingredient'])

    def test_living_fluid_product_is_checked(self):
        recipes = {'brew': {'ingredients': [part('item', 'sugar')], 'results': [part('fluid', 'bacteria')]}}
        self.assertEqual(violations(data(recipes)), ['recipe brew makes bacteria without a living ingredient'])

    def test_origin_must_make_life_from_non_living_matter(self):
        recipes = {ORIGIN: {'ingredients': [part('item', 'culture')], 'results': [part('item', 'culture')]}}
        self.assertEqual(violations(data(recipes)), [f'life origin {ORIGIN} is not an origin of life'])

    def test_non_living_item_may_not_spoil_into_life(self):
        items = {'sugar': {'spoil_result': 'stock'}, 'stock': {'spoil_result': 'culture'}}
        self.assertEqual(violations(data({}, items)), ['non-living sugar spoils into stock'])

    def test_unknown_living_name_fails(self):
        with self.assertRaisesRegex(TestFailure, 'living item ghost is not a prototype'):
            violations(data({}, living_items=('culture', 'ghost')))


if __name__ == '__main__':
    unittest.main()
