"""Research bills and checkpoint gates use native research state."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from audit_factorio_research import audit, costs


class ResearchAuditTests(unittest.TestCase):
    def test_native_formula_count_and_automatic_checkpoint_cost(self):
        data = {'technology': {
            'research': {'unit': {'count_formula': 'L*10', 'time': 60,
                                  'ingredients': [['science', 2]]}},
            'nullius-checkpoint-test': {'unit': {'count': 999, 'time': 60,
                                                'ingredients': [['science', 10]]}},
        }}
        bill = costs(data, {'research': {'count': 30, 'level': 3}}, data['technology'])
        self.assertEqual(bill['packs'], {'science': 60})
        self.assertEqual(bill['lab_hours_at_speed_one'], 0.5)
        self.assertEqual(bill['formula_levels'][0]['level'], 3)

    def test_pack_cannot_unlock_itself_and_character_has_placement_item(self):
        data = {
            'technology': {
                'science': {'unit': {'count': 1, 'time': 1, 'ingredients': [['pack', 1]]},
                            'effects': [{'type': 'unlock-recipe', 'recipe': 'pack'}]},
                'nullius-checkpoint-body': {},
            },
            'recipe': {
                'pack': {'name': 'pack', 'results': [{'name': 'pack', 'amount': 1}]},
                'body': {'name': 'body', 'results': [{'name': 'body-item', 'amount': 1}]},
            },
            'item': {'body-item': {'place_result': 'body'}},
            'character': {'body': {}},
        }
        runtime = {
            'factorio_version': 'test', 'enabled_recipes': ['body'],
            'research': {n: {'enabled': True, 'count': 1, 'level': 1} for n in data['technology']},
            'definitions': {'body': [[3, 1, 1, [['body']]]]},
        }
        report = audit(data, runtime, {'milestones': [], 'supply_rates_per_minute': [120], 'largest_costs': 1,
                                       'mission_goals': {'pack': ['pack']}})
        self.assertEqual(report['science_gate_gaps'][0]['technology'], 'science')
        self.assertEqual(report['checkpoint_gaps'], [])
        self.assertEqual(report['checkpoints'][0]['status'], 'gate_open')
        data['recipe']['body']['results'][0]['shared_probability'] = {'min': .5, 'max': .5}
        report = audit(data, runtime, {'milestones': [], 'supply_rates_per_minute': [120], 'largest_costs': 1,
                                       'mission_goals': {'pack': ['pack']}})
        self.assertEqual(report['checkpoints'][0]['status'], 'missing_action_gate')

    def test_mission_goals_split_branches_into_required_optional_and_post_game_research(self):
        data = {'technology': {
            'gate': {'unit': {'count': 10, 'time': 30, 'ingredients': [['common', 1]]}},
            'first': {'prerequisites': ['gate'], 'unit': {'count': 5, 'time': 60, 'ingredients': [['planet', 2]]},
                      'effects': [{'type': 'unlock-recipe', 'recipe': 'drone'}]},
            'cheap': {'prerequisites': ['gate'], 'unit': {'count': 1, 'time': 60, 'ingredients': [['common', 1]]},
                      'effects': [{'type': 'unlock-recipe', 'recipe': 'cheap-drone'}]},
            'side': {'prerequisites': ['gate'], 'unit': {'count': 3, 'time': 60, 'ingredients': [['planet', 1]]}},
            'second': {'prerequisites': ['first', 'cheap'], 'unit': {'count': 4, 'time': 60,
                                                                   'ingredients': [['planet', 1], ['common', 1]]}},
        }, 'recipe': {'drone': {'name': 'drone', 'results': [{'name': 'drone', 'amount': 1}]},
                      'cheap-drone': {'name': 'cheap-drone', 'results': [{'name': 'cheap-drone', 'amount': 1}]}}}
        runtime = {'factorio_version': 'test', 'enabled_recipes': [], 'definitions': {},
                   'research': {name: {'enabled': True, 'count': tech['unit']['count'], 'level': 1}
                                for name, tech in data['technology'].items()}}
        # The goal scores with either drone, so only research that both unlocks need is required.
        report = audit(data, runtime, {'milestones': [], 'supply_rates_per_minute': [60], 'largest_costs': 1,
                                       'mission_goals': {'goal': ['drone'], 'either': ['drone', 'cheap-drone']},
                                       'pack_groups': {'Planet': ['planet']}})
        self.assertEqual((report['mission']['technologies'], report['mission']['post_game']), (2, ['second']))
        branch = report['pack_groups']['Planet']
        self.assertEqual((branch['mission']['technologies'], branch['mission']['gates']), (1, ['gate']))
        self.assertEqual(branch['mission']['own']['packs'], {'planet': 10})
        self.assertEqual(branch['mission']['outside_prerequisites']['packs'], {'common': 10})
        self.assertEqual([row['technology'] for row in branch['optional']['rows']], ['side'])
        self.assertEqual(branch['post_game']['gates'], ['cheap', 'first'])
        self.assertEqual(branch['post_game']['own']['packs'], {'common': 4, 'planet': 4})

if __name__ == '__main__':
    unittest.main()
