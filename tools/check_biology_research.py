#!/usr/bin/env python3
"""Check the move of Nauvis biology research onto Gleba lines.

Each moved technology has its prerequisites, unlocks and biology pack bill from
the Gleba design. Every other technology keeps the prerequisite closure it had
before the move.
"""
import argparse
import shutil
from pathlib import Path
import analyze_factorio_prereqs as prereqs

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
                 ARCHIVE_2: [ARCHIVE_1, 'nullius-evolution-2']}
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
                        ARCHIVE_2: ['nullius-evolution-2', 'nullius-optimization-6']}
PACKS = {**{name: [BIOCHEMISTRY_PACK, MICROBIOLOGY_PACK] for name in (BIOLOGY_1, BIOLOGY_2, BOTANY_1, ZOOLOGY_1)},
         BOTANY_2: [MICROBIOLOGY_PACK, BOTANY_PACK], ZOOLOGY_2: [MICROBIOLOGY_PACK, NEMATOLOGY_PACK],
         ZOOLOGY_3: [BOTANY_PACK, 'nullius-dendrology-pack', NEMATOLOGY_PACK, 'nullius-ichthyology-pack']}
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
}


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
                                                      gained=gained)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-raw', type=Path)
    args = parser.parse_args()
    dump_args = prereqs.parse_arguments([])
    dump_args.data_raw = args.data_raw
    data, temporary = prereqs.dump_resolved_data(dump_args)
    try:
        errors = violations(data['technology'])
        if errors:
            raise prereqs.TestFailure('\n'.join(errors))
    finally:
        if temporary:
            shutil.rmtree(temporary)


if __name__ == '__main__':
    main()
