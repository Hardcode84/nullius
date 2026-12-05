"""Unit tests for the research tree structure check."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import check_research_tree as tree_check



def technology(name, prerequisites=(), packs=('nullius-low-pack',), effects=None, count=10):
    """Return a lab technology that by default unlocks a recipe of its own."""
    return {'name': name, 'prerequisites': list(prerequisites),
            'effects': unlock(name + '-recipe') if effects is None else list(effects),
            'unit': {'count': count, 'time': 5, 'ingredients': [[pack, 1] for pack in packs]}}


def recipe(name, enabled=False, **fields):
    return {'name': name, 'enabled': enabled, 'results': [{'type': 'item', 'name': name, 'amount': 1}], **fields}


def boxed(name, **fields):
    return recipe(name, results=[{'type': 'item', 'name': 'nullius-box-plate', 'amount': 1}], **fields)


def unlock(name):
    return [{'type': 'unlock-recipe', 'recipe': name}]


def violations(*technologies, recipes=()):
    """Return the violations of a tree with low, middle, and side packs unlocked in that order."""
    base = [
        technology('nullius-low-science', packs=(), effects=unlock('nullius-low-pack')),
        technology('nullius-middle-science', ['nullius-low-science'], effects=unlock('nullius-middle-pack')),
        technology('nullius-side-science', ['nullius-low-science'], effects=unlock('nullius-side-pack')),
    ]
    all_technologies = [*base, *technologies]
    unlocked = {e['recipe'] for t in all_technologies for e in t['effects'] if e['type'] == 'unlock-recipe'}
    data = {'planet': {'nauvis': {}, 'nullius-hot': {'surface_properties': {'heat': 200}}},
            'surface': {'space-platform': {'surface_properties': {'heat': 0}}},
            'surface-property': {'heat': {'default_value': 15}},
            'character': {'character': {'crafting_categories': ['crafting', 'packaging']}},
            'assembling-machine': {'hot-press': {'crafting_categories': ['hot-pressing'],
                                                'surface_conditions': [{'property': 'heat', 'min': 100}]}},
            'technology': {t['name']: t for t in all_technologies},
            'recipe': {r['name']: r for r in [*(recipe(name) for name in sorted(unlocked)), *recipes]}}
    return {kind: rows for kind, rows in tree_check.violations(data).items() if rows}


class ResearchTreeCheckTest(unittest.TestCase):
    def test_reference_tree_passes(self):
        self.assertEqual(violations(technology('nullius-work', ['nullius-middle-science'], ['nullius-middle-pack'])), {})

    def test_pack_unlocked_only_by_a_later_technology_is_unavailable(self):
        self.assertEqual(violations(technology('nullius-early', [], ['nullius-middle-pack'])),
                         {'unavailable_packs': [{'technology': 'nullius-early', 'pack': 'nullius-middle-pack'}]})

    def test_pack_made_only_on_an_unreached_planet_is_unavailable(self):
        hot = [{'property': 'heat', 'min': 100}]
        reach = [{'type': 'unlock-space-location', 'space_location': 'nullius-hot'}]
        found = violations(
            technology('nullius-hot-science', ['nullius-low-science'], effects=unlock('nullius-hot-pack')),
            technology('nullius-hot-probe', ['nullius-low-science'], effects=reach),
            technology('nullius-early', ['nullius-hot-science'], ['nullius-hot-pack']),
            technology('nullius-later', ['nullius-hot-science', 'nullius-hot-probe'], ['nullius-hot-pack']),
            recipes=[recipe('nullius-hot-pack', surface_conditions=hot)])
        self.assertEqual(found, {
            'unavailable_packs': [{'technology': 'nullius-early', 'pack': 'nullius-hot-pack'}],
            'planet_unlocks': [{'recipe': 'nullius-hot-pack', 'technology': 'nullius-hot-science',
                                'surfaces': ['nullius-hot']}]})

    def test_planet_recipe_needs_research_that_opens_its_surface(self):
        hot = [{'property': 'heat', 'min': 100}]
        cold = [{'property': 'heat', 'max': 0}]
        reach = [{'type': 'unlock-space-location', 'space_location': 'nullius-hot'}]
        found = violations(
            technology('nullius-hot-probe', ['nullius-low-science'], effects=reach),
            technology('nullius-orbit', ['nullius-low-science'], effects=[{'type': 'unlock-space-platforms'}]),
            technology('nullius-mass-production', ['nullius-low-science'], effects=[
                *unlock('nullius-boxed-hot-plate'), *unlock('nullius-boxed-pressed-plate'),
                *unlock('nullius-boxed-gas-plate'), *unlock('nullius-sealed-plate'), *unlock('nullius-hot-plate'),
                *unlock('nullius-cold-plate'), *unlock('nullius-boxed-plate'), *unlock('nullius-boxed-void-plate')]),
            technology('nullius-bulk-hot', ['nullius-mass-production', 'nullius-hot-probe'],
                       effects=unlock('nullius-boxed-hot-rod')),
            technology('nullius-orbital-plate', ['nullius-orbit'], effects=unlock('nullius-cold-rod')),
            recipes=[boxed('nullius-boxed-hot-plate', surface_conditions=hot),
                     boxed('nullius-boxed-gas-plate', ingredients=[{'type': 'fluid', 'name': 'hot-gas', 'amount': 5}]),
                     recipe('nullius-hot-gas', enabled=True, surface_conditions=hot,
                            results=[{'type': 'fluid', 'name': 'hot-gas', 'amount': 5}]),
                     recipe('nullius-sealed-plate', surface_conditions=hot, results=[{'type': 'item', 'name': 'plate', 'amount': 5}],
                            ingredients=[{'type': 'item', 'name': 'nullius-box-plate', 'amount': 1}]),
                     recipe('nullius-hot-plate', surface_conditions=hot),
                     recipe('nullius-cold-plate', surface_conditions=cold), recipe('nullius-cold-rod', surface_conditions=cold),
                     boxed('nullius-boxed-pressed-plate', category='hot-pressing'),
                     boxed('nullius-boxed-plate'), boxed('nullius-boxed-void-plate', category='void'),
                     boxed('nullius-boxed-hot-rod', surface_conditions=hot)])
        hot_row = {'technology': 'nullius-mass-production', 'surfaces': ['nullius-hot']}
        self.assertEqual(found, {'planet_unlocks': [
            {'recipe': 'nullius-boxed-gas-plate', **hot_row}, {'recipe': 'nullius-boxed-hot-plate', **hot_row},
            {'recipe': 'nullius-boxed-pressed-plate', **hot_row},
            {'recipe': 'nullius-boxed-void-plate', 'technology': 'nullius-mass-production', 'surfaces': []},
            {'recipe': 'nullius-cold-plate', 'technology': 'nullius-mass-production', 'surfaces': ['space-platform']},
            {'recipe': 'nullius-hot-plate', **hot_row}, {'recipe': 'nullius-sealed-plate', **hot_row},
        ]})

    def test_planet_boxed_recipe_never_precedes_its_ordinary_boxed_counterpart(self):
        hot = [{'property': 'heat', 'min': 100}]
        reach = [{'type': 'unlock-space-location', 'space_location': 'nullius-hot'}]
        found = violations(
            technology('nullius-hot-probe', ['nullius-low-science'], effects=[*reach, *unlock('nullius-hot-plate'),
                                                                               *unlock('nullius-packed-plate')]),
            technology('nullius-mass-production', ['nullius-low-science'], effects=unlock('nullius-boxed-plate')),
            technology('nullius-early-hot', ['nullius-hot-probe'], effects=unlock('nullius-boxed-early-plate')),
            technology('nullius-bulk-hot', ['nullius-mass-production', 'nullius-hot-probe'],
                       effects=unlock('nullius-boxed-hot-rod')),
            recipes=[boxed('nullius-boxed-plate'), boxed('nullius-packed-plate', category='packaging'),
                     recipe('nullius-hot-plate', surface_conditions=hot, results=[{'type': 'item', 'name': 'nullius-boxed-plate', 'amount': 1}]),
                     boxed('nullius-boxed-early-plate', surface_conditions=hot),
                     boxed('nullius-boxed-hot-rod', surface_conditions=hot)])
        self.assertEqual(found, {'planet_boxed_bypasses': [
            {'recipe': 'nullius-boxed-early-plate', 'technology': 'nullius-early-hot',
             'counterparts': ['nullius-boxed-plate'], 'counterpart_unlocks': ['nullius-mass-production']}]})

    def test_bulk_recipe_never_precedes_its_ordinary_counterpart(self):
        def item(name, amount):
            return {'type': 'item', 'name': name, 'amount': amount}

        def unbox(name):
            return recipe('nullius-unbox-' + name, True, category='packaging', ingredients=[item('nullius-box-' + name, 1)],
                          results=[item('nullius-' + name, 5)])

        def well(fluid):
            return recipe('nullius-' + fluid + '-well', True, results=[{'type': 'fluid', 'name': 'nullius-' + fluid,
                                                                        'amount': 10}])
        smelt = dict(ingredients=[item('nullius-ore', 2), {'type': 'fluid', 'name': 'nullius-methane', 'amount': 10}],
                     results=[item('nullius-plate', 1)])
        bulk = dict(ingredients=[item('nullius-box-ore', 2), {'type': 'fluid', 'name': 'nullius-compressed-methane',
                                                               'amount': 10}],
                    results=[item('nullius-box-plate', 1)])
        late = technology('nullius-smelting', ['nullius-middle-science'], effects=unlock('nullius-plate-smelting'))
        recipes = [unbox('ore'), unbox('plate'), well('methane'), well('compressed-methane'),
                   recipe('nullius-plate-smelting', **smelt),
                   recipe('nullius-boxed-plate-smelting', **bulk)]
        self.assertEqual(violations(late, technology('nullius-bulk', ['nullius-smelting'],
                                                     effects=unlock('nullius-boxed-plate-smelting')),
                                    recipes=recipes), {})
        found = violations(late, technology('nullius-early-bulk', ['nullius-low-science'],
                                            effects=unlock('nullius-boxed-plate-smelting')), recipes=recipes)
        self.assertEqual(found, {'bulk_bypasses': [
            {'recipe': 'nullius-boxed-plate-smelting', 'technology': 'nullius-early-bulk',
             'counterparts': ['nullius-plate-smelting'], 'counterpart_unlocks': ['nullius-smelting']}]})

    def test_reversible_recipes_admit_no_productivity(self):
        def fluid(name, amount):
            return {'type': 'fluid', 'name': name, 'amount': amount}
        absorb = recipe('nullius-absorb', True, ingredients=[fluid('nullius-gas', 35), fluid('nullius-water', 40)],
                        results=[fluid('nullius-acid', 40)])
        strip = recipe('nullius-strip', True, ingredients=[fluid('nullius-acid', 40)],
                       results=[fluid('nullius-gas', 30), fluid('nullius-water', 35)])
        self.assertEqual(violations(recipes=[absorb, strip]), {})
        absorb['allow_productivity'] = True
        self.assertEqual(violations(recipes=[absorb, strip]), {'productive_reversals': [
            {'recipe': 'nullius-absorb', 'reverse': 'nullius-strip'}]})
        absorb['maximum_productivity'] = 0
        self.assertEqual(violations(recipes=[absorb, strip]), {})

    def test_checkpoint_marker_needs_its_pack_in_the_closure(self):
        self.assertEqual(violations(
            technology('nullius-checkpoint-early', ['nullius-low-science'], ['nullius-middle-pack'], effects=[]),
            technology('nullius-after', ['nullius-checkpoint-early'])),
            {'checkpoint_markers': [{'checkpoint': 'nullius-checkpoint-early', 'packs': ['nullius-middle-pack']}]})

    def test_effectless_lab_technology_is_a_violation_but_checkpoint_and_trigger_are_not(self):
        trigger = technology('nullius-trigger', effects=[])
        del trigger['unit']
        trigger['research_trigger'] = {'type': 'mine-entity', 'entities': ['wreck']}
        self.assertEqual(violations(
            trigger,
            technology('nullius-gate', ['nullius-low-science'], effects=[]),
            technology('nullius-checkpoint-gate', ['nullius-low-science'], effects=[]),
            technology('nullius-after', ['nullius-gate', 'nullius-checkpoint-gate', 'nullius-trigger'])),
            {'effectless': ['nullius-gate']})

    def test_checkpoint_without_dependents_is_orphaned(self):
        self.assertEqual(violations(technology('nullius-checkpoint-alone', ['nullius-low-science'], effects=[])),
                         {'orphan_checkpoints': ['nullius-checkpoint-alone']})

    def test_series_level_with_only_lower_packs_regresses(self):
        self.assertEqual(violations(
            technology('nullius-series-1', ['nullius-middle-science'], ['nullius-middle-pack']),
            technology('nullius-series-2', ['nullius-series-1'], ['nullius-low-pack'])),
            {'tier_regressions': [{'technology': 'nullius-series-2', 'previous': 'nullius-series-1',
                                   'higher_previous_packs': ['nullius-middle-pack'],
                                   'packs': ['nullius-low-pack']}]})

    def test_series_level_with_a_sibling_pack_does_not_regress(self):
        self.assertEqual(violations(
            technology('nullius-series-1', ['nullius-middle-science'], ['nullius-middle-pack']),
            technology('nullius-series-2', ['nullius-series-1', 'nullius-side-science'], ['nullius-side-pack'])), {})

    def test_series_level_outside_its_predecessor_closure_is_detached(self):
        self.assertEqual(violations(
            technology('nullius-series-1', ['nullius-middle-science'], ['nullius-middle-pack']),
            technology('nullius-series-2', ['nullius-low-science'], ['nullius-low-pack'])),
            {'detached_series': [{'technology': 'nullius-series-2', 'previous': 'nullius-series-1'}]})

    def test_exempt_detached_level_passes(self):
        name = next(iter(tree_check.DETACHED_LEVELS))
        previous = name.rsplit('-', 1)[0] + '-' + str(int(name.rsplit('-', 1)[1]) - 1)
        self.assertEqual(violations(technology(previous, ['nullius-low-science']),
                                    technology(name, ['nullius-low-science'])), {})

    def test_technology_outside_the_tree_is_ignored_and_reported_as_a_prerequisite(self):
        self.assertEqual(violations(
            technology('vanilla-gate', [], ['vanilla-pack'], effects=[]),
            technology('nullius-after-vanilla', ['vanilla-gate', 'nullius-low-science'])),
            {'foreign_prerequisites': [{'technology': 'nullius-after-vanilla', 'prerequisites': ['vanilla-gate']}]})

    def test_unlock_after_another_unlock_of_the_same_recipe_is_redundant(self):
        # Independent unlockers of the side pack are alternative entry points.
        self.assertEqual(violations(
            technology('nullius-again', ['nullius-middle-science'], effects=unlock('nullius-middle-pack')),
            technology('nullius-elsewhere', ['nullius-low-science'], effects=unlock('nullius-side-pack'))),
            {'redundant_unlocks': [{'recipe': 'nullius-middle-pack',
                                    'unlocked_by': ['nullius-again', 'nullius-middle-science'],
                                    'redundant': ['nullius-again']}]})

    def test_hidden_and_never_unlocked_recipes(self):
        self.assertEqual(violations(
            technology('nullius-hides', ['nullius-low-science'], effects=unlock('nullius-hidden')),
            recipes=[recipe('nullius-hidden', hidden=True), recipe('nullius-orphan')]),
            {'hidden_unlocks': ['nullius-hidden'], 'never_unlocked': ['nullius-orphan']})


if __name__ == "__main__":
    unittest.main()
