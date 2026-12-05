#!/usr/bin/env python3
"""Check the move of Nauvis biology research onto Gleba lines.

Each moved technology has its prerequisites, unlocks and biology pack bill from
the Gleba design. Every other technology keeps the prerequisite closure it had
before the move. A release contract closes every recipe that the moved research,
the research owning a moved recipe, and Biochemistry 1-9 unlock.
"""
import argparse
import json
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs

CONTRACTS = Path(__file__).resolve().parents[1] / 'tests/progression'

BIOCHEMISTRY_1 = 'nullius-biochemistry-1'
BIOLOGY_1 = 'nullius-biology-1'
BIOLOGY_2 = 'nullius-biology-2'
NANOTECHNOLOGY_1 = 'nullius-nanotechnology-1'
STRAIN_ISOLATION = 'nullius-strain-isolation'
STRAIN_SELECTION = 'nullius-strain-selection'
BIOCHEMISTRY_2 = 'nullius-biochemistry-2'
BIOCHEMISTRY_3 = 'nullius-biochemistry-3'
BOTANY_1 = 'nullius-botany-1'
BIOCHEMISTRY_4 = 'nullius-biochemistry-4'
ZOOLOGY_1 = 'nullius-zoology-1'
BOTANY_2 = 'nullius-botany-2'
BIOCHEMISTRY_5 = 'nullius-biochemistry-5'
BOTANY_PACK = 'nullius-botany-pack'
ZOOLOGY_2 = 'nullius-zoology-2'
BIOCHEMISTRY_6 = 'nullius-biochemistry-6'
NEMATOLOGY_PACK = 'nullius-nematology-pack'
ZOOLOGY_3 = 'nullius-zoology-3'
BIOCHEMISTRY_8 = 'nullius-biochemistry-8'
ARCHIVE_1 = 'nullius-genetic-archive-1'
ARCHIVE_2 = 'nullius-genetic-archive-2'
BIOCHEMISTRY_PACK = 'nullius-biochemistry-pack'
MICROBIOLOGY_PACK = 'nullius-microbiology-pack'
ECOLOGY = [f'nullius-ecology-{tier}' for tier in range(1, 7)]
# The checkpoint each Nauvis deployment advances, and the oxygen checkpoints that gate
# Ecology 3, 5 and 6.
ALGAE_CHECKPOINT, WORM_CHECKPOINT, FISH_CHECKPOINT = (
    'nullius-checkpoint-algae', 'nullius-checkpoint-worm', 'nullius-checkpoint-fish')
OXYGEN_CHECKPOINTS = ['nullius-checkpoint-oxygen-partial', 'nullius-checkpoint-oxygen-partial-2',
                      'nullius-checkpoint-oxygen-partial-3']
NITROGEN_CHEMISTRY_3, EXPLORATION_3 = 'nullius-nitrogen-chemistry-3', 'nullius-exploration-3'
EVOLUTION = [f'nullius-evolution-{tier}' for tier in range(1, 8)]
SOLAR_POWER_4, CYBERNETICS_7 = 'nullius-solar-power-4', 'nullius-cybernetics-7'
BATTERY_STORAGE_5, ROCKET_SCIENCE_3 = 'nullius-battery-storage-5', 'nullius-rocket-science-3'
AI_2, LOCOMOTION_6 = 'nullius-artificial-intelligence-2', 'nullius-locomotion-6'
WILDLIFE_2, ANTIMATTER = 'nullius-wildlife-management-2', 'nullius-checkpoint-antimatter'
# Evolution 2-7 give these lines an evolved grade, with its harvest.
EVOLVED_LINES = {EVOLUTION[1]: ('algae', 'oil-harvest'), EVOLUTION[2]: ('grass', 'cellulose-harvest'),
                 EVOLUTION[3]: ('worm', 'amino-harvest'), EVOLUTION[4]: ('fish', 'oil-harvest'),
                 EVOLUTION[5]: ('tree', 'wood-harvest'), EVOLUTION[6]: ('arthropod', 'amino-harvest')}
