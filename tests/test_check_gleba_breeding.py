"""Regression tests for the Gleba bred-origin cost check."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_gleba_breeding import violations

ROCK, MATS = 'nullius-gleba-rock', 'nullius-mat-sample'


def costs(bred_seconds, bred_rock, bred_mats):
    return {'algae': {'bred': {'machine_seconds': bred_seconds, 'raw_inputs': {ROCK: bred_rock, MATS: bred_mats}},
                      'engineered': {'machine_seconds': 100, 'raw_inputs': {ROCK: 100, MATS: 100}}}}


class GlebaBreedingTest(unittest.TestCase):
    def test_cheaper_bred_origin_passes(self):
        self.assertEqual(violations(costs(50, 50, 50)), [])

    def test_slower_bred_origin_is_rejected(self):
        self.assertEqual(violations(costs(100, 50, 50)),
                         ['algae: bred origin takes 100 machine seconds, engineered 100'])

    def test_each_raw_input_is_compared_separately(self):
        self.assertEqual(violations(costs(50, 50, 150)),
                         [f'algae: bred origin uses 150 {MATS}, engineered 100'])


if __name__ == '__main__':
    unittest.main()
