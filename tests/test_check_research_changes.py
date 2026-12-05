"""Unit tests for the research change check against the last release."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_research_changes import contract_coverage, violations

ROOT, MIDDLE, LEAF, MOVED, OTHER = ('nullius-root', 'nullius-middle', 'nullius-leaf', 'nullius-moved',
                                    'nullius-other')


def technology(name, prerequisites=(), recipes=()):
    return {'name': name, 'prerequisites': list(prerequisites),
            'effects': [{'type': 'unlock-recipe', 'recipe': recipe} for recipe in recipes]}


def tree(moved_after, leaf_after=(MOVED,), recipes=('nullius-part',)):
    """Return a tree where MOVED follows moved_after and LEAF follows leaf_after."""
    return {name: technology(name, parents, unlocked) for name, parents, unlocked in (
        (ROOT, (), ()), (MIDDLE, (ROOT,), ()), (OTHER, (ROOT,), ()),
        (MOVED, moved_after, recipes), (LEAF, leaf_after, ()))}


class ResearchChangesTest(unittest.TestCase):
    def test_unchanged_tree_passes(self):
        self.assertEqual(violations(tree((MIDDLE,)), tree((MIDDLE,)), {}), [])

    def test_research_that_lost_closure_needs_a_closing_contract(self):
        baseline = tree((MIDDLE,))
        baseline[LEAF]['effects'] = [{'type': 'unlock-recipe', 'recipe': 'nullius-leaf-part'}]
        current = tree((ROOT,))
        current[LEAF]['effects'] = list(baseline[LEAF]['effects'])
        self.assertEqual(violations(baseline, current, {MOVED: {'nullius-part'}}),
                         [f'{LEAF} unlocks nullius-leaf-part without a closing release contract'])
        self.assertEqual(violations(baseline, current,
                                    {MOVED: {'nullius-part'}, LEAF: {'nullius-leaf-part'}}), [])

    def test_research_that_only_gained_closure_keeps_its_unlocks(self):
        baseline = tree((ROOT,))
        baseline[LEAF]['effects'] = [{'type': 'unlock-recipe', 'recipe': 'nullius-leaf-part'}]
        current = tree((MIDDLE,))
        current[LEAF]['effects'] = list(baseline[LEAF]['effects'])
        self.assertEqual(violations(baseline, current, {MOVED: {'nullius-part'}}), [])

    def test_moved_research_needs_a_closing_contract(self):
        self.assertEqual(violations(tree((MIDDLE,)), tree((ROOT,)), {}),
                         [f'{MOVED} unlocks nullius-part without a closing release contract'])

    def test_new_research_needs_a_closing_contract(self):
        baseline = tree((MIDDLE,))
        del baseline[LEAF]
        current = tree((MIDDLE,))
        current[LEAF]['effects'] = [{'type': 'unlock-recipe', 'recipe': 'nullius-leaf-part'}]
        self.assertEqual(violations(baseline, current, {}),
                         [f'{LEAF} unlocks nullius-leaf-part without a closing release contract'])

    def test_unlock_added_to_unmoved_research_needs_a_closing_contract(self):
        current = tree((MIDDLE,), recipes=('nullius-part', 'nullius-new-part'))
        self.assertEqual(violations(tree((MIDDLE,)), current, {}),
                         [f'{MOVED} unlocks nullius-new-part without a closing release contract'])


class ContractCoverageTest(unittest.TestCase):
    def coverage(self, *lines):
        technologies = {**tree((MIDDLE,)), 'nullius-vulcanus-radio-astronomy': technology(
            'nullius-vulcanus-radio-astronomy')}
        with tempfile.TemporaryDirectory() as temporary:
            contract = Path(temporary) / 'contract.args'
            contract.write_text('\n'.join(lines) + '\n')
            return contract_coverage(technologies, [contract])

    def test_contract_covers_crafted_and_selected_recipes_at_its_research(self):
        found = self.coverage('--technology', MOVED, '--technology', MIDDLE, '--require-no-additional-technologies',
                              '--craft', 'nullius-part', 'nullius-rod=1', '--recipe',
                              'nullius-rod=nullius-rod-rolling', '--recipe', 'nullius-bar=nullius-bar-casting')
        self.assertEqual(found[MOVED], {'nullius-part', 'nullius-rod-rolling'})
        self.assertEqual(found[MIDDLE], set())

    def test_contract_without_closure_requirement_covers_nothing(self):
        self.assertEqual(self.coverage('--technology', MOVED, '--craft', 'nullius-part'), {})

    def test_correlation_may_name_radio_astronomy_beyond_the_closure(self):
        found = self.coverage('--technology', MOVED, '--technology', 'nullius-vulcanus-radio-astronomy',
                              '--require-no-additional-technologies', '--craft', 'nullius-correlate-vulcanus',
                              '--craft', 'nullius-part')
        self.assertEqual(found[MOVED], {'nullius-correlate-vulcanus'})


if __name__ == '__main__':
    unittest.main()