# Energy Storage 4 keeps Biology 2's former industrial closure in Biochemistry 2, which adds
# the third crusher that bio-harvesting needs.
PREREQUISITES = {BIOLOGY_1: [BIOCHEMISTRY_1, NANOTECHNOLOGY_1],
                 BIOLOGY_2: [BIOLOGY_1, STRAIN_ISOLATION, STRAIN_SELECTION],
                 BIOCHEMISTRY_2: [BIOLOGY_2, 'nullius-energy-storage-4', 'nullius-mineral-processing-3'],
                 BOTANY_1: [BIOLOGY_2],
                 ZOOLOGY_1: [BIOLOGY_2],
                 BOTANY_2: [BOTANY_1, 'nullius-physics'],
                 ZOOLOGY_2: [ZOOLOGY_1, 'nullius-physics'],
                 ZOOLOGY_3: [BOTANY_2, ZOOLOGY_2],
                 ARCHIVE_1: ['nullius-gleba-radio-astronomy', ZOOLOGY_3],
                 ARCHIVE_2: [ARCHIVE_1, 'nullius-evolution-2'],
                 # Each deployment follows its contained organism and the preceding Nauvis
                 # deployment, plus the industry of its drone: fertilizer, scout drone 2 and
                 # construction bot 3.
                 ECOLOGY[0]: [BIOLOGY_2, 'nullius-orbital-construction'],
                 ALGAE_CHECKPOINT: [ECOLOGY[0]],
                 ECOLOGY[1]: [BOTANY_1, ALGAE_CHECKPOINT, NITROGEN_CHEMISTRY_3],
                 OXYGEN_CHECKPOINTS[0]: [ECOLOGY[1]],
                 ECOLOGY[2]: [ZOOLOGY_1, OXYGEN_CHECKPOINTS[0]],
                 WORM_CHECKPOINT: [ECOLOGY[2]],
                 ECOLOGY[3]: [BOTANY_2, WORM_CHECKPOINT, NITROGEN_CHEMISTRY_3, EXPLORATION_3],
                 OXYGEN_CHECKPOINTS[1]: [ECOLOGY[3]],
                 ECOLOGY[4]: [ZOOLOGY_2, OXYGEN_CHECKPOINTS[1], EXPLORATION_3],
                 FISH_CHECKPOINT: [ECOLOGY[4]],
                 OXYGEN_CHECKPOINTS[2]: [ECOLOGY[4]],
                 ECOLOGY[5]: [ZOOLOGY_3, OXYGEN_CHECKPOINTS[2], FISH_CHECKPOINT, EXPLORATION_3,
                              'nullius-construction-robot-3'],
                 'nullius-checkpoint-arthropod': [ECOLOGY[5]],
                 'nullius-checkpoint-oxygen': [ECOLOGY[5]],
                 EVOLUTION[0]: [ARCHIVE_1, ECOLOGY[2]],
                 # The design drops the Evolution edges from the main tree; each research keeps
                 # every industrial prerequisite it had.
                 SOLAR_POWER_4: ['nullius-battery-storage-5', 'nullius-miniaturization-3'],
                 CYBERNETICS_7: [SOLAR_POWER_4, 'nullius-broadcasting-5'],
                 # Battery 3 and the probe consume antimatter, which Wildlife Management 2 reached
                 # through the antimatter checkpoint.
                 BATTERY_STORAGE_5: ['nullius-air-separation-5', ANTIMATTER, 'nullius-checkpoint-solar-panel'],
                 ROCKET_SCIENCE_3: [ANTIMATTER, 'nullius-checkpoint-android-2'],
                 # Cybernetics 6 makes the Android 2 chassis and legs, Parallel Computing 4 its
                 # coprocessor; Locomotion 6 keeps its series.
                 AI_2: ['nullius-cybernetics-6', 'nullius-parallel-computing-4'],
                 LOCOMOTION_6: ['nullius-locomotion-5', 'nullius-checkpoint-android-2']}
