"""Production-flow, fuel, thermal, startup and output-bound planner contracts."""
from pathlib import Path
import sys
import json
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from analyze_factorio_prereqs import fluid_ports_fit
from plan_factorio_factory import (TestFailure, amount, overview, solve_flow, size_factory, available_technologies,
                                  startup_reachability, read_heat_contract,
                                  research_cost, research_schedule, lab_effects, validate_config, recipe_catalog, material_consumption, research_supply_hours, analyze_science_scale, write_executor_fixture, update_markdown_section)


def recipe(name, flows, seconds=1, inputs=None, **kwargs):
    return dict(recipe=name, machine=name, item=name, seconds=seconds, flows=flows,
                inputs=inputs or {n: -v for n, v in flows.items() if v < 0},
                joules=0, energy_type="void", fuel=0, burner_fuel={}, uncertain_outputs=[], module=None, modules=0, **kwargs)


class FactoryPlannerTest(unittest.TestCase):
    def test_unavailable_science_excludes_dependent_research(self):
        data = {"technology": {
            "local": {"unit": {"ingredients": [["basic", 1]]}},
            "foreign": {"unit": {"ingredients": [["em", 1]]}},
            "child": {"prerequisites": ["foreign"]},
            "grandchild": {"prerequisites": ["child", "local"]},
        }}
        boundary = {"technologies": ["local"], "allow_all_pre_physics": True,
                    "unavailable_science": ["em"]}
        self.assertEqual(available_technologies(data, boundary), {"local"})
        boundary["unavailable_science"] = []
        self.assertEqual(available_technologies(data, boundary), set(data["technology"]))
        boundary["unavailable_science"] = ["typo"]
        with self.assertRaisesRegex(TestFailure, "unknown unavailable science"):
            available_technologies(data, boundary)
        boundary.update(technologies=["grandchild"], unavailable_science=["em"])
        with self.assertRaisesRegex(TestFailure, "requested research requires unavailable science"):
            available_technologies(data, boundary)

    def test_doc_update_preserves_other_sections_and_rejects_missing_markers(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "planet.md"
            path.write_text("before\n<!-- capacity:start -->\nold\n<!-- capacity:end -->\nafter\n")
            update_markdown_section(path, "capacity", "new")
            self.assertEqual(path.read_text(), "before\n<!-- capacity:start -->\nnew\n<!-- capacity:end -->\nafter\n")
            with self.assertRaisesRegex(TestFailure, "marker pair"):
                update_markdown_section(path, "missing", "new")

    def test_hypothetical_overlay_cannot_claim_shipping_execution(self):
        with self.assertRaisesRegex(TestFailure, "hypothetical prototypes"):
            write_executor_fixture({"provenance": {"prototype_overlay_sha256": "experiment"}},
                                   "candidate", Path("unused.lua"))

    def test_fixture_keeps_entrance_prerequisites(self):
        row = dict(recipe("make", {"pack": 1}), validation_ingredients=[], validation_outputs=[],
                   native_productivity=0)
        stage = {"name": "restricted", "allowed_technologies": ["entrance-parent", "root"],
                 "boundary": {"fuel": "gas", "surface": {"nullius-ambient-temperature": 200},
                              "allow_all_pre_physics": False, "technologies": ["root"]},
                 "plans": [{"flow": {"status": "optimal", "recipes": [row]},
                            "research": {"technologies": [{"name": "root"}]}}]}
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "fixture.lua"
            metadata = output.parent / "test.json"
            metadata.write_text('{"schema": 1, "until_tick": 32000}')
            write_executor_fixture({"stages": [stage]}, "restricted", output)
            self.assertIn('"entrance-parent"', output.read_text())
            self.assertIn('cycles = 3', output.read_text())
            self.assertEqual(json.loads(metadata.read_text())["until_tick"], 3810)
            row["native_productivity"] = 0.2
            write_executor_fixture({"stages": [stage]}, "restricted", output)
            self.assertIn('cycles = 5', output.read_text())
            row["native_productivity"] = 0.4
            write_executor_fixture({"stages": [stage]}, "restricted", output)
            self.assertIn('cycles = 3', output.read_text())
            stage["executor_cycles"] = {"make": 100000}
            with self.assertRaisesRegex(TestFailure, "exceeds 32000 ticks"):
                write_executor_fixture({"stages": [stage]}, "restricted", output)

    def test_burner_burns_the_declared_fuel_and_returns_its_burnt_result(self):
        # A 1 MW burner at half effectivity burns two 1 MJ goop per one-second plate.
        data = {"technology": {},
                "item": {"goop": {"fuel_value": "1MJ", "fuel_categories": ["bio"], "burnt_result": "ash"},
                         "coal": {"fuel_value": "1MJ", "fuel_categories": ["chemical"]}},
                "assembling-machine": {"m": {"name": "m", "type": "assembling-machine",
                    "crafting_speed": 1, "crafting_categories": ["crafting"], "energy_usage": "1MW",
                    "energy_source": {"type": "burner", "fuel_categories": ["bio"], "effectivity": 0.5,
                                      "burnt_inventory_size": 1},
                    "minable": {"result": "m"}}},
                "recipe": {"plate": {"name": "plate", "energy_required": 1,
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "plate", "amount": 1}]}}}
        boundary = {"technologies": [], "surface": {}, "machines": ["m"], "forbid_categories": [],
                    "uncertain_outputs": "exact", "heat_contract": None, "extractors": {}}
        with self.assertRaisesRegex(TestFailure, "burner executor m requires a declared burner_fuel"):
            recipe_catalog(data, boundary)
        boundary["burner_fuel"] = "coal"
        with self.assertRaisesRegex(TestFailure, "burner executor m cannot burn coal"):
            recipe_catalog(data, boundary)
        boundary["burner_fuel"] = "goop"
        rows, _, _ = recipe_catalog(data, boundary)
        self.assertEqual(rows[0]["flows"], {"ore": -1, "plate": 1, "goop": -2, "ash": 2})
        self.assertEqual(rows[0]["inputs"], {"ore": 1, "goop": 2})
        result = solve_flow(rows, {"plate": 30}, ["ore", "goop"], ["ash"])
        sized = size_factory(result)
        self.assertEqual(sized["burner_fuel_per_minute"], {"goop": 60})
        self.assertEqual(sized["fuel_per_minute"], 0)
        self.assertEqual(result["raw_per_minute"], {"ore": 30, "goop": 60})
        self.assertEqual(result["discard_per_minute"], {"ash": 60})
        # Ore left to rot is reported as spoilage beside the burnt fuel and discarded ash.
        data["item"]["ore"] = {"spoil_result": "rot", "spoil_ticks": 600}
        rows, _, _ = recipe_catalog(data, boundary)
        result = solve_flow(rows, {"plate": 30, "rot": 5}, ["ore", "goop"], ["ash"])
        report = {"stages": [{"name": "s", "unreachable_targets": [], "plans": [
            {"rate_per_minute": 30, "flow": result, "factory": size_factory(result)}]}]}
        plan = overview(report)[0]["plans"][0]
        self.assertEqual((plan["burner_fuel_per_minute"], plan["spoiled_per_minute"], plan["discard_per_minute"]),
                         ({"goop": 60}, {"ore": 5}, {"ash": 60}))

    def test_module_fill_follows_slots_recipe_flags_and_the_consumption_floor(self):
        # Two -50% modules sum to -100%, which the engine stops at -80%.
        machine = {"name": "m", "type": "assembling-machine", "crafting_speed": 1,
                   "crafting_categories": ["crafting"], "energy_usage": "1MW", "module_slots": 2,
                   "allowed_effects": ["consumption", "speed"],
                   "energy_source": {"type": "burner", "fuel_categories": ["bio"], "effectivity": 1},
                   "minable": {"result": "m"}}
        data = {"technology": {}, "item": {"goop": {"fuel_value": "1MJ", "fuel_categories": ["bio"]}},
                "module": {"eff": {"category": "efficiency", "effect": {"consumption": -0.5}},
                           "prod": {"category": "productivity", "effect": {"productivity": 0.1, "consumption": 0.4}}},
                "assembling-machine": {"m": machine},
                "lab": {"lab": {"name": "lab", "researching_speed": 1, "module_slots": 1,
                                "allowed_effects": ["productivity", "consumption"]}},
                "recipe": {"plate": {"name": "plate", "energy_required": 1,
                                     "ingredients": [{"name": "ore", "amount": 1}],
                                     "results": [{"name": "plate", "amount": 1}]},
                           "fixed": {"name": "fixed", "energy_required": 1, "allow_consumption": False,
                                     "ingredients": [{"name": "ore", "amount": 1}],
                                     "results": [{"name": "rod", "amount": 1}]}}}
        boundary = {"technologies": [], "surface": {}, "machines": ["m"], "forbid_categories": [],
                    "uncertain_outputs": "exact", "heat_contract": None, "extractors": {},
                    "burner_fuel": "goop", "module": "eff"}
        rows = {row["recipe"]: row for row in recipe_catalog(data, boundary)[0]}
        self.assertEqual((rows["plate"]["modules"], rows["plate"]["module"]), (2, "eff"))
        self.assertAlmostEqual(rows["plate"]["burner_fuel"]["goop"], 0.2)
        # A recipe that admits no consumption effect gets no efficiency module.
        self.assertEqual((rows["fixed"]["modules"], rows["fixed"]["burner_fuel"]), (0, {"goop": 1.0}))
        sized = size_factory(solve_flow([rows["plate"]], {"plate": 90}, ["ore", "goop"], []))
        self.assertEqual(sized["placement_items"], {"m": 2, "eff": 4})
        # The machine admits no productivity, so the productivity module stays out.
        boundary["module"] = "prod"
        rows = {row["recipe"]: row for row in recipe_catalog(data, boundary)[0]}
        self.assertEqual(rows["plate"]["modules"], 0)
        machine["module_slots"] = 0
        boundary["module"] = "eff"
        self.assertEqual(recipe_catalog(data, boundary)[0][0]["modules"], 0)
        with self.assertRaisesRegex(TestFailure, "research productivity is not modeled"):
            lab_effects(data, "lab", "prod")
        boundary["module"] = "typo"
        with self.assertRaisesRegex(TestFailure, "unknown module: typo"):
            recipe_catalog(data, boundary)

    def test_electric_grid_is_explicit_and_counts_installed_drain(self):
        data = {"technology": {}, "fluid": {"gas": {"fuel_value": "1kJ"}},
                "assembling-machine": {"m": {"name": "m", "type": "assembling-machine",
                    "crafting_speed": 1, "crafting_categories": ["crafting"],
                    "energy_usage": "1MW", "energy_source": {"type": "electric", "drain": "10kW", "usage_priority": "tertiary"},
                    "minable": {"result": "m"}}},
                "recipe": {"plate": {"name": "plate", "energy_required": 1,
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "plate", "amount": 1}]}}}
        boundary = {"technologies": [], "surface": {}, "fuel": "gas", "machines": ["m"],
                    "forbid_categories": [], "uncertain_outputs": "exact",
                    "heat_contract": {"MAX_HEAT": 500}, "extractors": {}}
        with self.assertRaisesRegex(TestFailure, "explicit supplied electric_grid"):
            recipe_catalog(data, boundary)
        boundary["electric_grid"] = True
        rows, _, _ = recipe_catalog(data, boundary)
        result = solve_flow(rows, {"plate": 90}, ["ore"], [])
        sized = size_factory(result)
        self.assertEqual(sized["process_machines"], 2)
        self.assertAlmostEqual(sized["electric_grid_mw"], 1.52)
        self.assertAlmostEqual(sized["electric_installed_mw"], 2.02)
        self.assertEqual(sized["electric_mw_by_priority"], {"tertiary": 1.52})
        self.assertEqual(sized["fuel_per_minute"], 0)
        self.assertEqual(result["raw_per_minute"], {"ore": 90})

    def test_electric_extractor_counts_actual_mining_time(self):
        data = {"technology": {}, "recipe": {}, "fluid": {"gas": {"fuel_value": "1kJ"}},
                "mining-drill": {"miner": {"name": "miner", "type": "mining-drill",
                    "resource_categories": ["basic-solid"], "mining_speed": .5,
                    "energy_usage": "100kW", "energy_source": {"type": "electric"},
                    "minable": {"result": "miner"}}},
                "resource": {"ore": {"minable": {"mining_time": 2, "result": "ore"}}}}
        boundary = {"technologies": [], "surface": {}, "fuel": "gas", "machines": [],
                    "forbid_categories": [], "uncertain_outputs": "exact", "electric_grid": True,
                    "heat_contract": {"MAX_HEAT": 500},
                    "extractors": {"ore": {"resource": "ore", "machines": ["miner"], "yield_fraction": 1}}}
        rows, _, _ = recipe_catalog(data, boundary)
        sized = size_factory(solve_flow(rows, {"ore": 90}, ["@resource:ore"], []))
        self.assertEqual(sized["process_machines"], 6)
        self.assertAlmostEqual(sized["electric_grid_mw"], .6)
        self.assertEqual(sized["fuel_per_minute"], 0)
        data["resource"]["ore"]["minable"]["required_fluid"] = "acid"
        with self.assertRaisesRegex(TestFailure, "mining fluid"):
            recipe_catalog(data, boundary)

    def test_flow_chooses_among_candidate_drills_and_rejects_surface_restrictions(self):
        # The fast drill takes a third of the machine time for the same ore.
        drill = {"type": "mining-drill", "resource_categories": ["basic-solid"],
                 "energy_usage": "100kW", "energy_source": {"type": "electric"}}
        data = {"technology": {}, "recipe": {}, "mining-drill": {
                    "slow": dict(drill, name="slow", mining_speed=0.5, minable={"result": "slow"}),
                    "fast": dict(drill, name="fast", mining_speed=1.5, minable={"result": "fast"}),
                    "vacuum": dict(drill, name="vacuum", mining_speed=1, minable={"result": "vacuum"},
                                   surface_conditions=[{"property": "pressure", "max": 0}])},
                "resource": {"ore": {"minable": {"mining_time": 1, "result": "ore"}}}}
        boundary = {"technologies": [], "surface": {"pressure": 1000}, "machines": [], "forbid_categories": [],
                    "uncertain_outputs": "exact", "electric_grid": True, "heat_contract": None,
                    "extractors": {"ore": {"resource": "ore", "machines": ["slow", "fast"], "yield_fraction": 1}}}
        rows, _, _ = recipe_catalog(data, boundary)
        self.assertEqual(sorted(row["machine"] for row in rows), ["fast", "slow"])
        sized = size_factory(solve_flow(rows, {"ore": 90}, ["@resource:ore"], []))
        self.assertEqual(sized["placement_items"], {"fast": 1})
        boundary["extractors"]["ore"]["machines"] = ["fast", "vacuum"]
        with self.assertRaisesRegex(TestFailure, "extractor surface restriction: vacuum"):
            recipe_catalog(data, boundary)
        boundary["extractors"]["ore"]["machines"] = ["fast", "fast"]
        with self.assertRaisesRegex(TestFailure, "distinct candidate machines"):
            recipe_catalog(data, boundary)

    def test_extraction_needs_fuel_at_startup_and_deducts_it_from_its_own_yield(self):
        data = {"technology": {}, "recipe": {}, "fluid": {"gas": {"fuel_value": "1kJ"}},
                "mining-drill": {"miner": {"name": "miner", "type": "mining-drill",
                    "resource_categories": ["basic-solid"], "mining_speed": 1,
                    "energy_usage": "1kW", "energy_source": {"type": "fluid", "burns_fluid": True},
                    "minable": {"result": "miner"}}},
                "resource": {"ore": {"minable": {"mining_time": 1, "result": "ore"}}}}
        extractor = {"resource": "ore", "machines": ["miner"], "yield_fraction": 1}
        boundary = {"technologies": [], "surface": {}, "fuel": "gas", "machines": [],
                    "forbid_categories": [], "uncertain_outputs": "exact",
                    "heat_contract": {"MAX_HEAT": 500}, "extractors": {"ore": extractor}}
        raw = ["@resource:ore"]
        rows, _, _ = recipe_catalog(data, boundary)
        rows.append(recipe("refine", {"ore": -1, "gas": 2}))
        self.assertNotIn("ore", startup_reachability(rows, {}, raw))
        self.assertNotIn("ore", startup_reachability(rows, {"gas": 0}, raw))
        self.assertIn("ore", startup_reachability(rows, {"gas": 1}, raw))
        boundary["extractors"] = {"gas": extractor}
        with self.assertRaisesRegex(TestFailure, "does not yield"):
            recipe_catalog(data, boundary)
        minable = data["resource"]["ore"]["minable"]
        del minable["result"]
        minable["results"] = [{"type": "fluid", "name": "gas", "amount": 1}]
        rows, _, _ = recipe_catalog(data, boundary)
        self.assertEqual(rows[0]["flows"]["gas"], 0)
        self.assertEqual(solve_flow(rows, {"gas": 1}, raw, [])["status"], "infeasible")
        minable["results"][0]["amount"] = 2
        rows, _, _ = recipe_catalog(data, boundary)
        self.assertEqual(solve_flow(rows, {"gas": 1}, raw, [])["status"], "optimal")

    def test_exclusion_changes_the_available_production_route(self):
        data = {"technology": {}, "fluid": {"gas": {"fuel_value": "1kJ"}},
                "assembling-machine": {"m": {"name": "m", "type": "assembling-machine",
                    "crafting_speed": 1, "crafting_categories": ["casting"],
                    "energy_source": {"type": "void"}, "minable": {"result": "m"}}},
                "recipe": {name: {"name": name, "categories": ["casting"],
                    "ingredients": [{"name": "ore", "amount": 1}],
                    "results": [{"name": "plate", "amount": count}]}
                    for name, count in (("dry", 1), ("wet", 2))}}
        boundary = {"technologies": [], "surface": {}, "fuel": "gas", "machines": ["m"],
                    "forbid_categories": [], "uncertain_outputs": "exact",
                    "heat_contract": {"MAX_HEAT": 500}, "extractors": {}, "excluded_recipes": ["wet"]}
        catalog, excluded, _ = recipe_catalog(data, boundary)
        result = solve_flow(catalog, {"plate": 60}, ["ore"], [])
        self.assertEqual(result["raw_per_minute"], {"ore": 60})
        self.assertEqual(excluded["configured"], ["wet"])
        boundary["excluded_recipes"] = []
        catalog, _, _ = recipe_catalog(data, boundary)
        self.assertEqual(solve_flow(catalog, {"plate": 60}, ["ore"], [])["raw_per_minute"], {"ore": 30})
        boundary["excluded_recipes"] = ["typo"]
        with self.assertRaisesRegex(TestFailure, "unknown excluded recipes"):
            recipe_catalog(data, boundary)

    def test_comparison_reports_gross_circulation(self):
        plan = {"flow": {"recipes": [dict(recipe("loop", {"water": -1}, inputs={"water": 10}),
                                         cycles_per_minute=2)]}}
        self.assertEqual(material_consumption(plan, "water"), 20)

    def test_science_scale_counts_entrance_and_converts_time(self):
        data = {"technology": {
            "entrance": {"unit": {"count": 1000, "time": 1, "ingredients": [["geo", 1]]}},
            "physics": {"prerequisites": ["entrance"], "unit": {
                "count": 240, "time": 1, "ingredients": [["geo", 1], ["climate", 2]]}}}}
        spec = {"research_roots": {"unlock": ["physics"]}, "factory_stages": [],
                "packs": ["geo", "climate"], "rates": [60, 120], "hours": [4, 8]}
        result = analyze_science_scale(data, {"stages": []}, spec, ["entrance"])
        packs = result["budgets"][0]["packs"]
        self.assertEqual(packs["geo"]["total"], 240)
        self.assertEqual(packs["climate"]["supply_hours"]["60"], 8 / 60)
        self.assertEqual(packs["climate"]["required_rate_per_minute"]["8"], 1)
        self.assertEqual(packs["geo"]["top_technologies"], [{"technology": "physics", "packs": 240}])
        spec["factory_stages"] = ["blocked"]
        blocked = {"name": "blocked", "plans": [{"rate_per_minute": 60,
                    "flow": {"status": "infeasible"}}]}
        result = analyze_science_scale(data, {"stages": [blocked]}, spec, ["entrance"])
        self.assertEqual(result["infeasible_stages"], ["blocked"])
        self.assertEqual(result["production_lines"], [])
        self.assertEqual(len(result["budgets"]), 1)


    def test_research_bound_requires_actual_science_supply(self):
        self.assertIsNone(research_supply_hours({"pack": 60}, {"plate": 60}))
        self.assertEqual(research_supply_hours({"a": 60, "b": 120}, {"a": 60, "b": 30}), 4 / 60)

    def test_research_schedule_uses_supply_and_labs(self):
        data = {"lab": {"lab": {"researching_speed": 1, "inputs": ["pack"]}}, "technology": {
            "a": {"unit": {"time": 60, "ingredients": [["pack", 1]]}},
            "b": {"prerequisites": ["a"], "unit": {"time": 60, "ingredients": [["pack", 1]]}}}}
        cost = {"packs": {"pack": 120}, "technologies": [
            {"name": name, "packs": {"pack": 60}, "lab_seconds_at_speed_one": 3600}
            for name in ("b", "a")]}
        result = research_schedule(data, cost, {"pack": 60}, "lab", None)
        self.assertEqual(result["lab_count"], 60)
        self.assertEqual(result["hours"], 120 / 3600)
        self.assertEqual([r["technology"] for r in result["schedule"]], ["a", "b"])
        self.assertEqual(research_schedule(data, cost, {}, "lab", None)["status"], "missing_science_supply")
        data["lab"]["lab"]["inputs"] = ["other-pack"]
        with self.assertRaisesRegex(TestFailure, "lab cannot accept research packs: pack"):
            research_schedule(data, cost, {"pack": 60}, "lab", None)

    def test_ready_queue_preserves_order_and_detects_cycles(self):
        techs = {"z": {}, "b": {}, "a": {"prerequisites": ["b"]}}
        data = {"lab": {"lab": {"researching_speed": 1}}, "technology": techs}
        cost = {"technologies": [{"name": name, "packs": {}} for name in techs]}
        result = research_schedule(data, cost, {}, "lab", None)
        self.assertEqual([r["technology"] for r in result["schedule"]], ["b", "a", "z"])
        techs["b"]["prerequisites"] = ["a"]
        with self.assertRaisesRegex(TestFailure, "cyclic research prerequisites"):
            research_schedule(data, cost, {}, "lab", None)

    def test_completed_checkpoint_needs_no_pack_supply_or_compatible_lab(self):
        checkpoint = "nullius-checkpoint-iron-ingot"
        data = {"lab": {"lab": {"researching_speed": 1, "inputs": ["other"]}}, "technology": {
            "smelting": {"unit": {"count": 1, "time": 25, "ingredients": [["geology", 1]]}},
            checkpoint: {"prerequisites": ["smelting"], "unit": {
                "count": 1, "time": 1, "ingredients": [["geology", 1], ["nullius-checkpoint", 1]]}}}}
        cost = research_cost(data, [checkpoint], ["smelting"])
        schedule = research_schedule(data, cost, {}, "lab", None)
        self.assertEqual(schedule["schedule"], [{"technology": checkpoint, "finish_seconds": 0}])
        self.assertEqual(schedule["lab_count"], 0)

    def test_configuration_rejects_invalid_rate(self):
        config = {"schema": 1, "uncertain_outputs": "exact",
                  "science_rates_per_minute": [-1], "stages": [{"name": "a", "products": {"pack": 1}}]}
        with self.assertRaises(TestFailure):
            validate_config(config)

    def test_coproduct_replaces_separate_supply(self):
        rows = [recipe("joint", {"ore": -1, "a": 1, "b": 1}),
                recipe("a-only", {"ore": -1, "a": 1}),
                recipe("b-only", {"ore": -1, "b": 1})]
        result = solve_flow(rows, {"a": 60, "b": 60}, ["ore"], [])
        self.assertEqual(result["status"], "optimal")
        self.assertEqual(result["raw_per_minute"], {"ore": 60})
        self.assertEqual([r["recipe"] for r in result["recipes"]], ["joint"])

    def test_fuel_supply_includes_its_own_consumption(self):
        rows = [recipe("gas", {"lava": -50, "gas": 65 - 24}, 2),
                recipe("science", {"gas": -41, "pack": 1})]
        result = solve_flow(rows, {"pack": 1}, ["lava"], [])
        self.assertEqual(result["raw_per_minute"], {"lava": 50})
        self.assertEqual(result["recipes"][0]["cycles_per_minute"], 1)

    def test_fluid_waste_needs_a_real_sink(self):
        rows = [recipe("process", {"ore": -1, "pack": 1, "waste": 1})]
        self.assertEqual(solve_flow(rows, {"pack": 1}, ["ore"], [])["status"], "infeasible")
        rows.append(recipe("outfall", {"waste": -1}))
        self.assertEqual(solve_flow(rows, {"pack": 1}, ["ore"], [])["status"], "optimal")

    def test_heat_balance_requires_more_source_capacity(self):
        rows = [recipe("source", {"gas": -1, "@heat:500": 2}),
                recipe("consumer", {"ore": -1, "@heat:500": -6, "pack": 1})]
        result = solve_flow(rows, {"pack": 1}, ["ore", "gas"], [])
        self.assertEqual(result["raw_per_minute"]["gas"], 3)
        rows[0]["flows"] = {"gas": -1, "@heat:200": 2}
        self.assertEqual(solve_flow(rows, {"pack": 1}, ["ore", "gas"], ["@heat:200"])["status"], "infeasible")

    def test_raw_capacity_is_enforced(self):
        rows = [recipe("make", {"ore": -1, "pack": 1})]
        self.assertEqual(solve_flow(rows, {"pack": 10}, ["ore"], [], {"ore": 9})["status"], "infeasible")

    def test_unknown_probability_is_not_averaged(self):
        entry = {"name": "barrel", "amount": 1, "independent_probability": .9}
        self.assertEqual(amount(entry, "guaranteed"), 0)
        with self.assertRaises(TestFailure):
            amount(entry, "exact")
        self.assertEqual(amount({"name": "ore", "amount_min": 2, "amount_max": 5}, "guaranteed"), 2)

    def test_productive_cycle_does_not_prove_startup(self):
        rows = [recipe("loop", {"seed": 1}, inputs={"seed": 1})]
        self.assertEqual(solve_flow(rows, {"seed": 1}, [], [])["status"], "optimal")
        self.assertNotIn("seed", startup_reachability(rows, {}, []))
        self.assertIn("seed", startup_reachability(rows, {"seed": 1}, []))

    def test_station_rounding_and_spoilage_buffer(self):
        result = {"status": "optimal", "recipes": [
            dict(recipe("station", {"ore": -1, "pack": 1}, seconds=2), cycles_per_minute=31),
            dict(recipe("cool", {"hot": -1, "cold": 1}, seconds=0),
                 machine=None, energy_type="spoil", residence_seconds=40, cycles_per_minute=30)]}
        sized = size_factory(result)
        self.assertEqual(sized["process_machines"], 2)
        self.assertEqual(sized["spoilage_buffers"][0]["items_in_transit"], 20)

    def test_fluid_filters_exclude_wrong_machine(self):
        recipe_data = {"ingredients": [{"type": "fluid", "name": "acid", "amount": 1}], "results": []}
        self.assertFalse(fluid_ports_fit(recipe_data, {"fluid_boxes": [{"production_type": "input", "filter": "water"}]}))
        self.assertTrue(fluid_ports_fit(recipe_data, {"fluid_boxes": [{"production_type": "input", "filter": "acid"}]}))

    def test_shared_fluid_port_cannot_hold_two_fluids(self):
        data = {"ingredients": [{"type": "fluid", "name": "acid"}],
                "results": [{"type": "fluid", "name": "water", "amount": 1}]}
        port = {"production_type": "input-output"}
        self.assertFalse(fluid_ports_fit(data, {"fluid_boxes": [port]}))
        self.assertTrue(fluid_ports_fit(data, {"fluid_boxes": [port, port]}))

    def test_heat_source_contract_rejects_expression_drift(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "heat.lua"
            path.write_text("local NUM_BUCKETS = unknown -- changed\n")
            with self.assertRaises(TestFailure):
                read_heat_contract(path)


if __name__ == "__main__":
    unittest.main()
