#!/usr/bin/env python3
"""Unit tests for the fission and antimatter research checks."""

from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

from check_nuclear_research import ANTIMATTER, ASTRONOMY, FISSION_BRANCH, research_violations

SEAWATER, FLUORINE, URANIUM, ENRICHMENT, FISSION = FISSION_BRANCH
PROBE = "nullius-rocket-science-3"
RECIPES = {"nullius-probe": {"ingredients": [{"type": "item", "name": "nullius-antimatter", "amount": 25}]}}


def tree():
    prerequisites = {ASTRONOMY: [], "nullius-biochemistry-4": [], "nullius-electrolysis-4": [],
                     SEAWATER: ["nullius-biochemistry-4"], FLUORINE: ["nullius-electrolysis-4"],
                     URANIUM: [SEAWATER, FLUORINE], ENRICHMENT: [URANIUM], FISSION: [ENRICHMENT],
                     ANTIMATTER: [], PROBE: [ANTIMATTER]}
    unlocks = {PROBE: ["nullius-probe"]}
    return {name: {"name": name, "prerequisites": list(parents),
                   "effects": [{"type": "unlock-recipe", "recipe": recipe} for recipe in unlocks.get(name, [])]}
            for name, parents in prerequisites.items()}


class NuclearResearchTest(unittest.TestCase):
    def test_tree_passes(self):
        self.assertEqual(research_violations(tree(), RECIPES), [])

    def test_uranium_through_astronomy_is_rejected(self):
        technologies = tree()
        technologies[SEAWATER]["prerequisites"].append(ASTRONOMY)
        self.assertEqual(research_violations(technologies, RECIPES),
                         [f"{name} requires {ASTRONOMY}" for name in (SEAWATER, URANIUM, ENRICHMENT, FISSION)])

    def test_antimatter_consumer_without_containment_is_rejected(self):
        technologies = tree()
        technologies["nullius-shielding"] = {"name": "nullius-shielding", "prerequisites": [],
                                             "effects": [{"type": "unlock-recipe", "recipe": "nullius-shield"}]}
        recipes = {**RECIPES, "nullius-shield": {"ingredients": [
            {"type": "item", "name": "nullius-antimatter-trap", "amount": 1}]}}
        self.assertEqual(research_violations(technologies, recipes),
                         [f"nullius-shielding unlocks nullius-shield without {ANTIMATTER}"])


if __name__ == "__main__":
    unittest.main()