# Single-layer Materials supplied the physics packs of the former bacteria genome; Barreling 4
# and Filtration 2 the Nauvis industry of the former algae line.
FORMER_PREREQUISITES = {BIOLOGY_1: [BIOCHEMISTRY_1, 'nullius-single-layer-materials'],
                        BIOLOGY_2: [BIOLOGY_1, 'nullius-filtration-2', 'nullius-barreling-4'],
                        BOTANY_1: ['nullius-nitrogen-chemistry-3', 'nullius-mining-productivity-17'],
                        ZOOLOGY_1: [BOTANY_1, 'nullius-volcanism-2', 'nullius-nitrogen-chemistry-3',
                                    'nullius-mining-productivity-17'],
                        BOTANY_2: [ZOOLOGY_1, 'nullius-solar-thermal-power-3', BOTANY_1, 'nullius-nitrogen-chemistry-3',
                                   'nullius-mining-productivity-17'],
                        ZOOLOGY_2: ['nullius-sensors-4', BIOCHEMISTRY_4],
                        ZOOLOGY_3: ['nullius-genetic-archive-1', 'nullius-checkpoint-cybernetics'],
                        ARCHIVE_1: ['nullius-astronomy', 'nullius-biochemistry-7'],
                        ARCHIVE_2: ['nullius-evolution-2', 'nullius-optimization-6'],
                        ECOLOGY[0]: [ZOOLOGY_1, 'nullius-robot-cargo-2', BOTANY_1, 'nullius-experimental-chemistry-2',
                                     NITROGEN_CHEMISTRY_3, 'nullius-mining-productivity-17', 'nullius-volcanism-2'],
                        ALGAE_CHECKPOINT: [ECOLOGY[0], BOTANY_2, 'nullius-solar-thermal-power-3'],
                        ECOLOGY[1]: ['nullius-woodworking', ALGAE_CHECKPOINT, 'nullius-mining-productivity-19'],
                        OXYGEN_CHECKPOINTS[0]: [ECOLOGY[1], 'nullius-checkpoint-wood'],
                        ECOLOGY[2]: ['nullius-biochemistry-7', OXYGEN_CHECKPOINTS[0]],
                        WORM_CHECKPOINT: [ZOOLOGY_3, 'nullius-evolution-1', 'nullius-reconnaissance-3',
                                          'nullius-checkpoint-cybernetics'],
                        ECOLOGY[3]: ['nullius-evolution-2', 'nullius-solar-power-3', WORM_CHECKPOINT],
                        OXYGEN_CHECKPOINTS[1]: [ECOLOGY[3], 'nullius-wildlife-management-1'],
                        ECOLOGY[4]: [OXYGEN_CHECKPOINTS[1]],
                        FISH_CHECKPOINT: [ECOLOGY[4]],
                        OXYGEN_CHECKPOINTS[2]: [ECOLOGY[4], 'nullius-evolution-3'],
                        ECOLOGY[5]: ['nullius-cybernetics-6', 'nullius-evolution-4', OXYGEN_CHECKPOINTS[2]],
                        'nullius-checkpoint-arthropod': [ECOLOGY[5]],
                        'nullius-checkpoint-oxygen': [ECOLOGY[5]],
                        EVOLUTION[0]: [ARCHIVE_1, ECOLOGY[2]],
                        SOLAR_POWER_4: ['nullius-battery-storage-5', 'nullius-miniaturization-3', EVOLUTION[5]],
                        CYBERNETICS_7: [SOLAR_POWER_4, 'nullius-broadcasting-5', EVOLUTION[6]],
                        BATTERY_STORAGE_5: ['nullius-air-separation-5', WILDLIFE_2, 'nullius-checkpoint-solar-panel'],
                        ROCKET_SCIENCE_3: [WILDLIFE_2, 'nullius-checkpoint-android-2'],
                        AI_2: ['nullius-locomotion-5'],
                        LOCOMOTION_6: ['nullius-checkpoint-android-2']}
# Main-tree research whose biology edges the design drops.
RELEASING = (SOLAR_POWER_4, CYBERNETICS_7, BATTERY_STORAGE_5, ROCKET_SCIENCE_3, AI_2)
PACKS = {**{name: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK] for name in (BIOLOGY_1, BIOLOGY_2, BOTANY_1, ZOOLOGY_1)},
         BOTANY_2: [MICROBIOLOGY_PACK, BOTANY_PACK], ZOOLOGY_2: [MICROBIOLOGY_PACK, NEMATOLOGY_PACK],
         ZOOLOGY_3: [BOTANY_PACK, 'nullius-dendrology-pack', NEMATOLOGY_PACK, 'nullius-ichthyology-pack'],
         # Each deployment costs the packs of the lines its research closes.
         ECOLOGY[0]: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK],
         ECOLOGY[1]: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK, BOTANY_PACK],
         ECOLOGY[2]: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK, BOTANY_PACK, NEMATOLOGY_PACK]}
