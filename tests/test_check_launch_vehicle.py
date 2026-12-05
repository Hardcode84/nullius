#!/usr/bin/env python3
"""Unit tests for the launch vehicle research and cost checks."""

from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

from check_launch_vehicle import (CO2_PROPELLANT, TITANIUM_STRUCTURES, fuel_cost_violations,
                                  research_violations, split_raw)


def launch_tree():
    prerequisites = {
        "nullius-rocket-science-2": [],
        "nullius-probe-vulcanus": [],
        "nullius-pneumatic-technology": ["nullius-probe-vulcanus"],
        "nullius-volcanic-titanium-metallurgy": ["nullius-pneumatic-technology"],
        TITANIUM_STRUCTURES: ["nullius-rocket-science-2", "nullius-volcanic-titanium-metallurgy"],
        CO2_PROPELLANT: ["nullius-pneumatic-technology"],
    }
    return {name: {"name": name, "prerequisites": list(parents), "effects": []}
            for name, parents in prerequisites.items()}


class VulcanusResearchTest(unittest.TestCase):
    def test_tree_passes(self):
        self.assertEqual(research_violations(launch_tree()), [])

    def test_research_without_the_vulcanus_probe_is_rejected(self):
        technologies = launch_tree()
        technologies["nullius-pneumatic-technology"]["prerequisites"] = []
        self.assertEqual(research_violations(technologies), [
            f"{TITANIUM_STRUCTURES} does not require the Vulcanus probe",
            f"{CO2_PROPELLANT} does not require the Vulcanus probe"])


class FuelCostTest(unittest.TestCase):
    def test_off_planet_penalty_keeps_solid_and_fluid_classes_separate(self):
        def cost(ore, gas):
            return {"ore": ore, "gas": gas, "raw_inputs": {"nullius-bauxite": ore}}
        routes = {"default": cost(10, 100), "rp1": cost(5, 10), "co2": cost(20, 11)}
        self.assertEqual(fuel_cost_violations({"nauvis": routes}), [])
        routes["co2"]["gas"] = 10
        self.assertEqual(fuel_cost_violations({"nauvis": routes}),
                         ["nauvis CO2 gas cost must exceed RP-1"])
        routes["co2"]["raw_inputs"]["nullius-bauxite"] = 19
        self.assertIn("nauvis CO2 fuel requires less than twice the default bauxite",
                      fuel_cost_violations({"nauvis": routes}))

    def test_fulgora_compares_supplied_minerals(self):
        def cost(bauxite):
            return {"ore": bauxite, "gas": 100, "mineral_inputs": {"nullius-crushed-bauxite": bauxite}}
        routes = {"default": cost(10), "rp1": cost(5), "co2": cost(19)}
        self.assertEqual(fuel_cost_violations({"fulgora": routes}),
                         ["fulgora CO2 fuel requires less than twice the default bauxite",
                          "fulgora CO2 gas cost must exceed RP-1"])


class SplitRawTest(unittest.TestCase):
    def test_imports_are_not_local_input(self):
        split = split_raw({"iron-ore": 10, "nullius-volcanic-gas": 100, "nullius-rutile": 4},
                          {"iron-ore", "nullius-volcanic-gas"}, {"nullius-volcanic-gas": {}})
        self.assertEqual(split, {"ore": 10.0, "gas": 100.0, "imports": {"nullius-rutile": 4}})


if __name__ == "__main__":
    unittest.main()
