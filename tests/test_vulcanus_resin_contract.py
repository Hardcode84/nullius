#!/usr/bin/env python3
"""Nauvis makes BPA and epoxy; Vulcanus makes only its own resin and cannot route plastic through BPA."""

from pathlib import Path
import shutil
import subprocess
import sys
import unittest

REPOSITORY = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY / "tools"))

import analyze_factorio_prereqs as prereqs

ANALYZER = REPOSITORY / "tools" / "analyze_factorio_prereqs.py"
PHYSICS_CONTRACT = REPOSITORY / "tests" / "progression" / "vulcanus-physics-production.args"
NAUVIS_ONLY_RECIPES = ("nullius-bpa", "nullius-pressure-bpa", "nullius-boxed-bpa", "nullius-boxed-pressure-bpa",
                       "nullius-epoxy", "nullius-boxed-epoxy")
VULCANUS_ONLY_RECIPES = ("nullius-high-temperature-resin",)


class VulcanusResinContractTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data, cls.run_directory = prereqs.dump_resolved_data(prereqs.parse_arguments([]))

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.run_directory)

    def planet(self, name):
        return prereqs.resolve_surface(self.data, self.data["planet"][name].get("surface_properties") or {})

    def test_each_resin_route_runs_only_on_its_planet(self):
        nauvis, vulcanus = self.planet("nauvis"), self.planet("nullius-vulcanus")
        for name, home, away in [*((name, nauvis, vulcanus) for name in NAUVIS_ONLY_RECIPES),
                                 *((name, vulcanus, nauvis) for name in VULCANUS_ONLY_RECIPES)]:
            with self.subTest(recipe=name):
                recipe = self.data["recipe"][name]
                self.assertTrue(prereqs.allowed_on_surface(recipe, home))
                self.assertFalse(prereqs.allowed_on_surface(recipe, away))

    def test_pc_abs_cannot_synthesize_local_bpa(self):
        completed = subprocess.run(
            [sys.executable, str(ANALYZER), f"@{PHYSICS_CONTRACT}", "--data-raw",
             str(self.run_directory / "script-output" / "data-raw-dump.json"),
             "--recipe", "nullius-plastic=nullius-plastic-pc-abs", "--json"],
            cwd=REPOSITORY, text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=300, check=False)
        self.assertNotEqual(completed.returncode, 0)
        self.assertIn("selected recipe nullius-plastic-pc-abs is not available", completed.stderr)


if __name__ == "__main__":
    unittest.main()
