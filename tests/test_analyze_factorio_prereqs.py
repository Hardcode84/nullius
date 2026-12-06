#!/usr/bin/env python3
"""Unit tests for the resolved-prototype prerequisite analyzer."""

from __future__ import annotations

from pathlib import Path
from contextlib import redirect_stdout
from io import StringIO
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

from analyze_factorio_prereqs import (
    TestFailure,
    add_raw_bootstrap_for_execution,
    allowed_on_surface,
    analyze,
    build_production_manifest,
    energy_bound,
    fuel_bound,
    describe_consumers,
    describe_placeable_entities,
    describe_products,
    describe_recipes,
    describe_research_closures,
    describe_technologies,
    find_dependency_paths,
    find_electric_required_paths,
    main,
    merge_prototype_overlay,
    parse_arguments,
    parse_target,
    print_human,
    resolve_surface,
)


class AnalyzePrerequisitesTest(unittest.TestCase):
    def test_compact_report_preserves_failures_and_research_gates(self):
        report = {
            "targets": ["machine"], "forbidden_categories": ["air-filtration"],
            "selected_recipes": [{}], "crafting_categories": {"crafting": {}},
            "required_technologies": ["unlock-machine"],
            "raw_sources": {"ore": ["resource:ore"]},
            "unresolved": ["nitrogen"], "invalid_raw": ["imported-item"],
            "electric_required_paths": [{}],
            "cyclic_producers": {"nitrogen": [{"producer": "unbarrel", "input": "nitrogen-barrel"}]},
        }
        output = StringIO()
        with redirect_stdout(output):
            print_human(report, compact=True)
        for expected in ("unlock-machine", "nitrogen closes a loop: unbarrel needs nitrogen-barrel",
                         "imported-item",
                         "resource:ore", "Selected production steps: 1",
                         "Crafting categories: 1", "1 paths"):
            self.assertIn(expected, output.getvalue())

    def test_undeclared_surface_property_uses_prototype_default(self):
        data = {"surface-property": {"magnetic-field": {"default_value": 90},
                                     "pressure": {"default_value": 1000}}}
        magnetic = {"surface_conditions": [{"property": "magnetic-field", "min": 99}]}
        self.assertEqual(resolve_surface(data, {}), {"magnetic-field": 90, "pressure": 1000})
        self.assertFalse(allowed_on_surface(magnetic, resolve_surface(data, {})))
        self.assertTrue(allowed_on_surface(magnetic, resolve_surface(data, {"magnetic-field": 99})))
        with self.assertRaisesRegex(TestFailure, "unknown surface properties: gravity"):
            resolve_surface(data, {"gravity": 10})

    def test_machine_surface_conditions_limit_executors(self):
        data = {
            "surface-property": {"pressure": {"default_value": 1000}},
            "item": {"collector": {"name": "collector", "place_result": "collector"}},
            "recipe": {"collect": {"name": "collect", "enabled": True, "categories": ["capture"],
                                   "ingredients": [], "results": [{"type": "item", "name": "trap", "amount": 1}]}},
            "assembling-machine": {"collector": {
                "name": "collector", "crafting_categories": ["capture"], "minable": {"result": "collector"},
                "surface_conditions": [{"property": "pressure", "min": 0, "max": 0}]}},
        }
        args = SimpleNamespace(targets=["trap"], technology=[], surface_property=[], available=[],
                               available_machine=["collector"], raw=[])
        self.assertEqual(analyze(data, args)["unresolved"], ["trap"])
        args.surface_property = [("pressure", 0)]
        self.assertEqual(analyze(data, args)["unresolved"], [])

    def test_executor_override_selects_the_item_that_places_it(self):
        def machine(name, item):
            return {"name": name, "crafting_categories": ["culture"], "crafting_speed": 1,
                    "minable": {"result": item}}
        data = {
            "item": {"a-plant": {"name": "a-plant", "place_result": "a-plant"},
                     "z-cell": {"name": "z-cell", "place_result": "z-cell"}},
            "character": {"character": {"crafting_categories": ["culture"]}},
            "recipe": {"grow": {"name": "grow", "enabled": True, "categories": ["culture"],
                                "ingredients": [], "results": [{"type": "item", "name": "pack", "amount": 1}]}},
            "assembling-machine": {"a-plant": {"name": "a-plant", "crafting_categories": []},
                                   "z-cell": {"name": "z-cell", "crafting_categories": []},
                                   "a-plant-mode": machine("a-plant-mode", "a-plant"),
                                   "z-cell-mode": machine("z-cell-mode", "z-cell")},
        }
        args = SimpleNamespace(targets=["pack"], technology=[], surface_property=[], available=[],
                               available_machine=["a-plant", "z-cell"], raw=[], executor=[("culture", "z-cell-mode")])
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        self.assertEqual([step["executor"]["name"] for step in report["selected_recipes"]], ["z-cell-mode"])
        args.executor = [("culture", "unknown")]
        with self.assertRaisesRegex(TestFailure, "executor unknown cannot run culture; candidates: a-plant-mode, z-cell-mode"):
            analyze(data, args)

    def test_spoil_path_keeps_power_dependency_and_respects_pinned_recipe(self):
        args = SimpleNamespace(targets=["waste"], technology=[], surface_property=[], available=[],
                               available_machine=["factory"], raw=[])
        data = {"item": {"factory": {"place_result": "factory"}, "fresh": {"spoil_result": "waste"}},
                "recipe": {"make": {"name": "make", "categories": ["machine-work"], "result": "fresh"},
                           "locked": {"name": "locked", "categories": ["machine-work"], "result": "waste",
                                      "enabled": False}},
                "assembling-machine": {"factory": {"crafting_categories": ["machine-work"],
                                                   "energy_source": {"type": "electric"}}}}
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        self.assertEqual([(row["target"], row["product"]) for row in report["electric_required_paths"]],
                         [("waste", "fresh")])
        args.recipe = [("waste", "locked")]
        self.assertEqual(analyze(data, args)["unresolved"], ["waste"])

    def test_burnt_result_needs_a_burner_with_a_burnt_slot(self):
        def data(burner_field, prototype_type, slots):
            burner = {"type": "burner", "fuel_categories": ["vehicle"], "burnt_inventory_size": slots}
            return {"character": {"character": {"crafting_categories": ["crafting"]}},
                    "item": {"cell": {"fuel_categories": ["vehicle"], "burnt_result": "spent"},
                             "spent": {},
                             "buggy": {"place_as_equipment_result" if prototype_type == "generator-equipment"
                                       else "place_result": "buggy"}},
                    "recipe": {"cell": {"result": "cell", "ingredients": []},
                               "buggy": {"result": "buggy", "ingredients": []}},
                    prototype_type: {"buggy": {burner_field: burner}}}
        args = SimpleNamespace(targets=["spent"], technology=[], surface_property=[], available=[],
                               available_machine=[], raw=[])
        for burner_field, prototype_type in (("energy_source", "car"), ("burner", "generator-equipment")):
            report = analyze(data(burner_field, prototype_type, 1), args)
            self.assertEqual(report["unresolved"], [])
            steps = {step["product"]: step for step in report["selected_recipes"]}
            self.assertEqual((steps["spent"]["producer"], steps["spent"]["burnt_in"]), ("<burn:cell>", "buggy"))
            self.assertEqual(sorted(steps), ["buggy", "cell", "spent"])
            manifest = build_production_manifest(data(burner_field, prototype_type, 1), report, {"spent": 3},
                                                 [], {}, False, False)
            burned = next(step for step in manifest["steps"] if step["product"] == "spent")
            self.assertEqual((burned["cycles"], burned["ingredients"], burned["burnt_in"]),
                             (3, [{"type": "item", "name": "cell", "amount": 3}], "buggy"))
            self.assertEqual(analyze(data(burner_field, prototype_type, 0), args)["unresolved"], ["spent"])

    def test_zero_chance_recipe_cannot_supply_target(self):
        args = SimpleNamespace(targets=["ore"], technology=[], surface_property=[], available=[],
                               available_machine=[], raw=[])
        data = {"character": {"character": {"crafting_categories": ["crafting"]}},
                "recipe": {"sift": {"results": [{"name": "ore", "amount": 1, "independent_probability": 0}]}}}
        self.assertEqual(analyze(data, args)["unresolved"], ["ore"])
        args.recipe = [("ore", "sift")]
        with self.assertRaisesRegex(TestFailure, "does not produce ore"):
            analyze(data, args)

    def test_omitted_enabled_uses_factorio_default(self):
        data = {"recipe": {"vent": {"ingredients": [], "results": []},
                           "locked": {"enabled": False, "ingredients": [], "results": []}},
                "technology": {}}
        rows = {row["name"]: row for row in describe_recipes(data, ["vent", "locked"])}
        self.assertTrue(rows["vent"]["enabled"])
        self.assertFalse(rows["locked"]["enabled"])

    def test_describes_resolved_placeable_entities(self) -> None:
        data = {
            "item": {
                "nullius-machine": {
                    "place_result": "nullius-machine",
                    "flags": ["hidden"],
                },
                "other-machine": {"place_result": "other-machine"},
            },
            "assembling-machine": {
                "nullius-machine": {
                    "collision_box": [[-1, -1], [1, 1]],
                    "crafting_categories": ["z", "a"],
                    "crafting_speed": 2,
                    "energy_usage": "390kW",
                    "energy_source": {"type": "fluid", "burns_fluid": True, "drain": "10kW"},
                },
                "other-machine": {
                    "collision_box": [[-1, -1], [1, 1]],
                },
            },
        }

        self.assertEqual(
            describe_placeable_entities(data, "nullius-"),
            [
                {
                    "name": "nullius-machine",
                    "prototype_type": "assembling-machine",
                    "place_items": ["nullius-machine"],
                    "energy_source_type": "fluid",
                    "energy_usage": "390kW",
                    "drain": "10kW",
                    "collision_box": [[-1, -1], [1, 1]],
                    "crafting_speed": 2,
                    "mining_speed": None,
                    "crafting_categories": ["a", "z"],
                    "resource_categories": [],
                    "fluid_capacity": None,
                    "radar_range": None,
                    "heat_buffer": {},
                    "consumption": None,
                    "hidden": True,
                }
            ],
        )

    def test_placeable_visibility_uses_native_hidden_fields(self) -> None:
        data = {"item": {"machine": {"place_result": "machine", "hidden": True}},
                "assembling-machine": {"machine": {"collision_box": [[-1, -1], [1, 1]]}}}
        self.assertTrue(describe_placeable_entities(data, "machine")[0]["hidden"])
        data["item"]["machine"]["hidden"] = False
        self.assertFalse(describe_placeable_entities(data, "machine")[0]["hidden"])
        data["assembling-machine"]["machine"]["hidden"] = True
        self.assertTrue(describe_placeable_entities(data, "machine")[0]["hidden"])

    def test_reports_paths_to_electric_executors(self) -> None:
        selected = [
            {
                "product": "pack",
                "producer": "make-pack",
                "ingredients": [{"name": "gas"}],
                "provider": "<available:assembler>",
                "executor": {
                    "name": "pneumatic-assembler",
                    "energy_source": {"type": "fluid", "burns_fluid": True},
                },
            },
            {
                "product": "gas",
                "producer": "compress-gas",
                "ingredients": [{"name": "air"}],
                "provider": "compressor",
                "executor": {
                    "name": "electric-compressor",
                    "energy_source": {"type": "electric"},
                },
            },
            {
                "product": "compressor",
                "producer": "make-compressor",
                "ingredients": [{"name": "plate"}],
                "provider": "<character:character>",
                "executor": {
                    "name": "character",
                    "energy_source": {},
                },
            },
        ]

        self.assertEqual(
            find_electric_required_paths(["pack"], selected),
            [
                {
                    "target": "pack",
                    "product": "gas",
                    "producer": "compress-gas",
                    "executor": "electric-compressor",
                    "path": [
                        {
                            "product": "pack",
                            "producer": "make-pack",
                            "dependency": "gas",
                        }
                    ],
                }
            ],
        )

    def test_describes_resolved_technology_contract(self) -> None:
        data = {
            "technology": {
                "dependent-tech": {
                    "prerequisites": ["target-tech"],
                },
                "target-tech": {
                    "prerequisites": ["z-tech", "a-tech"],
                    "unit": {"count": 20, "time": 5, "ingredients": []},
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "target-recipe"}
                    ],
                }
            }
        }

        descriptions = describe_technologies(data, ["target-tech"])

        self.assertEqual(descriptions[0]["prerequisites"], ["a-tech", "z-tech"])
        self.assertEqual(descriptions[0]["dependents"], ["dependent-tech"])
        self.assertEqual(descriptions[0]["unit"]["count"], 20)
        self.assertIsNone(descriptions[0]["research_trigger"])

    def test_research_closure_totals_shared_prerequisites_once(self) -> None:
        def technology(prerequisites, count, packs):
            return {
                "prerequisites": prerequisites,
                "unit": {"count": count, "time": 10, "ingredients": packs},
            }

        data = {
            "technology": {
                "root": technology([], 5, [["pack-a", 1]]),
                "left": technology(["root"], 10, [["pack-a", 2]]),
                "right": technology(["root"], 20, [["pack-a", 1], ["pack-b", 3]]),
                "target": technology(["left", "right", "nullius-checkpoint-iron-ingot"], 1, [["pack-b", 1]]),
                "nullius-checkpoint-iron-ingot": technology([], 1, [["pack-b", 1], ["nullius-checkpoint", 1]]),
                "outside": technology([], 100, [["pack-c", 1]]),
                "triggered": {"research_trigger": {"type": "craft-item"}},
            }
        }
        data["technology"]["target"]["prerequisites"].append("triggered")

        closure = describe_research_closures(data, ["target"])[0]

        self.assertEqual(
            closure["technologies"],
            ["left", "nullius-checkpoint-iron-ingot", "right", "root", "target", "triggered"],
        )
        self.assertEqual(closure["triggered_technologies"], ["triggered"])
        self.assertEqual(closure["pack_units"], {"pack-a": 45, "pack-b": 61})
        self.assertEqual(closure["lab_seconds"], 360)

    def test_research_closure_rejects_formula_costs(self) -> None:
        data = {
            "technology": {
                "target": {
                    "prerequisites": [],
                    "unit": {
                        "count_formula": "L",
                        "time": 1,
                        "ingredients": [["pack-a", 1]],
                    },
                }
            }
        }

        with self.assertRaisesRegex(TestFailure, "no fixed cost: target"):
            describe_research_closures(data, ["target"])

    def test_describes_all_resolved_product_producers(self) -> None:
        data = {
            "item": {"target": {}, "ore": {}, "waste": {}},
            "recipe": {
                "target-from-ore": {
                    "enabled": False,
                    "ingredients": [{"name": "ore", "amount": 3}],
                    "results": [{"name": "target", "amount": 1}],
                },
                "target-byproduct": {
                    "enabled": True,
                    "ingredients": [{"name": "ore", "amount": 2}],
                    "results": [
                        {"name": "waste", "amount": 1},
                        {"name": "target", "amount": 2},
                    ],
                },
            },
            "technology": {
                "target-tech": {
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "target-from-ore"}
                    ]
                }
            },
        }

        descriptions = describe_products(data, ["target"])

        self.assertEqual(descriptions[0]["name"], "target")
        self.assertEqual(
            [recipe["name"] for recipe in descriptions[0]["producers"]],
            ["target-byproduct", "target-from-ore"],
        )
        self.assertEqual(
            descriptions[0]["producers"][1]["unlock_technologies"],
            ["target-tech"],
        )

    def test_product_report_distinguishes_enabled_from_locked_recipes(self) -> None:
        data = {
            "item": {"ore": {}, "target": {}},
            "recipe": {
                name: {"enabled": enabled, "ingredients": [{"name": "ore", "amount": 1}],
                       "results": [{"name": "target", "amount": 1}]}
                for name, enabled in (("open", True), ("locked", False))
            },
            "technology": {},
        }
        output = StringIO()
        with patch("sys.argv", ["analyzer", "--describe-product", "target"]), \
                patch("analyze_factorio_prereqs.dump_resolved_data", return_value=(data, None)), \
                redirect_stdout(output):
            self.assertEqual(main(), 0)
        lines = output.getvalue().splitlines()
        unlocks = {lines[index - 3].split(":")[0].strip(): line.split(": ")[1]
                   for index, line in enumerate(lines) if "unlocks:" in line}
        self.assertEqual(unlocks, {"open": "enabled", "locked": "none"})

    def test_describes_consumers_and_net_consumption(self) -> None:
        data = {
            "fluid": {"water": {}},
            "item": {"ore": {}, "product": {}},
            "recipe": {
                "consume-water": {
                    "enabled": False,
                    "ingredients": [
                        {"type": "fluid", "name": "water", "amount": 10},
                        {"type": "item", "name": "ore", "amount": 1},
                    ],
                    "results": [{"name": "product", "amount": 1}],
                },
                "recycle-water": {
                    "enabled": True,
                    "ingredients": [
                        {"type": "fluid", "name": "water", "amount": 20},
                    ],
                    "results": [
                        {"name": "product", "amount": 1},
                        {"type": "fluid", "name": "water", "amount": 5},
                    ],
                },
            },
            "assembling-machine": {
                "electric-machine": {
                    "crafting_categories": ["crafting"],
                    "energy_source": {"type": "electric"},
                },
                "void-machine": {
                    "crafting_categories": ["crafting"],
                    "energy_source": {"type": "void"},
                },
            },
            "technology": {
                "consumer-tech": {
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "consume-water"}
                    ]
                }
            },
        }

        descriptions = describe_consumers(data, ["water"])

        self.assertEqual(descriptions[0]["name"], "water")
        consumers = descriptions[0]["consumers"]
        self.assertEqual(
            [recipe["name"] for recipe in consumers],
            ["consume-water", "recycle-water"],
        )
        self.assertEqual(consumers[0]["input_amount"], 10)
        self.assertEqual(consumers[0]["returned_amount"], 0)
        self.assertEqual(consumers[0]["net_consumption"], 10)
        self.assertEqual(consumers[0]["unlock_technologies"], ["consumer-tech"])
        self.assertEqual(
            [executor["name"] for executor in consumers[0]["executors"]],
            ["electric-machine", "void-machine"],
        )
        self.assertFalse(consumers[0]["electricity_required"])
        self.assertEqual(consumers[1]["input_amount"], 20)
        self.assertEqual(consumers[1]["returned_amount"], 5)
        self.assertEqual(consumers[1]["net_consumption"], 15)

    def test_finds_structural_dependency_at_technology_boundary(self) -> None:
        data = {
            "item": {
                "science": {},
                "machine": {},
                "titanium": {},
                "steel": {},
            },
            "recipe": {
                "make-science": {
                    "enabled": False,
                    "ingredients": [{"name": "machine", "amount": 1}],
                    "results": [{"name": "science", "amount": 1}],
                },
                "make-machine": {
                    "enabled": False,
                    "ingredients": [
                        {"name": "steel", "amount": 2},
                        {"name": "titanium", "amount": 1},
                    ],
                    "results": [{"name": "machine", "amount": 1}],
                },
            },
            "technology": {
                "machines": {
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "make-machine"}
                    ]
                },
                "science": {
                    "prerequisites": ["machines"],
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "make-science"}
                    ],
                },
            },
        }
        args = SimpleNamespace(
            targets=["science"],
            technology=["science"],
            surface_property=[],
            forbid_category=[],
            recipe=[],
            available=[],
            raw=[],
        )

        report = find_dependency_paths(data, args, ["titanium"])

        self.assertEqual(report["missing"], [])
        self.assertEqual(
            report["matches"][0]["path"],
            [
                {
                    "product": "science",
                    "producer": "make-science",
                    "ingredient": "machine",
                },
                {
                    "product": "machine",
                    "producer": "make-machine",
                    "ingredient": "titanium",
                },
            ],
        )

    def test_dependency_query_excludes_recipes_beyond_boundary(self) -> None:
        data = {
            "item": {"target": {}, "ore": {}, "titanium": {}},
            "recipe": {
                "base-route": {
                    "enabled": False,
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "target", "amount": 1}],
                },
                "later-route": {
                    "enabled": False,
                    "ingredients": [{"name": "titanium", "amount": 1}],
                    "results": [{"name": "target", "amount": 1}],
                },
            },
            "technology": {
                "base": {
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "base-route"}
                    ]
                },
                "later": {
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "later-route"}
                    ]
                },
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=["base"],
            surface_property=[],
            forbid_category=[],
            recipe=[],
            available=[],
            raw=[],
        )

        report = find_dependency_paths(data, args, ["titanium"])

        self.assertEqual(report["matches"], [])
        self.assertEqual(
            report["missing"],
            [{"target": "target", "dependency": "titanium"}],
        )

    def test_dependency_query_ignores_byproduct_as_implicit_route(self) -> None:
        data = {
            "item": {
                "target": {},
                "waste": {},
                "titanium": {},
                "useful-product": {},
            },
            "recipe": {
                "make-target": {
                    "enabled": True,
                    "ingredients": [{"name": "waste", "amount": 1}],
                    "results": [{"name": "target", "amount": 1}],
                },
                "titanium-process": {
                    "enabled": True,
                    "main_product": "useful-product",
                    "ingredients": [{"name": "titanium", "amount": 1}],
                    "results": [
                        {"name": "useful-product", "amount": 1},
                        {"name": "waste", "amount": 1},
                    ],
                },
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=[],
            surface_property=[],
            forbid_category=[],
            recipe=[],
            available=[],
            raw=[],
        )

        report = find_dependency_paths(data, args, ["titanium"])

        self.assertEqual(report["matches"], [])

    def test_dependency_query_can_explicitly_select_byproduct_route(self) -> None:
        data = {
            "item": {
                "target": {},
                "waste": {},
                "titanium": {},
                "useful-product": {},
            },
            "recipe": {
                "make-target": {
                    "enabled": True,
                    "ingredients": [{"name": "waste", "amount": 1}],
                    "results": [{"name": "target", "amount": 1}],
                },
                "titanium-process": {
                    "enabled": True,
                    "main_product": "useful-product",
                    "ingredients": [{"name": "titanium", "amount": 1}],
                    "results": [
                        {"name": "useful-product", "amount": 1},
                        {"name": "waste", "amount": 1},
                    ],
                },
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=[],
            surface_property=[],
            forbid_category=[],
            recipe=[("waste", "titanium-process")],
            available=[],
            raw=[],
        )

        report = find_dependency_paths(data, args, ["titanium"])

        self.assertEqual(
            report["matches"][0]["path"],
            [
                {
                    "product": "target",
                    "producer": "make-target",
                    "ingredient": "waste",
                },
                {
                    "product": "waste",
                    "producer": "titanium-process",
                    "ingredient": "titanium",
                },
            ],
        )

    def test_dependency_query_stops_at_declared_boundary(self) -> None:
        data = {
            "item": {"target": {}, "assembly": {}, "titanium": {}},
            "recipe": {
                "make-target": {
                    "enabled": True,
                    "ingredients": [{"name": "assembly", "amount": 1}],
                    "results": [{"name": "target", "amount": 1}],
                },
                "make-assembly": {
                    "enabled": True,
                    "ingredients": [{"name": "titanium", "amount": 1}],
                    "results": [{"name": "assembly", "amount": 1}],
                },
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=[],
            surface_property=[],
            forbid_category=[],
            recipe=[],
            available=["assembly"],
            raw=[],
        )

        report = find_dependency_paths(data, args, ["titanium"])

        self.assertEqual(report["matches"], [])

    def test_dependency_query_rejects_unknown_product(self) -> None:
        args = SimpleNamespace(
            targets=["target"],
            technology=[],
            surface_property=[],
            forbid_category=[],
            recipe=[],
            available=[],
            raw=[],
        )

        with self.assertRaisesRegex(TestFailure, "products are unknown: missing"):
            find_dependency_paths(
                {"item": {"target": {}}}, args, ["missing"]
            )

    def test_describes_locked_recipe_without_resolving_ingredients(self) -> None:
        data = {
            "recipe": {
                "bad-science": {
                    "enabled": False,
                    "categories": ["research-crafting"],
                    "energy_required": 120,
                    "ingredients": [{"name": "unreachable", "amount": 50}],
                    "results": [{"name": "science", "amount": 1}],
                }
            },
            "technology": {
                "science-tech": {
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "bad-science"}
                    ]
                }
            },
        }

        self.assertEqual(
            describe_recipes(data, ["bad-science"]),
            [{
                "name": "bad-science",
                "enabled": False,
                "category": "research-crafting",
                "categories": ["research-crafting"],
                "subgroup": None,
                "order": None,
                "energy_required": 120.0,
                "allow_productivity": False,
                "maximum_productivity": None,
                "ingredients": [{"name": "unreachable", "amount": 50}],
                "results": [{"name": "science", "amount": 1}],
                "surface_conditions": [],
                "unlock_technologies": ["science-tech"],
            }],
        )

    def test_adds_minimum_raw_bootstrap_for_byproduct_cycle(self) -> None:
        steps = [
            {
                "producer": "make-hydrogen",
                "cycles": 1,
                "ingredients": [{"name": "hcl", "amount": 3}],
                "outputs": [{"name": "hydrogen", "amount": 1}],
            },
            {
                "producer": "return-hcl",
                "cycles": 1,
                "ingredients": [{"name": "hydrogen", "amount": 1}],
                "outputs": [{"name": "hcl", "amount": 1}],
            },
        ]
        raw_inputs = {"hcl": 2}

        added = add_raw_bootstrap_for_execution(
            steps, raw_inputs, {}, {}, {"hcl"}
        )

        self.assertEqual(added, {"hcl": 1})
        self.assertEqual(raw_inputs, {"hcl": 3})

    def test_raw_bootstrap_remains_as_downstream_byproduct_surplus(self) -> None:
        data = {
            "item": {
                "salt": {"name": "salt"},
                "machine-item": {
                    "name": "machine-item",
                    "place_result": "machine",
                },
            },
            "recipe": {
                "make-precursor": {
                    "name": "make-precursor",
                    "enabled": True,
                    "categories": ["chemistry"],
                    "energy_required": 1,
                    "ingredients": [{"name": "salt", "amount": 3}],
                    "results": [{"name": "precursor", "amount": 1}],
                },
                "make-product": {
                    "name": "make-product",
                    "enabled": True,
                    "categories": ["chemistry"],
                    "energy_required": 1,
                    "ingredients": [{"name": "precursor", "amount": 1}],
                    "results": [
                        {"name": "product", "amount": 1},
                        {"name": "salt", "amount": 1},
                    ],
                },
            },
            "simple-entity": {
                "salt-rock": {"name": "salt-rock", "minable": {"result": "salt"}},
            },
            "assembling-machine": {
                "machine": {
                    "name": "machine",
                    "crafting_categories": ["chemistry"],
                    "crafting_speed": 1,
                    "energy_usage": "1W",
                    "energy_source": {"type": "void"},
                    "minable": {"result": "machine-item"},
                },
            },
        }
        args = SimpleNamespace(
            targets=["product"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=["machine-item"],
            executor=[("chemistry", "machine")],
            raw=["salt"],
        )

        manifest = build_production_manifest(
            data, analyze(data, args), {"product": 1}, []
        )

        self.assertEqual(manifest["bootstrap_raw_inputs"], {"salt": 1})
        self.assertEqual(manifest["raw_inputs"], {"salt": 3})
        self.assertEqual(manifest["surplus"], {"salt": 1})

    def test_selects_renewable_route_and_reports_technology_and_machine(self) -> None:
        data = {
            "item": {
                "target": {"name": "target"},
                "ore": {"name": "ore"},
                "catalyst": {"name": "catalyst"},
                "broken-machine": {"name": "broken-machine"},
                "machine-item": {
                    "name": "machine-item",
                    "place_result": "machine",
                },
            },
            "recipe": {
                "repair-target": {
                    "name": "repair-target",
                    "enabled": True,
                    "categories": ["crafting"],
                    "ingredients": [
                        {"type": "item", "name": "broken-machine", "amount": 1}
                    ],
                    "results": [{"type": "item", "name": "target", "amount": 1}],
                },
                "make-target": {
                    "name": "make-target",
                    "enabled": False,
                    "categories": ["crafting"],
                    "ingredients": [{"type": "item", "name": "ore", "amount": 2}],
                    "results": [{"type": "item", "name": "target", "amount": 1}],
                },
            },
            "technology": {
                "prerequisite-tech": {
                    "name": "prerequisite-tech",
                    "prerequisites": [],
                },
                "target-tech": {
                    "name": "target-tech",
                    "prerequisites": ["prerequisite-tech"],
                    "effects": [
                        {"type": "unlock-recipe", "recipe": "make-target"}
                    ],
                },
            },
            "simple-entity": {
                "ore-rock": {
                    "name": "ore-rock",
                    "minable": {"result": "ore"},
                }
            },
            "container": {
                "wreck": {
                    "name": "wreck",
                    "minable": {"result": "broken-machine"},
                }
            },
            "assembling-machine": {
                "machine": {
                    "name": "machine",
                    "crafting_categories": ["crafting"],
                    "minable": {"result": "machine-item"},
                }
            },
            "character": {
                "character": {
                    "name": "character",
                    "crafting_categories": ["crafting"],
                }
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=["prerequisite-tech"],
            surface_property=[],
            available=[],
            raw=["ore"],
        )

        report = analyze(data, args)

        self.assertEqual(report["unresolved"], [])
        self.assertEqual(
            report["selected_recipes"][0]["producer"], "make-target"
        )
        self.assertEqual(report["required_technologies"], ["target-tech"])
        self.assertEqual(report["raw_sources"], {"ore": ["simple-entity:ore-rock"]})
        self.assertEqual(
            report["crafting_categories"]["crafting"],
            {"machine_items": ["machine-item"], "characters": ["character"]},
        )

    def test_pinned_cycle_reports_every_underivable_product(self) -> None:
        # Ore reaches every part, but the pins route each part through two
        # others, so no acyclic route exists and the report follows the cycle.
        def make(inputs, product):
            return {"enabled": True, "categories": ["crafting"],
                    "ingredients": [{"type": "item", "name": name, "amount": 1} for name in inputs],
                    "results": [{"type": "item", "name": product, "amount": 1}]}
        names = [f"part-{index}" for index in range(12)]
        recipes = {"make-target": make(["part-0"], "target")}
        for index, name in enumerate(names):
            recipes[f"dig-{name}"] = make(["ore"], name)
            recipes[f"loop-{name}"] = make([names[(index + 1) % 12], names[(index + 2) % 12]], name)
        data = {"recipe": recipes, "technology": {},
                "simple-entity": {"rock": {"name": "rock", "minable": {"result": "ore"}}},
                "character": {"character": {"crafting_categories": ["crafting"]}}}
        args = SimpleNamespace(targets=["target"], technology=[], surface_property=[], available=[],
                               raw=["ore"], recipe=[(name, f"loop-{name}") for name in names])
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], ["target"])
        self.assertEqual(report["cyclic_producers"]["target"], [{"producer": "make-target", "input": "part-0"}])
        self.assertEqual(report["cyclic_producers"]["part-0"], [{"producer": "loop-part-0", "input": "part-1"}])
        self.assertEqual(set(report["cyclic_producers"]), set(names) | {"target"})

    def test_hidden_technology_never_supplies_a_recipe_unlock(self) -> None:
        recipe = {"enabled": False, "categories": ["crafting"],
                  "ingredients": [{"type": "item", "name": "ore", "amount": 1}],
                  "results": [{"type": "item", "name": "target", "amount": 1}]}
        unlock = [{"type": "unlock-recipe", "recipe": "make-target"}]
        data = {
            "recipe": {"make-target": recipe},
            "technology": {
                "base": {"name": "base", "prerequisites": []},
                "visible": {"name": "visible", "prerequisites": ["base"], "effects": unlock},
                # Fewer prerequisites, so only its visibility keeps it out.
                "hidden-vanilla": {"name": "hidden-vanilla", "hidden": True, "enabled": False,
                                   "prerequisites": [], "effects": unlock},
            },
            "simple-entity": {"rock": {"name": "rock", "minable": {"result": "ore"}}},
            "character": {"character": {"crafting_categories": ["crafting"]}},
        }
        args = SimpleNamespace(targets=["target"], technology=[], surface_property=[], available=[], raw=["ore"])
        report = analyze(data, args)
        self.assertEqual(report["required_technologies"], ["base", "visible"])

    def test_missing_product_fails_closed(self) -> None:
        args = SimpleNamespace(
            targets=["missing"],
            technology=[],
            surface_property=[],
            available=[],
            raw=[],
        )
        report = analyze({}, args)
        self.assertEqual(report["unresolved"], ["missing"])
        self.assertEqual(report["blocked_recipes"], [{"product": "missing", "recipe": None}])

    def test_unresolved_diagnostics_trace_material_cycle(self) -> None:
        args = SimpleNamespace(targets=["a"], technology=[], surface_property=[], available=[], raw=[])
        data = {"character": {"character": {"crafting_categories": ["crafting"]}},
                "recipe": {
                    "make-a": {"enabled": True, "ingredients": [{"name": "b", "amount": 1}],
                               "results": [{"name": "a", "amount": 1}]},
                    "make-b": {"enabled": True, "ingredients": [{"name": "a", "amount": 1}],
                               "results": [{"name": "b", "amount": 1}]}}}
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], ["a"])
        self.assertEqual(report["blocked_recipes"], [
            {"product": "a", "recipe": "make-a", "blocked_ingredients": ["b"], "missing_executor": False},
            {"product": "b", "recipe": "make-b", "blocked_ingredients": ["a"], "missing_executor": False}])

    def test_selected_route_never_feeds_on_its_own_product(self) -> None:
        def recipe(ingredient, result):
            return {"enabled": True, "ingredients": [{"name": ingredient, "amount": 1}],
                    "results": [{"name": result, "amount": 1}]}
        data = {"character": {"character": {"crafting_categories": ["crafting"]}},
                "resource": {"rock": {"minable": {"result": "ore"}}},
                "recipe": {"dehydrate": recipe("sludge", "dust"), "dispose": recipe("dust", "sludge"),
                           "crush": recipe("ore", "dust")}}
        args = SimpleNamespace(targets=["dust"], technology=[], surface_property=[], available=[],
                               raw=["ore"], recipe=[("dust", "dehydrate")])
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], ["dust"])
        self.assertEqual(report["cyclic_producers"], {
            "dust": [{"producer": "dehydrate", "input": "sludge"}],
            "sludge": [{"producer": "dispose", "input": "dust"}]})
        args = SimpleNamespace(targets=[], technology=[], surface_property=[], available=[],
                               raw=["ore"], craft=["dehydrate"])
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        self.assertEqual({step["product"]: step["producer"] for step in report["selected_recipes"]},
                         {"<recipe:dehydrate>": "dehydrate", "sludge": "dispose", "dust": "crush"})

    def test_fixed_recipe_machine_runs_only_its_recipe(self) -> None:
        # A Gleba air filter is fixed to Gleba air; it cannot make ordinary air.
        data = {"item": {"filter": {"place_result": "filter"}},
                "assembling-machine": {"filter": {"crafting_categories": ["filtration"],
                                                  "minable": {"result": "filter"}, "fixed_recipe": "gleba-air"}},
                "recipe": {
                    "gleba-air": {"name": "gleba-air", "categories": ["filtration"], "ingredients": [],
                                  "results": [{"name": "gleba-air", "amount": 1}]},
                    "air": {"name": "air", "categories": ["filtration"], "ingredients": [],
                            "results": [{"name": "air", "amount": 1}]}}}
        args = SimpleNamespace(targets=["air"], technology=[], surface_property=[], available=[],
                               available_machine=["filter"], raw=[])
        self.assertEqual(analyze(data, args)["unresolved"], ["air"])
        args.targets = ["gleba-air"]
        self.assertEqual(analyze(data, args)["unresolved"], [])

    def test_marginal_route_does_not_build_its_machines(self) -> None:
        # The first filter needs carbon dioxide burned from ore; carbon dioxide
        # separated from air needs a standing filter, which needs its research.
        data = {"character": {"character": {"crafting_categories": ["crafting"]}},
                "technology": {"filtration": {"effects": [{"type": "unlock-recipe", "recipe": "filter"}]}},
                "resource": {"rock": {"minable": {"result": "ore"}}},
                "item": {"filter": {"place_result": "filter"}},
                "assembling-machine": {"filter": {"crafting_categories": ["filtration"],
                                                  "minable": {"result": "filter"}}},
                "recipe": {
                    "collect": {"name": "collect", "enabled": True, "categories": ["filtration"], "ingredients": [],
                                "results": [{"name": "air", "amount": 1}]},
                    "separate": {"name": "separate", "enabled": True, "ingredients": [{"name": "air", "amount": 1}],
                                 "results": [{"name": "co2", "amount": 1}]},
                    "burn": {"name": "burn", "enabled": True, "ingredients": [{"name": "ore", "amount": 1}],
                             "results": [{"name": "co2", "amount": 1}]},
                    "filter": {"name": "filter", "enabled": False, "ingredients": [{"name": "co2", "amount": 1}],
                               "results": [{"name": "filter", "amount": 1}]}}}
        args = SimpleNamespace(targets=["co2"], technology=[], surface_property=[], available=[],
                               raw=["ore"], recipe=[("co2", "separate")])
        self.assertEqual(analyze(data, args)["unresolved"], ["co2"])
        args.marginal = True
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        self.assertEqual(sorted(step["product"] for step in report["selected_recipes"]), ["air", "co2"])
        self.assertEqual(report["required_technologies"], ["filtration"])

    def test_recipe_requires_an_executor(self) -> None:
        data = {
            "item": {
                "chemical-plant": {
                    "name": "chemical-plant",
                    "place_result": "chemical-plant",
                }
            },
            "recipe": {
                "make-fluid": {
                    "name": "make-fluid",
                    "enabled": True,
                    "categories": ["chemistry"],
                    "ingredients": [],
                    "results": [{"type": "fluid", "name": "fluid", "amount": 1}],
                }
            },
            "assembling-machine": {
                "chemical-plant": {
                    "name": "chemical-plant",
                    "crafting_categories": ["chemistry"],
                    "fluid_boxes": [{"production_type": "output"}],
                    "minable": {"result": "chemical-plant"},
                }
            },
        }
        args = SimpleNamespace(
            targets=["fluid"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=[],
            raw=[],
        )

        self.assertEqual(analyze(data, args)["unresolved"], ["fluid"])

        args.available_machine = ["chemical-plant"]
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        self.assertEqual(
            report["selected_recipes"][0]["provider"],
            "<available:chemical-plant>",
        )

    def test_fluid_ports_choose_among_repeated_executors(self) -> None:
        recipe = {"enabled": True, "categories": ["roasting"]}
        data = {
            "item": {
                "small": {"name": "small", "place_result": "small-mode"},
                "medium": {"name": "medium", "place_result": "medium-mode"},
                "ore": {"name": "ore"},
            },
            "recipe": {
                "roast": {**recipe, "name": "roast",
                          "ingredients": [{"name": "ore", "amount": 1}],
                          "results": [{"name": "metal", "amount": 1}]},
                "reduce": {**recipe, "name": "reduce",
                           "ingredients": [{"name": "ore", "amount": 1}],
                           "results": [{"name": "sodium", "amount": 1},
                                       {"type": "fluid", "name": "gas", "amount": 1}]},
            },
            "assembling-machine": {
                "small-mode": {"name": "small-mode", "crafting_categories": ["roasting"],
                               "minable": {"result": "small"}},
                "medium-mode": {"name": "medium-mode", "crafting_categories": ["roasting"],
                                "fluid_boxes": [{"production_type": "output"}],
                                "minable": {"result": "medium"}},
            },
            "character": {"character": {"crafting_categories": ["roasting"]}},
        }
        args = SimpleNamespace(
            targets=["metal", "sodium"], technology=[], surface_property=[], available=[],
            available_machine=["small", "medium"], raw=["ore"],
            executor=[("roasting", "small-mode")],
        )
        # The hand cannot make gas, and the only selected entity has no fluid port.
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], ["sodium"])

        args.executor.append(("roasting", "medium-mode"))
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        executors = {step["producer"]: step["executor"]["name"] for step in report["selected_recipes"]}
        self.assertEqual(executors["reduce"], "medium-mode")
        self.assertIn(executors["roast"], {"small-mode", "medium-mode"})

    def test_quantifies_batches_byproducts_ticks_and_fluid_fuel(self) -> None:
        data = {
            "item": {
                "ore": {"name": "ore"},
                "machine-item": {
                    "name": "machine-item",
                    "place_result": "machine-fluid",
                },
            },
            "fluid": {"fuel": {"name": "fuel", "fuel_value": "10kJ"}},
            "recipe": {
                "make-product": {
                    "name": "make-product",
                    "enabled": True,
                    "categories": ["chemistry"],
                    "energy_required": 2,
                    "ingredients": [
                        {"type": "item", "name": "ore", "amount": 2},
                        {"type": "item", "name": "catalyst", "amount": 1},
                    ],
                    "results": [
                        {"type": "item", "name": "product", "amount": 2},
                        {"type": "item", "name": "byproduct", "amount": 1},
                        {"type": "item", "name": "catalyst", "amount": 1},
                    ],
                }
            },
            "simple-entity": {
                "ore-rock": {
                    "name": "ore-rock",
                    "minable": {"result": "ore"},
                },
                "catalyst-rock": {
                    "name": "catalyst-rock",
                    "minable": {"result": "catalyst"},
                },
            },
            "assembling-machine": {
                "machine-fluid": {
                    "name": "machine-fluid",
                    "crafting_categories": ["chemistry"],
                    "crafting_speed": 1,
                    "energy_usage": "100kW",
                    "energy_source": {"type": "fluid", "burns_fluid": True, "effectivity": 1},
                    "minable": {"result": "machine-item"},
                }
            },
        }
        args = SimpleNamespace(
            targets=["product"],
            technology=[],
            surface_property=[],
            available=["fuel"],
            available_machine=["machine-item"],
            executor=[("chemistry", "machine-fluid")],
            raw=["ore", "catalyst"],
        )

        report = analyze(data, args)
        manifest = build_production_manifest(
            data, report, {"product": 3}, ["fuel"]
        )

        self.assertEqual(manifest["raw_inputs"], {"catalyst": 1, "ore": 4})
        self.assertEqual(manifest["fuel_consumption"], {"fuel": 40})
        self.assertEqual(manifest["available_inputs"], {"fuel": 40})
        self.assertEqual(
            manifest["surplus"],
            {"byproduct": 2, "catalyst": 1, "product": 1},
        )
        step = manifest["steps"][0]
        self.assertEqual(step["cycles"], 2)
        self.assertEqual(step["ticks_per_cycle"], 120)
        self.assertEqual(step["total_ticks_single_executor"], 240)
        self.assertEqual(step["fuel"]["amount_per_cycle"], 20)

    def test_fuel_recipe_is_quantified_by_net_output(self) -> None:
        data = {
            "item": {
                "hydro": {"name": "hydro", "place_result": "hydro-fluid"},
                "lava": {"name": "lava"},
            },
            "fluid": {"gas": {"name": "gas", "fuel_value": "20kJ"}},
            "recipe": {
                "extract-gas": {
                    "name": "extract-gas",
                    "enabled": True,
                    "categories": ["treatment"],
                    "energy_required": 2,
                    "ingredients": [
                        {"type": "item", "name": "lava", "amount": 50}
                    ],
                    "results": [
                        {"type": "fluid", "name": "gas", "amount": 60}
                    ],
                }
            },
            "simple-entity": {
                "lava-source": {
                    "name": "lava-source",
                    "minable": {"result": "lava"},
                }
            },
            "assembling-machine": {
                "hydro-fluid": {
                    "name": "hydro-fluid",
                    "crafting_categories": ["treatment"],
                    "crafting_speed": 1,
                    "energy_usage": "240kW",
                    "energy_source": {"type": "fluid", "burns_fluid": True},
                    "fluid_boxes": [{"production_type": "output"}],
                    "minable": {"result": "hydro"},
                }
            },
        }
        args = SimpleNamespace(
            targets=["gas"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=["hydro"],
            executor=[("treatment", "hydro-fluid")],
            raw=["lava"],
            stock=[("gas", 24)],
        )

        report = analyze(data, args)
        manifest = build_production_manifest(
            data, report, {"gas": 64}, ["gas"], {"gas": 24}
        )

        self.assertEqual(manifest["raw_inputs"], {"lava": 100})
        self.assertEqual(manifest["fuel_consumption"], {"gas": 48})
        self.assertEqual(manifest["surplus"], {"gas": 32})
        self.assertEqual(manifest["steps"][0]["cycles"], 2)

        primed = build_production_manifest(
            data, report, {"gas": 40}, ["gas"], {"gas": 24}
        )
        self.assertEqual(primed["initial_stock"], {"gas": 24})
        self.assertEqual(primed["raw_inputs"], {"lava": 50})
        self.assertEqual(primed["fuel_consumption"], {"gas": 24})
        self.assertEqual(primed["surplus"], {"gas": 20})
        self.assertEqual(primed["steps"][0]["cycles"], 1)
        # Without stocked gas the machine never starts.
        args.stock = []
        self.assertEqual(analyze(data, args)["unresolved"], ["gas"])

    def test_fuel_is_quantified_after_all_consuming_recipes(self) -> None:
        data = {
            "item": {
                "ore": {"name": "ore"},
                "machine-item": {
                    "name": "machine-item",
                    "place_result": "machine",
                },
                "fuel-pump-item": {
                    "name": "fuel-pump-item",
                    "place_result": "fuel-pump",
                },
            },
            "fluid": {"fuel": {"name": "fuel", "fuel_value": "10kJ"}},
            "recipe": {
                "make-a": {
                    "name": "make-a",
                    "enabled": True,
                    "categories": ["chemistry"],
                    "energy_required": 2,
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "a", "amount": 1}],
                },
                "make-b": {
                    "name": "make-b",
                    "enabled": True,
                    "categories": ["chemistry"],
                    "energy_required": 2,
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "b", "amount": 1}],
                },
                "make-fuel": {
                    "name": "make-fuel",
                    "enabled": True,
                    "categories": ["pumping"],
                    "ingredients": [],
                    "results": [
                        {"type": "fluid", "name": "fuel", "amount": 100}
                    ],
                },
            },
            "simple-entity": {
                "ore-rock": {"minable": {"result": "ore"}},
            },
            "assembling-machine": {
                "machine": {
                    "name": "machine",
                    "crafting_categories": ["chemistry"],
                    "crafting_speed": 1,
                    "energy_usage": "100kW",
                    "energy_source": {"type": "fluid", "burns_fluid": True},
                    "minable": {"result": "machine-item"},
                },
                "fuel-pump": {
                    "name": "fuel-pump",
                    "crafting_categories": ["pumping"],
                    "crafting_speed": 1,
                    "energy_source": {"type": "void"},
                    "fluid_boxes": [{"production_type": "output"}],
                    "minable": {"result": "fuel-pump-item"},
                },
            },
            "character": {
                "character": {"crafting_categories": ["crafting"]},
            },
        }
        args = SimpleNamespace(
            targets=["a", "b", "fuel"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=["machine-item", "fuel-pump-item"],
            executor=[("chemistry", "machine")],
            raw=["ore"],
        )

        report = analyze(data, args)
        manifest = build_production_manifest(
            data, report, {"a": 1, "b": 1}, ["fuel"]
        )

        self.assertEqual(manifest["fuel_consumption"], {"fuel": 40})
        self.assertEqual(manifest["raw_inputs"], {"ore": 2})
        self.assertEqual(manifest["surplus"], {"fuel": 60})
        self.assertEqual(
            [step["product"] for step in manifest["steps"]],
            ["b", "a", "fuel"],
        )

    def test_recipe_override_selects_the_declared_route(self) -> None:
        data = {
            "item": {
                "ore-a": {"name": "ore-a"},
                "ore-b": {"name": "ore-b"},
            },
            "recipe": {
                "route-a": {
                    "name": "route-a",
                    "enabled": True,
                    "ingredients": [{"name": "ore-a", "amount": 1}],
                    "results": [{"name": "product", "amount": 1}],
                },
                "route-b": {
                    "name": "route-b",
                    "enabled": True,
                    "ingredients": [{"name": "ore-b", "amount": 1}],
                    "results": [{"name": "product", "amount": 1}],
                },
            },
            "simple-entity": {
                "rock-a": {"minable": {"result": "ore-a"}},
                "rock-b": {"minable": {"result": "ore-b"}},
            },
            "character": {
                "character": {"crafting_categories": ["crafting"]},
            },
        }
        args = SimpleNamespace(
            targets=["product"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=[],
            recipe=[("product", "route-b")],
            raw=["ore-a", "ore-b"],
        )

        report = analyze(data, args)

        self.assertEqual(report["unresolved"], [])
        self.assertEqual(report["selected_recipes"][0]["producer"], "route-b")
        self.assertEqual(report["raw_sources"], {"ore-b": ["simple-entity:rock-b"]})

    def test_energy_bound_compares_machine_energy_with_target_fuel_value(self) -> None:
        def data_for(energy_usage: str | None) -> dict:
            machine = {"name": "machine", "crafting_categories": ["assembly"], "crafting_speed": 2}
            if energy_usage is not None:
                machine["energy_usage"] = energy_usage
            return {
                "item": {
                    "ore": {"name": "ore"},
                    "machine": {"name": "machine", "place_result": "machine"},
                    "fuel": {"name": "fuel", "fuel_value": "8MJ"},
                },
                "recipe": {
                    "make-fuel": {
                        "name": "make-fuel",
                        "enabled": True,
                        "categories": ["assembly"],
                        "energy_required": 10,
                        "ingredients": [{"name": "ore", "amount": 1}],
                        "results": [{"name": "fuel", "amount": 2}],
                    },
                },
                "assembling-machine": {"machine": machine},
                "resource": {"ore": {"minable": {"result": "ore"}}},
                "character": {"character": {"crafting_categories": ["crafting"]}},
            }

        args = SimpleNamespace(
            targets=["fuel"], technology=[], surface_property=[], available=[],
            available_machine=["machine"], recipe=[], raw=["ore"],
        )

        def bound(energy_usage: str | None) -> dict:
            data = data_for(energy_usage)
            manifest = build_production_manifest(
                data, analyze(data, args), {"fuel": 4}, [], marginal=True
            )
            return energy_bound(data, manifest, {"fuel": 4})

        # Two cycles of 5 s each make four fuel worth 32 MJ.
        cheap = bound("1MW")
        self.assertEqual(cheap["machine_energy_joules"], 10e6)
        self.assertEqual(cheap["target_fuel_value_joules"], 32e6)
        self.assertFalse(cheap["holds"])
        self.assertTrue(bound("4MW")["holds"])
        with self.assertRaisesRegex(TestFailure, "needs executor energy for: make-fuel"):
            bound(None)

    def test_burner_executor_burns_the_declared_item_fuel(self) -> None:
        # A 1 MW burner at half effectivity burns two 1 MJ goop per one-second plate.
        data = {
            "item": {"ore": {"name": "ore"}, "plate": {"name": "plate"}, "ash": {"name": "ash"},
                     "press": {"name": "press", "place_result": "press"},
                     "goop": {"name": "goop", "fuel_value": "1MJ", "fuel_categories": ["bio"],
                              "burnt_result": "ash"},
                     "coal": {"name": "coal", "fuel_value": "1MJ", "fuel_categories": ["chemical"]}},
            "recipe": {"plate": {"name": "plate", "enabled": True, "categories": ["pressing"], "energy_required": 1,
                                 "ingredients": [{"name": "ore", "amount": 1}],
                                 "results": [{"name": "plate", "amount": 1}]}},
            "assembling-machine": {"press": {"name": "press", "crafting_categories": ["pressing"],
                                             "crafting_speed": 1, "energy_usage": "1MW",
                                             "energy_source": {"type": "burner", "fuel_categories": ["bio"],
                                                               "effectivity": 0.5, "burnt_inventory_size": 1}}},
            "resource": {"ore": {"minable": {"result": "ore"}}},
            "character": {"character": {"crafting_categories": ["crafting"]}},
        }
        args = SimpleNamespace(targets=["plate", "goop"], technology=[], surface_property=[], available=["goop"],
                               available_machine=["press"], recipe=[], raw=["ore"])
        report = analyze(data, args)
        manifest = build_production_manifest(data, report, {"plate": 3}, ["goop"], marginal=True)
        self.assertEqual(manifest["fuel_consumption"], {"goop": 6})
        self.assertEqual(manifest["burnt_results"], {"ash": 6})
        self.assertEqual(manifest["raw_inputs"], {"ore": 3})
        self.assertEqual(manifest["available_inputs"], {"goop": 6})
        self.assertEqual(manifest["surplus"], {"ash": 6})
        for fuels in ([], ["coal"]):
            with self.assertRaisesRegex(TestFailure, "burner executor press requires exactly one --fuel"):
                build_production_manifest(data, report, {"plate": 3}, fuels, marginal=True)

    def test_burner_runs_only_once_a_fuel_it_burns_is_reachable(self) -> None:
        # Goop comes only from a press that burns goop; coal is not a fuel the press burns.
        data = {
            "item": {"ore": {"name": "ore"}, "plate": {"name": "plate"},
                     "press": {"name": "press", "place_result": "press"},
                     "goop": {"name": "goop", "fuel_value": "1MJ", "fuel_categories": ["bio"]},
                     "coal": {"name": "coal", "fuel_value": "1MJ", "fuel_categories": ["chemical"]}},
            "recipe": {name: {"name": name, "enabled": True, "categories": ["pressing"], "energy_required": 1,
                              "ingredients": [{"name": "ore", "amount": 1}],
                              "results": [{"name": name, "amount": 1}]} for name in ("plate", "goop")},
            "assembling-machine": {"press": {"name": "press", "crafting_categories": ["pressing"],
                                             "crafting_speed": 1, "energy_usage": "1MW",
                                             "energy_source": {"type": "burner", "fuel_categories": ["bio"]}}},
            "resource": {"ore": {"minable": {"result": "ore"}}, "coal": {"minable": {"result": "coal"}}},
            "character": {"character": {"crafting_categories": ["crafting"]}},
        }
        args = SimpleNamespace(targets=["plate"], technology=[], surface_property=[], available=[],
                               available_machine=["press"], recipe=[], raw=["ore", "coal"], stock=[])
        self.assertEqual(analyze(data, args)["unresolved"], ["plate"])
        # Stocked goop starts the press, which then makes its own goop.
        args.stock = [("goop", 2)]
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        steps = {step["product"]: (step["producer"], step["fuel"]) for step in report["selected_recipes"]}
        self.assertEqual(steps, {"plate": ("plate", "goop"), "goop": ("goop", "goop")})

    def test_hidden_fixed_recipe_runs_in_its_machine(self) -> None:
        data = {
            "item": {"vent": {"name": "vent", "place_result": "vent"}},
            "fluid": {"gas": {"name": "gas"}},
            "recipe": {"venting": {"name": "venting", "enabled": True, "hidden": True, "categories": ["venting"],
                                   "energy_required": 1, "ingredients": [],
                                   "results": [{"type": "fluid", "name": "gas", "amount": 10}]}},
            "assembling-machine": {"vent": {"name": "vent", "crafting_categories": ["venting"], "crafting_speed": 1,
                                            "energy_usage": "1kW", "energy_source": {"type": "void"},
                                            "fluid_boxes": [{"production_type": "output"}]}},
            "character": {"character": {"crafting_categories": ["crafting"]}},
        }
        args = SimpleNamespace(targets=["gas"], technology=[], surface_property=[], available=[],
                               available_machine=["vent"], recipe=[], raw=[])
        self.assertEqual(analyze(data, args)["unresolved"], ["gas"])
        data["assembling-machine"]["vent"]["fixed_recipe"] = "venting"
        self.assertEqual(analyze(data, args)["unresolved"], [])

    def test_expected_line_prices_its_net_growth_and_burned_fuel(self) -> None:
        def burner(speed: float, power: str) -> dict:
            return {"crafting_categories": ["culture"], "crafting_speed": speed, "energy_usage": power,
                    "energy_source": {"type": "burner", "fuel_categories": ["bio"], "effectivity": 0.5}}

        def recipe(name: str, ingredients: list, results: list) -> dict:
            return {"name": name, "enabled": True, "categories": ["culture"], "energy_required": 10,
                    "ingredients": [{"name": item, "amount": amount} for item, amount in ingredients],
                    "results": results}

        data = {
            "item": {
                "ore": {"name": "ore"}, "stock": {"name": "stock"},
                "small": {"name": "small", "place_result": "small"},
                "large": {"name": "large", "place_result": "large"},
                "fuel": {"name": "fuel", "fuel_value": "1MJ", "fuel_categories": ["bio"]},
                # The burners start on mined peat; the fuel they make needs a running burner.
                "peat": {"name": "peat", "fuel_value": "1MJ", "fuel_categories": ["bio"]},
            },
            "recipe": {
                "found": recipe("found", [("ore", 5)], [{"name": "stock", "amount": 1}]),
                # One stock returns three half the time: half a stock of net growth.
                "grow": recipe("grow", [("stock", 1), ("ore", 1)],
                               [{"name": "stock", "amount": 3, "independent_probability": 0.5}]),
                "burn": recipe("burn", [("stock", 1)], [{"name": "fuel", "amount": 10}]),
            },
            "assembling-machine": {"small": {"name": "small", **burner(1, "100kW")},
                                   "large": {"name": "large", **burner(2, "1MW")}},
            "resource": {"ore": {"minable": {"result": "ore"}}, "peat": {"minable": {"result": "peat"}}},
            "character": {"character": {"crafting_categories": ["crafting"]}},
        }

        def args(**fields) -> SimpleNamespace:
            boundary = {"targets": ["fuel"], "technology": [], "surface_property": [], "available": [],
                        "available_machine": ["small", "large"], "raw": ["ore", "peat"],
                        "executor": [("culture", "small")], "recipe": [("stock", "found")],
                        "line": [("stock", "grow")]}
            return SimpleNamespace(**(boundary | fields))

        report = analyze(data, args(recipe_executor=[("burn", "large")]))
        seed = next(step for step in report["selected_recipes"] if step["product"] == "<seed:stock>")
        self.assertEqual(seed["producer"], "found")
        with self.assertRaisesRegex(TestFailure, "burner executor large requires exactly one --fuel"):
            build_production_manifest(data, report, {"fuel": 40}, [], marginal=True, expected=True)
        manifest = build_production_manifest(data, report, {"fuel": 40}, [], marginal=True, expected=True,
                                             unfuelled_burners=True)
        cycles = {step["producer"]: step["cycles"] for step in manifest["steps"]}
        # Four stocks burn into forty fuel; eight growth cycles grow them, with no seed.
        self.assertEqual(cycles, {"burn": 4, "grow": 8})
        self.assertEqual(manifest["raw_inputs"], {"ore": 8})
        # Burning runs 5 s at 1 MW and growth 10 s at 100 kW, both at half effectivity.
        bound = fuel_bound(data, manifest, {"fuel": 40})
        self.assertEqual(bound["burned_fuel_joules"], 4 * 10e6 + 8 * 2e6)
        self.assertFalse(bound["holds"])
        with self.assertRaisesRegex(TestFailure, "probabilistic amount"):
            build_production_manifest(data, report, {"fuel": 40}, [], marginal=True, unfuelled_burners=True)
        with self.assertRaisesRegex(TestFailure, "needs another selected recipe as its seed"):
            analyze(data, args(recipe_executor=[], recipe=[("stock", "grow")]))
        with self.assertRaisesRegex(TestFailure, "cannot run burn"):
            analyze(data, args(recipe_executor=[("burn", "ore")]))

    def test_marginal_manifest_omits_machines_and_execution_order(self) -> None:
        data = {
            "item": {
                "ore": {"name": "ore"},
                "machine": {"name": "machine", "place_result": "machine"},
                "target": {"name": "target"},
            },
            "recipe": {
                "make-machine": {
                    "name": "make-machine",
                    "enabled": True,
                    "ingredients": [{"name": "ore", "amount": 50}],
                    "results": [{"name": "machine", "amount": 1}],
                },
                "make-target": {
                    "name": "make-target",
                    "enabled": True,
                    "categories": ["assembly"],
                    "ingredients": [{"name": "ore", "amount": 2}],
                    "results": [{"name": "target", "amount": 1}],
                },
            },
            "assembling-machine": {
                "machine": {
                    "name": "machine",
                    "crafting_categories": ["assembly"],
                    "crafting_speed": 1,
                },
            },
            "resource": {"ore": {"minable": {"result": "ore"}}},
            "character": {
                "character": {"crafting_categories": ["crafting"]},
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=[],
            recipe=[],
            raw=["ore"],
        )
        report = analyze(data, args)

        full = build_production_manifest(data, report, {"target": 3}, [])
        marginal = build_production_manifest(
            data, report, {"target": 3}, [], marginal=True
        )

        self.assertEqual(full["raw_inputs"], {"ore": 56})
        self.assertEqual(marginal["raw_inputs"], {"ore": 6})
        self.assertEqual(marginal["bootstrap_raw_inputs"], {})

    def test_manifest_aggregates_reconvergent_overridden_route(self) -> None:
        data = {
            "item": {
                "ore": {"name": "ore"},
                "a-override": {"name": "a-override"},
                "left": {"name": "left"},
                "z-shared": {"name": "z-shared"},
                "target": {"name": "target"},
            },
            "recipe": {
                "free-override": {
                    "name": "free-override",
                    "enabled": True,
                    "ingredients": [],
                    "results": [{"name": "a-override", "amount": 1}],
                },
                "selected-override": {
                    "name": "selected-override",
                    "enabled": True,
                    "ingredients": [{"name": "z-shared", "amount": 1}],
                    "results": [{"name": "a-override", "amount": 1}],
                },
                "make-left": {
                    "name": "make-left",
                    "enabled": True,
                    "ingredients": [{"name": "z-shared", "amount": 1}],
                    "results": [{"name": "left", "amount": 1}],
                },
                "make-shared": {
                    "name": "make-shared",
                    "enabled": True,
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "z-shared", "amount": 1}],
                },
                "make-target": {
                    "name": "make-target",
                    "enabled": True,
                    "ingredients": [
                        {"name": "a-override", "amount": 1},
                        {"name": "left", "amount": 1},
                    ],
                    "results": [{"name": "target", "amount": 1}],
                },
            },
            "simple-entity": {
                "ore-rock": {"minable": {"result": "ore"}},
            },
            "character": {
                "character": {"crafting_categories": ["crafting"]},
            },
        }
        args = SimpleNamespace(
            targets=["target"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=[],
            recipe=[("a-override", "selected-override")],
            raw=["ore"],
        )

        manifest = build_production_manifest(
            data, analyze(data, args), {"target": 1}, []
        )

        self.assertEqual(manifest["raw_inputs"], {"ore": 2})
        self.assertEqual(
            sum(
                step["cycles"]
                for step in manifest["steps"]
                if step["producer"] == "make-shared"
            ),
            2,
        )
        self.assertEqual(manifest["surplus"], {})

    def test_forbidden_category_excludes_impossible_machine_mode(self) -> None:
        data = {
            "item": {
                "intake": {"name": "intake", "place_result": "seawater-intake"},
            },
            "recipe": {
                "seawater": {
                    "name": "seawater",
                    "enabled": True,
                    "categories": ["seawater-pumping"],
                    "ingredients": [],
                    "results": [{"name": "seawater", "amount": 1}],
                },
                "lava": {
                    "name": "lava",
                    "enabled": True,
                    "categories": ["lava-pumping"],
                    "ingredients": [],
                    "results": [{"name": "lava", "amount": 1}],
                },
                "a-normal-pack": {
                    "name": "a-normal-pack",
                    "enabled": True,
                    "ingredients": [{"name": "seawater", "amount": 1}],
                    "results": [{"name": "pack", "amount": 1}],
                },
                "b-volcanic-pack": {
                    "name": "b-volcanic-pack",
                    "enabled": True,
                    "ingredients": [{"name": "lava", "amount": 1}],
                    "results": [{"name": "pack", "amount": 1}],
                },
            },
            "assembling-machine": {
                "seawater-intake": {
                    "name": "seawater-intake",
                    "crafting_categories": ["seawater-pumping"],
                    "minable": {"result": "intake"},
                },
                "lava-intake": {
                    "name": "lava-intake",
                    "crafting_categories": ["lava-pumping"],
                    "minable": {"result": "intake"},
                },
            },
            "character": {
                "character": {"crafting_categories": ["crafting"]},
            },
        }
        args = SimpleNamespace(
            targets=["pack"],
            technology=[],
            surface_property=[],
            available=[],
            available_machine=["intake"],
            raw=[],
            forbid_category=["seawater-pumping"],
        )

        report = analyze(data, args)

        self.assertEqual(report["unresolved"], [])
        self.assertEqual(report["forbidden_categories"], ["seawater-pumping"])
        selected = {
            step["product"]: step["producer"]
            for step in report["selected_recipes"]
        }
        self.assertEqual(selected["pack"], "b-volcanic-pack")
        self.assertEqual(selected["lava"], "lava")
        self.assertNotIn("seawater", selected)

        args.forbid_category = ["typo-pumping"]
        with self.assertRaisesRegex(
            TestFailure, "unknown forbidden crafting categories: typo-pumping"
        ):
            analyze(data, args)

    def test_target_counts_and_overlay_fail_closed(self) -> None:
        self.assertEqual(parse_target("item"), ("item", 1))
        self.assertEqual(parse_target("item=2.5"), ("item", 2.5))

        data = {"item": {"existing": {"name": "existing"}}}
        overlay = self.create_temp_file(
            '{"item": {"added": {"name": "added"}}}'
        )
        merge_prototype_overlay(data, overlay)
        self.assertIn("added", data["item"])

        replacement = self.create_temp_file(
            '{"item": {"existing": {"name": "replacement"}}}'
        )
        with self.assertRaisesRegex(TestFailure, "refuses to replace"):
            merge_prototype_overlay(data, replacement)

    def test_forbidden_product_fails_even_when_available(self):
        data = {
            "item": {name: {"stack_size": 10} for name in ("science", "titanium")},
            "character": {"character": {"crafting_categories": ["crafting"], "crafting_speed": 1}},
            "recipe": {"science": {
                "name": "science", "enabled": True, "categories": ["crafting"],
                "ingredients": [{"type": "item", "name": "titanium", "amount": 1}],
                "results": [{"type": "item", "name": "science", "amount": 1}],
            }},
            "technology": {},
        }
        argv = ["--available", "titanium", "--forbid-product", "titanium", "science"]
        args = parse_arguments(argv)
        args.targets = ["science"]
        report = analyze(data, args)
        self.assertEqual(report["unresolved"], [])
        self.assertEqual(report["forbidden_dependencies"], ["titanium"])
        with patch("sys.argv", ["analyzer", *argv]), \
                patch("analyze_factorio_prereqs.dump_resolved_data", return_value=(data, None)), \
                redirect_stdout(StringIO()):
            self.assertEqual(main(), 1)
        args.forbid_product = ["unknown"]
        with self.assertRaisesRegex(TestFailure, "unknown forbidden products"):
            analyze(data, args)
        args.forbid_product = []
        self.assertEqual(analyze(data, args)["forbidden_dependencies"], [])

    def create_temp_file(self, contents: str) -> Path:
        handle = tempfile.NamedTemporaryFile(mode="w", delete=False)
        self.addCleanup(Path(handle.name).unlink, missing_ok=True)
        with handle:
            handle.write(contents)
        return Path(handle.name)


if __name__ == "__main__":
    unittest.main()