LINES = {'cyanobacteria': BIOLOGY_2, 'protist': BIOLOGY_2, 'algae': BIOLOGY_2, 'grass': BOTANY_1, 'worm': ZOOLOGY_1,
         'tree': BOTANY_2, 'fish': ZOOLOGY_2, 'arthropod': ZOOLOGY_3}
LINE_ROLES = ['{}-breeding', '{}-propagation', '{}-screening', 'selected-{}-propagation', '{}-founding']
# Cellulose needs solvent from Organic Chemistry 4 and bio-harvesting the third crusher; neither
# is in the Gleba closure of Biology 2, so both open with Biochemistry 2.
RECIPE_UNLOCKS = {
    'nullius-protocell': BIOLOGY_1,
    'nullius-bacteria-genome': BIOLOGY_1,
    'nullius-bacteria': BIOLOGY_1,
    **{'nullius-' + role.format(line): technology for line, technology in LINES.items() for role in LINE_ROLES},
    **{'nullius-' + name: BIOLOGY_2 for name in [
        'cyanobacteria-genome', 'cyanobacteria-progenitor', 'protist-genome', 'protist-progenitor',
        'algae-genome', 'algae-progenitor', 'selected-algae-breeding', 'algae-dormancy', 'algae-germination',
        'algae-oil-harvest', 'selected-algae-oil-harvest', 'cyanobacteria-cultivation', 'protist-cultivation',
        'algae', 'algae-2']},
    **{'nullius-' + name: BIOCHEMISTRY_2 for name in [
        'bacteria-2', 'cellulose', 'box-cellulose', 'unbox-cellulose', 'composting-cellulose',
        'boxed-composting-cellulose', 'algae-spore', 'algae-spore-disposal']},
    **{'nullius-' + name: BOTANY_1 for name in [
        'grass-genome', 'grass-progenitor', 'grass', 'grass-dormancy', 'grass-germination', 'grass-cellulose-harvest',
        'selected-grass-cellulose-harvest', 'botany-pack']},
    # Seed harvesting runs in the third crusher, and seeded grass takes fertilizer.
    **{'nullius-' + name: BIOCHEMISTRY_3 for name in [
        'grass-2', 'grass-seed', 'boxed-grass-seed', 'box-grass-seed', 'unbox-grass-seed']},
    **{'nullius-' + name: ZOOLOGY_1 for name in [
        'worm-genome', 'worm-progenitor', 'worm', 'worm-egg-laying', 'worm-hatching', 'worm-amino-harvest',
        'selected-worm-amino-harvest', 'nematology-pack']},
    # Disposal runs in the third crusher, and seeded worms graze grass.
    **{'nullius-' + name: BIOCHEMISTRY_4 for name in ['worm-2', 'worm-disposal', 'worm-egg-disposal']},
    **{'nullius-' + name: BOTANY_2 for name in [
        'tree-genome', 'tree-progenitor', 'tree', 'tree-dormancy', 'tree-germination', 'tree-wood-harvest',
        'selected-tree-wood-harvest', 'dendrology-pack', 'wood-chip-burning', 'box-wood', 'unbox-wood',
        'box-wood-chip', 'unbox-wood-chip', 'boxed-wood-chip-burning']},
    # Wood milling and seed harvesting run in the third crusher; composting, seeded trees and trees on
    # worked soil take worms.
    **{'nullius-' + name: BIOCHEMISTRY_5 for name in [
        'tree-2', 'wood', 'wood-chip', 'tree-seed-harvest', 'boxed-wood', 'boxed-wood-chipping', 'composting-wood',
        'boxed-composting-wood', 'worked-soil-tree-propagation']},
    **{'nullius-' + name: ZOOLOGY_2 for name in [
        'fish-genome', 'fish-progenitor', 'fish', 'fish-2', 'fish-spawning', 'fish-hatching', 'fish-oil-harvest',
        'selected-fish-oil-harvest', 'ichthyology-pack']},
    # Fish and egg disposal run in the third crusher.
    **{'nullius-' + name: BIOCHEMISTRY_6 for name in ['fish-disposal', 'fish-egg-disposal']},
    **{'nullius-' + name: ZOOLOGY_3 for name in [
        'arthropod-genome', 'arthropod-progenitor', 'arthropod', 'arthropod-2', 'arthropod-egg-laying',
        'arthropod-hatching', 'arthropod-amino-harvest', 'selected-arthropod-amino-harvest', 'zoology-pack']},
    # Arthropod and egg disposal run in the third crusher.
    **{'nullius-' + name: BIOCHEMISTRY_8 for name in [
        'arthropod-disposal', 'boxed-arthropod-disposal', 'arthropod-egg-disposal']},
    # The archive spends astronomy packs for more genomes per sequence.
    **{f'nullius-{name}-genome-2': ARCHIVE_1 for name in ['bacteria', 'cyanobacteria', 'protist', 'algae', 'grass']},
    **{f'nullius-{name}-genome-2': ARCHIVE_2 for name in ['worm', 'tree', 'fish', 'arthropod']},
    **{f'nullius-{name}-drone': ECOLOGY[tier] for tier, name in enumerate(
        ['algaculture', 'horticulture', 'entomology', 'arboriculture', 'aquaculture', 'husbandry'])},
    **{f'nullius-{role.format(line, harvest)}': technology for technology, (line, harvest) in EVOLVED_LINES.items()
       for role in ['selected-{}-screening', 'evolved-{}-propagation', 'evolved-{}-{}']},
}


