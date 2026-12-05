"""Correlation contracts reject missing planets, media loss, and productivity."""
import copy
import itertools
import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_astronomy import PLANETS, ladder_violations, recording_violations


class CorrelationTests(unittest.TestCase):
    def setUp(self):
        self.data = {'recipe': {}}
        for size in range(1, len(PLANETS) + 1):
            for planets in itertools.combinations(PLANETS, size):
                count = 20 if size == 1 else 10
                self.data['recipe']['nullius-correlate-' + '-'.join(planets)] = {
                    'ingredients': [{'name': f'nullius-{p}-interferometric-recording', 'amount': count} for p in planets],
                    'results': [{'name': 'nullius-astronomy-pack', 'amount': 1 if size == 1 else 5 * size * (size - 1)},
                                {'name': 'nullius-blank-recording-module', 'amount': count * size}],
                    'maximum_productivity': 0,
                }

    def test_ladder(self):
        self.assertEqual(ladder_violations(self.data), [])

    def test_contract_mutations(self):
        name = 'nullius-correlate-fulgora-nauvis'
        for mutation in ('repeated', 'blank-loss', 'productivity', 'missing', 'flat-yield'):
            with self.subTest(mutation=mutation):
                data = copy.deepcopy(self.data)
                recipe = data['recipe'][name]
                if mutation == 'repeated':
                    recipe['ingredients'][1]['name'] = recipe['ingredients'][0]['name']
                elif mutation == 'blank-loss':
                    recipe['results'][1]['amount'] -= 1
                elif mutation == 'productivity':
                    recipe['maximum_productivity'] = 1
                elif mutation == 'flat-yield':
                    recipe['results'][0]['amount'] = 1
                else:
                    del data['recipe'][name]
                self.assertTrue(ladder_violations(data))


class RecordingTests(unittest.TestCase):
    # Vulcanus and Gleba share a magnetic field; pressure tells them apart.
    PROPERTIES = {'fulgora': (99, 800), 'gleba': (25, 2000), 'nauvis': (90, 1000), 'vulcanus': (25, 4000)}

    def data(self, keys):
        planets = {('nauvis' if p == 'nauvis' else 'nullius-' + p): {'surface_properties': {
            'magnetic-field': field, 'pressure': pressure}} for p, (field, pressure) in self.PROPERTIES.items()}
        recipes = {}
        for planet, (field, pressure) in self.PROPERTIES.items():
            values = {'magnetic-field': field, 'pressure': pressure}
            recipes[f'nullius-{planet}-interferometric-recording'] = {'surface_conditions': [
                {'property': key, 'min': values[key], 'max': values[key]} for key in keys]}
        return {'planet': planets, 'recipe': recipes, 'surface-property': {
            'magnetic-field': {'default_value': 90}, 'pressure': {'default_value': 1000}}}

    def test_field_and_pressure_identify_each_planet(self):
        self.assertEqual(recording_violations(self.data(['magnetic-field', 'pressure'])), [])

    def test_field_alone_admits_vulcanus_and_gleba_together(self):
        self.assertEqual(recording_violations(self.data(['magnetic-field'])), [
            "gleba recording is admitted on ['gleba', 'vulcanus']",
            "vulcanus recording is admitted on ['gleba', 'vulcanus']"])
