"""Regression tests for the move of Nauvis biology research onto Gleba lines."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from check_biology_research import (BRANCH, contract_coverage, coverage_violations, ARCHIVE_1, ARCHIVE_2, ECOLOGY, BIOCHEMISTRY_1, BIOCHEMISTRY_2, BIOCHEMISTRY_3, BIOCHEMISTRY_4, BIOCHEMISTRY_5,
                                    BIOCHEMISTRY_6, BIOCHEMISTRY_8, ZOOLOGY_2, ZOOLOGY_3,
                                    BIOLOGY_1, BIOLOGY_2, BOTANY_1, BOTANY_2, FORMER_PREREQUISITES, NANOTECHNOLOGY_1,
                                    PACKS, PREREQUISITES, RECIPE_UNLOCKS, STRAIN_ISOLATION, STRAIN_SELECTION, ZOOLOGY_1,
                                    violations)

SINGLE_LAYER = 'nullius-single-layer-materials'
FILTRATION = 'nullius-filtration-2'
BARRELING = 'nullius-barreling-4'
NITROGEN = 'nullius-nitrogen-chemistry-3'
MINING = 'nullius-mining-productivity-17'
VOLCANISM = 'nullius-volcanism-2'
SOLAR = 'nullius-solar-thermal-power-3'
SENSORS = 'nullius-sensors-4'
BIOCHEMISTRY_7 = 'nullius-biochemistry-7'
ASTRONOMY = 'nullius-astronomy'
CYBERNETICS = 'nullius-checkpoint-cybernetics'


def tree():
    # Energy Storage 4 carries the former industrial closure into Biochemistry 2; Nitrogen
    # Chemistry 3 keeps Barreling 4 directly; Biochemistry 3 keeps Botany 1's former
    # prerequisites directly, Biochemistry 4 Zoology 1's, Biochemistry 5 Botany 2's and
    # Biochemistry 6 Zoology 2's and Biochemistry 8 Zoology 3's and Genetic Archive 1's.
    parents = {BIOCHEMISTRY_1: [], NANOTECHNOLOGY_1: [], SINGLE_LAYER: [NANOTECHNOLOGY_1],
               FILTRATION: [SINGLE_LAYER], BARRELING: [], STRAIN_ISOLATION: [BIOCHEMISTRY_1],
               STRAIN_SELECTION: [STRAIN_ISOLATION], 'nullius-energy-storage-4': [FILTRATION, BARRELING],
               'nullius-mineral-processing-3': [], **PREREQUISITES, NITROGEN: [BIOLOGY_2, FILTRATION, BARRELING],
               MINING: [], VOLCANISM: [], BIOCHEMISTRY_3: [BOTANY_1, BIOCHEMISTRY_2, NITROGEN, MINING],
               BIOCHEMISTRY_4: [BIOCHEMISTRY_3, ZOOLOGY_1, VOLCANISM], 'nullius-physics': [], SOLAR: [],
               BIOCHEMISTRY_5: [BIOCHEMISTRY_4, BOTANY_2, SOLAR], SENSORS: [],
               BIOCHEMISTRY_6: [BIOCHEMISTRY_5, ZOOLOGY_2, SENSORS], CYBERNETICS: [], ASTRONOMY: [],
               'nullius-gleba-radio-astronomy': [ASTRONOMY], BIOCHEMISTRY_7: [],
               # The audit checks only the unlocks of Evolution 2-7.
               **{f'nullius-evolution-{tier}': [] for tier in range(2, 8)},
               'nullius-miniaturization-3': [], 'nullius-broadcasting-5': [],
               **{name: [] for name in ('nullius-air-separation-5', 'nullius-checkpoint-antimatter',
                                        'nullius-checkpoint-solar-panel', 'nullius-checkpoint-android-2',
                                        'nullius-cybernetics-6', 'nullius-parallel-computing-4',
                                        'nullius-locomotion-5', 'nullius-wildlife-management-2')},
               'nullius-optimization-6': [], BIOCHEMISTRY_8: [ZOOLOGY_3, ARCHIVE_1, CYBERNETICS, BIOCHEMISTRY_7]}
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

    def test_dependent_losing_a_former_industrial_prerequisite_is_rejected(self):
        technologies = tree()
        technologies[NITROGEN]['prerequisites'] = [BIOLOGY_2, FILTRATION]
        self.assertIn(f"{NITROGEN} closure: lost {[BARRELING]}, gained {sorted([STRAIN_ISOLATION, STRAIN_SELECTION])}",
                      violations(technologies))

    def test_ordinary_pack_bill_is_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_1]['unit']['ingredients'] = [['nullius-biochemistry-pack', 1]]
        self.assertIn(f"{BIOLOGY_1} packs: expected {sorted(PACKS[BIOLOGY_1])}, found ['nullius-biochemistry-pack']",
                      violations(technologies))

    def test_cellulose_at_biology_1_is_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_1]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-cellulose'})
        self.assertIn(f'nullius-cellulose: expected {BIOCHEMISTRY_2}, found {sorted([BIOCHEMISTRY_2, BIOLOGY_1])}',
                      violations(technologies))

    def test_dependent_losing_botany_1_former_prerequisite_is_rejected(self):
        technologies = tree()
        technologies[BIOCHEMISTRY_3]['prerequisites'] = [BOTANY_1, BIOCHEMISTRY_2, NITROGEN]
        self.assertIn(f"{BIOCHEMISTRY_3} closure: lost {[MINING]}, gained {sorted([STRAIN_ISOLATION, STRAIN_SELECTION])}",
                      violations(technologies))

    def test_dependent_losing_zoology_1_former_prerequisite_is_rejected(self):
        technologies = tree()
        technologies[BIOCHEMISTRY_4]['prerequisites'] = [BIOCHEMISTRY_3, ZOOLOGY_1]
        self.assertIn(f"{BIOCHEMISTRY_4} closure: lost {[VOLCANISM]}, gained {sorted([STRAIN_ISOLATION, STRAIN_SELECTION])}",
                      violations(technologies))

    def test_wood_milling_at_botany_2_is_rejected(self):
        technologies = tree()
        technologies[BOTANY_2]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-wood'})
        self.assertIn(f'nullius-wood: expected {BIOCHEMISTRY_5}, found {sorted([BIOCHEMISTRY_5, BOTANY_2])}',
                      violations(technologies))

    def test_fish_disposal_at_zoology_2_is_rejected(self):
        technologies = tree()
        technologies[ZOOLOGY_2]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-fish-disposal'})
        self.assertIn(f'nullius-fish-disposal: expected {BIOCHEMISTRY_6}, found {sorted([BIOCHEMISTRY_6, ZOOLOGY_2])}',
                      violations(technologies))

    def test_arthropod_disposal_at_zoology_3_is_rejected(self):
        technologies = tree()
        technologies[ZOOLOGY_3]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-arthropod-disposal'})
        self.assertIn(f'nullius-arthropod-disposal: expected {BIOCHEMISTRY_8}, '
                      f'found {sorted([BIOCHEMISTRY_8, ZOOLOGY_3])}', violations(technologies))

    def test_seed_harvest_at_botany_1_is_rejected(self):
        technologies = tree()
        technologies[BOTANY_1]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-grass-seed'})
        self.assertIn(f'nullius-grass-seed: expected {BIOCHEMISTRY_3}, found {sorted([BIOCHEMISTRY_3, BOTANY_1])}',
                      violations(technologies))

    def test_spore_harvest_at_biology_2_is_rejected(self):
        technologies = tree()
        technologies[BIOLOGY_2]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-algae-spore'})
        self.assertIn(f'nullius-algae-spore: expected {BIOCHEMISTRY_2}, found {sorted([BIOCHEMISTRY_2, BIOLOGY_2])}',
                      violations(technologies))


    def test_biochemistry_8_losing_archive_1_former_prerequisite_is_rejected(self):
        technologies = tree()
        technologies[BIOCHEMISTRY_8]['prerequisites'] = [ZOOLOGY_3, ARCHIVE_1, CYBERNETICS]
        lost = f"{BIOCHEMISTRY_8} closure: lost {[BIOCHEMISTRY_7]}, gained "
        self.assertTrue(any(found.startswith(lost) for found in violations(technologies)))

    def test_archive_genome_at_former_research_is_rejected(self):
        technologies = tree()
        technologies[ARCHIVE_1]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-worm-genome-2'})
        self.assertIn(f'nullius-worm-genome-2: expected {ARCHIVE_2}, found {sorted([ARCHIVE_1, ARCHIVE_2])}',
                      violations(technologies))

    def test_ecology_1_at_former_prerequisites_is_rejected(self):
        technologies = tree()
        technologies[ECOLOGY[0]]['prerequisites'] = [ZOOLOGY_1, BOTANY_1]
        self.assertIn(f"{ECOLOGY[0]} prerequisites: expected {sorted([BIOLOGY_2, 'nullius-orbital-construction'])}, "
                      f"found {sorted([BOTANY_1, ZOOLOGY_1])}", violations(technologies))

    def test_ecology_1_botany_pack_is_rejected(self):
        technologies = tree()
        technologies[ECOLOGY[0]]['unit']['ingredients'].append(['nullius-botany-pack', 1])
        self.assertIn(f"{ECOLOGY[0]} packs: expected {sorted(['nullius-biochemistry-pack', 'nullius-microbiology-pack'])}, "
                      f"found {sorted(['nullius-biochemistry-pack', 'nullius-botany-pack', 'nullius-microbiology-pack'])}",
                      violations(technologies))

    def test_drone_at_another_deployment_is_rejected(self):
        technologies = tree()
        technologies[ECOLOGY[0]]['effects'].append({'type': 'unlock-recipe', 'recipe': 'nullius-horticulture-drone'})
        self.assertIn(f'nullius-horticulture-drone: expected {ECOLOGY[1]}, found {sorted([ECOLOGY[0], ECOLOGY[1]])}',
                      violations(technologies))

    def test_evolved_grade_at_another_evolution_is_rejected(self):
        technologies = tree()
        technologies['nullius-evolution-2']['effects'].append(
            {'type': 'unlock-recipe', 'recipe': 'nullius-evolved-worm-propagation'})
        self.assertIn("nullius-evolved-worm-propagation: expected nullius-evolution-4, "
                      "found ['nullius-evolution-2', 'nullius-evolution-4']", violations(technologies))

    def test_solar_power_4_keeping_its_evolution_edge_is_rejected(self):
        technologies = tree()
        technologies['nullius-solar-power-4']['prerequisites'].append('nullius-evolution-6')
        self.assertTrue(any(found.startswith('nullius-solar-power-4 prerequisites:')
                            for found in violations(technologies)))

    def test_rocket_science_3_keeping_wildlife_management_2_is_rejected(self):
        technologies = tree()
        technologies['nullius-rocket-science-3']['prerequisites'].append('nullius-wildlife-management-2')
        self.assertTrue(any(found.startswith('nullius-rocket-science-3 prerequisites:')
                            for found in violations(technologies)))

    def test_contract_closes_crafted_and_selected_target_recipes(self):
        with tempfile.TemporaryDirectory() as directory:
            closing, open_ended = Path(directory) / 'closing.args', Path(directory) / 'open.args'
            closing.write_text('\n'.join(['--technology', BIOCHEMISTRY_5, '--require-no-additional-technologies',
                                           '--craft', 'nullius-latex', '--recipe', 'nullius-wood=nullius-wood',
                                           '--recipe', 'nullius-sugar=nullius-culture-sugar', 'nullius-wood']) + '\n')
            open_ended.write_text('\n'.join(['--technology', BIOCHEMISTRY_6, '--craft', 'nullius-biodiesel']) + '\n')
            self.assertEqual(contract_coverage([closing, open_ended]),
                             {BIOCHEMISTRY_5: {'nullius-latex', 'nullius-wood'}})

    def test_unlock_without_closing_contract_is_rejected(self):
        technologies = {name: {'effects': []} for name in BRANCH}
        technologies[BIOCHEMISTRY_5]['effects'] = [{'type': 'unlock-recipe', 'recipe': recipe}
                                                   for recipe in ('nullius-latex', 'nullius-wood-pulping')]
        self.assertEqual(coverage_violations(technologies, {BIOCHEMISTRY_5: {'nullius-latex'}}),
                         [f'{BIOCHEMISTRY_5} unlocks nullius-wood-pulping without a closing release contract'])

if __name__ == '__main__':
    unittest.main()