# Research whose every unlock a release contract must close: the moved research, the
# research that owns a moved recipe, and the process research.
BRANCH = frozenset({*PREREQUISITES, *RECIPE_UNLOCKS.values(), *(f'nullius-biochemistry-{tier}' for tier in range(1, 10))})


def contract_coverage(contracts):
    """Return the recipes each technology's release contracts close without further research.

    A contract closes a recipe it crafts, or one it selects for a product it targets.
    """
    covered = {}
    for path in contracts:
        args = prereqs.parse_arguments([f'@{path}'])
        if not args.require_no_additional_technologies:
            continue
        targets = {name for name, _ in args.targets}
        recipes = set(args.craft) | {recipe for product, recipe in args.recipe if product in targets}
        for technology in args.technology:
            covered.setdefault(technology, set()).update(recipes)
    return covered


def coverage_violations(technologies, covered):
    """Return branch unlocks that no release contract closes at their research."""
    return [f'{name} unlocks {effect["recipe"]} without a closing release contract'
            for name in sorted(BRANCH) for effect in technologies[name].get('effects') or []
            if effect['type'] == 'unlock-recipe' and effect['recipe'] not in covered.get(name, set())]


def violations(technologies):
    """Return moved research placement, unlock, pack and dependent closure violations."""
    errors = [f'{name} prerequisites: expected {sorted(expected)}, found {sorted(technologies[name]["prerequisites"])}'
              for name, expected in PREREQUISITES.items()
              if sorted(technologies[name].get('prerequisites') or []) != sorted(expected)]
    for name, expected in PACKS.items():
        found = sorted(pack for pack, _ in technologies[name]['unit']['ingredients'])
        if found != sorted(expected):
            errors.append(f'{name} packs: expected {sorted(expected)}, found {found}')
    for recipe, expected in RECIPE_UNLOCKS.items():
        unlockers = prereqs.recipe_unlockers(technologies, recipe)
        if unlockers != [expected]:
            errors.append(f'{recipe}: expected {expected}, found {unlockers}')
    # Dependents may gain the moved research's new Gleba prerequisites, and must keep the rest.
    gained = frozenset(prereqs.technology_closure(technologies, {name for names in PREREQUISITES.values()
                                                                 for name in names}))
    return errors + prereqs.moved_research_violations(technologies, FORMER_PREREQUISITES, set(PREREQUISITES),
                                                      released=released(technologies), gained=gained)


def released(technologies):
    """Return what research after the main-tree moves may stop requiring: what only their
    dropped biology edges reached. Release contracts close each product of that research."""
    return frozenset().union(*(
        prereqs.technology_closure(technologies, set(FORMER_PREREQUISITES[name]) - set(PREREQUISITES[name]))
        - prereqs.technology_closure(technologies, set(PREREQUISITES[name]))
        for name in RELEASING))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        contracts = [CONTRACTS / name for name in json.loads((CONTRACTS / 'release.json').read_text())['contracts']]
        errors = violations(data['technology']) + coverage_violations(data['technology'], contract_coverage(contracts))
        if errors:
            raise prereqs.TestFailure('\n'.join(errors))
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
