#!/usr/bin/env python3
"""Plan continuous Factorio production from resolved recipes and declared boundaries."""
from __future__ import annotations

import argparse
from collections import defaultdict
from copy import deepcopy
import hashlib
import heapq
import json
import math
import re
from pathlib import Path
import shutil
import subprocess
import sys

import numpy as np
from scipy.optimize import linprog
from scipy.sparse import coo_matrix

import analyze_factorio_prereqs as prereqs
from audit_vulcanus_progression import pre_physics_technologies, research_cost

ROOT = Path(__file__).resolve().parents[1]
TestFailure = prereqs.TestFailure


def validate_config(config):
    if config.get("schema") != 1:
        raise TestFailure("planner configuration requires schema 1")
    if config.get("uncertain_outputs") not in ("exact", "guaranteed"):
        raise TestFailure("uncertain_outputs must be exact or guaranteed")
    rates = config.get("science_rates_per_minute", [])
    stages = config.get("stages", [])
    if not rates or not stages:
        raise TestFailure("planner configuration needs rates and stages")
    names = [stage["name"] for stage in stages]
    if len(set(names)) != len(names):
        raise TestFailure("stage names must be unique")
    quantities = list(rates)
    for stage in stages:
        if not stage.get("products"):
            raise TestFailure("each stage needs production targets")
        quantities.extend(stage["products"].values())
        construction = stage.get("construction_items", {})
        if any(isinstance(n, bool) or not isinstance(n, int) or n <= 0 for n in construction.values()):
            raise TestFailure("construction_items requires positive integer counts")
    if any(isinstance(value, bool) or not isinstance(value, (float, int))
           or not math.isfinite(value) or value <= 0 for value in quantities):
        raise TestFailure("production rates and target multipliers must be finite and positive")


def amount(entry, policy):
    """Use exact output or an explicitly requested guaranteed-output bound."""
    if not prereqs.deterministic_product(entry):
        if policy != "guaranteed":
            raise TestFailure(f"probabilistic output: {entry['name']}")
        return 0.0
    low, high = prereqs.product_amount_bounds(entry)
    if low == high or policy == "guaranteed":
        return float(low)
    raise TestFailure(f"ranged output: {entry['name']}")


def expected_catalog(catalog, names, output_amount=None):
    """Opt in to expected independent returns for named recipes only."""
    if output_amount is not None and (isinstance(output_amount, bool) or not isinstance(output_amount, int) or output_amount < 1):
        raise TestFailure("expected-output amount must be a positive integer")
    found = set()
    result = deepcopy(catalog)
    for row in result:
        if row['recipe'] not in names:
            continue
        found.add(row['recipe'])
        if row['native_productivity']:
            raise TestFailure('expected-output recipes must have zero productivity')
        for product in row['uncertain_outputs']:
            if ('amount' not in product or product.get('extra_count_fraction', 0)
                    or product.get('shared_probability', {'min': 0, 'max': 1}) != {'min': 0, 'max': 1}):
                raise TestFailure('expected output needs fixed amounts and independent probability')
            probability = product.get('independent_probability', product.get('probability', 1))
            # Guaranteed mode contributed zero for uncertain products.
            row['flows'][product['name']] += (product['amount'] if output_amount is None else output_amount) * probability
        row['expected_outputs'] = True
    if set(names) != found:
        raise TestFailure('expected recipes absent from the available catalog: ' + str(set(names) - found))
    return result


# Engine floors on a machine's summed effects, and the recipe flags that admit each effect
# with their prototype defaults.
EFFECT_FLOORS = {"consumption": -0.8, "speed": -0.8, "pollution": -0.8, "productivity": 0}
RECIPE_EFFECT_FLAGS = {"consumption": ("allow_consumption", True), "speed": ("allow_speed", True),
                       "pollution": ("allow_pollution", True), "productivity": ("allow_productivity", False)}


def machine_effects(data, machine, module, recipe=None):
    """Return a machine's summed effects and module count while it runs a recipe.

    The configured module fills every slot when the machine and recipe accept it. Effects
    the recipe does not admit are dropped, and each sum stops at the engine floor.
    """
    receiver = machine.get("effect_receiver", {})
    totals = defaultdict(float, receiver.get("base_effect", {}))
    admitted = {kind for kind, (flag, default) in RECIPE_EFFECT_FLAGS.items()
                if recipe is None or recipe.get(flag, default)}
    count = 0
    if module:
        spec = data["module"][module]
        effect = {kind: value for kind, value in spec["effect"].items() if value}
        category = spec["category"]
        if (machine.get("module_slots", 0) and receiver.get("uses_module_effects", True)
                and set(effect) <= set(machine.get("allowed_effects", []))
                and category in machine.get("allowed_module_categories", [category])
                and category in (recipe or {}).get("allowed_module_categories", [category])
                and set(effect) & admitted):
            count = machine["module_slots"]
            for kind, value in effect.items():
                totals[kind] += count * value
    unmodeled = set(totals) - set(EFFECT_FLOORS)
    if unmodeled:
        raise TestFailure(f"unmodeled effects on {machine['name']}: " + ", ".join(sorted(unmodeled)))
    return {kind: max(EFFECT_FLOORS[kind], value) for kind, value in totals.items() if kind in admitted}, count


def entity(data, name):
    for kind in ("assembling-machine", "furnace", "lab", "mining-drill", "heat-interface", "resource"):
        if name in data.get(kind, {}):
            return kind, data[kind][name]
    raise TestFailure(f"unknown planner executor: {name}")


def place_item(data, machine):
    if machine.get("placeable_by"):
        spec = machine["placeable_by"]
        if not isinstance(spec, dict) or spec.get("count", 1) != 1:
            raise TestFailure(f"unsupported placement contract: {machine['name']}")
        return spec["item"]
    products = prereqs.minable_results(machine)
    if len(products) == 1 and amount(products[0], "exact") == 1:
        return products[0]["name"]
    names = [name for kind in ("item", "item-with-entity-data")
             for name, item in data.get(kind, {}).items()
             if item.get("place_result") == machine["name"]]
    if len(names) != 1:
        raise TestFailure(f"ambiguous placement item: {machine['name']}")
    return names[0]


def read_heat_contract(path):
    source = path.read_text()
    result = {}
    for name in ("NUM_BUCKETS", "MAX_HEAT", "HEAT_DIVISOR"):
        match = re.search(r"local " + name + r" = ([0-9]+) +--", source)
        if not match:
            raise TestFailure(f"unsupported runtime heat constant: {name}")
        result[name] = int(match[1])
    match = re.search(r"if heat_delta < ([0-9]+) then heat_delta = ([0-9]+) end", source)
    if not match or match[1] != match[2]:
        raise TestFailure("unsupported runtime minimum heat increment")
    result["minimum_delta"] = int(match[1])
    result["source_sha256"] = hashlib.sha256(source.encode()).hexdigest()
    return result


def heat_output(data, machine, seconds, contract):
    if not machine["name"].endswith("-pneumatic") or machine["type"] in ("pump", "inserter"):
        return 0
    if machine["name"] == "nullius-boxer-pneumatic":
        return 0
    if contract is None:
        raise TestFailure(f"pneumatic executor {machine['name']} requires a heat_controller")
    box = machine["collision_box"]
    half = max(abs(box[0][0]), abs(box[0][1]))
    size = "small" if half <= .8 else "medium" if half <= 1.4 else "medium2" if half <= 1.9 else "large"
    buffer = data["heat-interface"]["nullius-pneumatic-heat-" + size]["heat_buffer"]
    specific = prereqs.parse_energy(buffer["specific_heat"], "J")
    watts = prereqs.parse_energy(machine["energy_usage"], "W")
    delta = max(watts / 60 / contract["HEAT_DIVISOR"], contract["minimum_delta"])
    generated_watts = delta * specific * 60 / contract["NUM_BUCKETS"]
    transfer = prereqs.parse_energy(buffer["max_transfer"], "W")
    return min(generated_watts, transfer) * seconds / 1e6


def energy_fuel(data, boundary, machine, joules):
    """Return the flows of the fuel a machine burns for joules of work, the fluid fuel
    amount, and the burner fuel amounts by item.

    Electric machines draw on the declared grid. Fluid-burning machines burn the
    declared fluid fuel. Burners burn the declared burner fuel and, with a burnt
    slot, return one burnt result per item burned. Heat is the caller's flow.
    """
    source = machine.get("energy_source", {})
    kind = source.get("type")
    if kind == "void":
        return {}, 0, {}
    if kind == "electric":
        if not boundary.get("electric_grid"):
            raise TestFailure(f"electric executor {machine['name']} requires an explicit supplied electric_grid")
        return {}, 0, {}
    if kind == "fluid":
        name = boundary.get("fuel")
        if not name or not source.get("burns_fluid") or source.get("fluid_box", {}).get("filter", name) != name:
            raise TestFailure(f"unsupported fluid fuel contract: {machine['name']}")
        fuel = joules / source.get("effectivity", 1) / prereqs.parse_energy(data["fluid"][name]["fuel_value"], "J")
        return {name: -fuel}, fuel, {}
    if kind == "burner":
        name = boundary.get("burner_fuel")
        if not name:
            raise TestFailure(f"burner executor {machine['name']} requires a declared burner_fuel")
        item = data["item"][name]
        if not set(item.get("fuel_categories") or ["chemical"]) & set(source.get("fuel_categories") or ["chemical"]):
            raise TestFailure(f"burner executor {machine['name']} cannot burn {name}")
        fuel = joules / source.get("effectivity", 1) / prereqs.parse_energy(item["fuel_value"], "J")
        flows = {name: -fuel}
        if source.get("burnt_inventory_size") and item.get("burnt_result"):
            flows[item["burnt_result"]] = fuel
        return flows, 0, {name: fuel}
    raise TestFailure(f"unsupported energy source {kind}: {machine['name']}")


def available_technologies(data, boundary):
    """Return research that does not require a declared unavailable science pack."""
    technologies = set(boundary["technologies"])
    if boundary.get("allow_all_pre_physics"):
        technologies = pre_physics_technologies(data["technology"])
    else:
        technologies = prereqs.technology_closure(data["technology"], technologies)
    unavailable = set(boundary.get("unavailable_science", []))
    science = {ingredient[0] for technology in data["technology"].values()
               for ingredient in technology.get("unit", {}).get("ingredients", [])}
    if unavailable - science:
        raise TestFailure("unknown unavailable science: " + ", ".join(sorted(unavailable - science)))
    blocked = {name for name, technology in data["technology"].items()
               if not name.startswith("nullius-checkpoint-") and any(ingredient[0] in unavailable
                      for ingredient in technology.get("unit", {}).get("ingredients", []))}
    while True:
        descendants = {name for name, technology in data["technology"].items()
                       if set(technology.get("prerequisites", [])) & blocked}
        if descendants <= blocked:
            break
        blocked.update(descendants)
    if set(boundary["technologies"]) & blocked:
        raise TestFailure("requested research requires unavailable science: " +
                          ", ".join(sorted(set(boundary["technologies"]) & blocked)))
    return technologies - blocked


def extractor_machines(data, boundary):
    """Yield each product's candidate drills; the flow solve chooses among them."""
    for product, spec in boundary["extractors"].items():
        names = spec["machines"]
        if not names or len(set(names)) != len(names):
            raise TestFailure(f"extractor {product} needs distinct candidate machines")
        for name in names:
            _, machine = entity(data, name)
            if not prereqs.allowed_on_surface(machine, boundary["surface"]):
                raise TestFailure(f"extractor surface restriction: {name}")
            yield product, spec, machine


def recipe_catalog(data, boundary):
    """Compile the cold planning path; never add hand-crafting executors."""
    excluded_names = set(boundary.get("excluded_recipes", []))
    unknown = excluded_names - data["recipe"].keys()
    if unknown:
        raise TestFailure("unknown excluded recipes: " + ", ".join(sorted(unknown)))
    technologies = available_technologies(data, boundary)
    unlocked = {effect["recipe"] for name in technologies
                for effect in data["technology"][name].get("effects", [])
                if effect.get("type") == "unlock-recipe"}
    catalog = []
    excluded = defaultdict(list)
    machines = []
    for name in boundary["machines"]:
        kind, machine = entity(data, name)
        if not prereqs.allowed_on_surface(machine, boundary["surface"]):
            raise TestFailure(f"executor surface restriction: {name}")
        machines.append((kind, machine))
    heat_contract = boundary["heat_contract"]
    module = boundary.get("module")
    if module and module not in data.get("module", {}):
        raise TestFailure(f"unknown module: {module}")
    for name, recipe in sorted(data["recipe"].items()):
        if name in excluded_names:
            excluded["configured"].append(name)
            continue
        categories = set(prereqs.recipe_categories(recipe)) - set(boundary["forbid_categories"]) - prereqs.IGNORED_RECIPE_CATEGORIES
        if recipe.get("hidden") or not categories:
            continue
        if not recipe.get("enabled", True) and name not in unlocked:
            continue
        if not prereqs.allowed_on_surface(recipe, boundary["surface"]):
            excluded["surface"].append(name)
            continue
        if any(any(key in ingredient for key in ("temperature", "minimum_temperature", "maximum_temperature"))
               for ingredient in recipe.get("ingredients", [])):
            excluded["unsupported_fluid_temperature"].append(name)
            continue
        candidates = [(kind, machine) for kind, machine in machines
                      if categories.intersection(machine.get("crafting_categories", []))
                      and prereqs.fluid_ports_fit(recipe, machine)]
        if not candidates:
            excluded["executor"].append(name)
            continue
        for kind, machine in candidates:
            category = sorted(categories.intersection(machine["crafting_categories"]))[0]
            source = machine.get("energy_source", {})
            source_type = source.get("type")
            if source_type == "heat" and heat_contract is None:
                raise TestFailure(f"heat executor {machine['name']} requires a heat_controller")
            effects, modules = machine_effects(data, machine, module, recipe)
            speed = machine["crafting_speed"] * (1 + effects.get("speed", 0))
            seconds = recipe.get("energy_required", 0.5) / speed
            watts = prereqs.parse_energy(machine.get("energy_usage", "0W"), "W")
            joules = seconds * watts * (1 + effects.get("consumption", 0))
            productivity = min(effects.get("productivity", 0), recipe.get("maximum_productivity", 3))
            flows = defaultdict(float)
            inputs = {}
            for ingredient in recipe.get("ingredients", []):
                quantity = amount(ingredient, "exact")
                flows[ingredient["name"]] -= quantity
                inputs[ingredient["name"]] = quantity
            uncertain = []
            for product in prereqs.recipe_results(recipe):
                quantity = amount(product, boundary["uncertain_outputs"])
                low, high = prereqs.product_amount_bounds(product)
                if not prereqs.deterministic_product(product) or low != high:
                    uncertain.append(product)
                bonus = max(0, quantity - product.get("ignored_by_productivity", 0)) * productivity
                flows[product["name"]] += quantity + bonus
            fuel, burner_fuel = 0, {}
            if source_type != "heat":
                fuel_flows, fuel, burner_fuel = energy_fuel(data, boundary, machine, joules)
                for fuel_name, quantity in fuel_flows.items():
                    flows[fuel_name] += quantity
                    if quantity < 0:
                        inputs[fuel_name] = inputs.get(fuel_name, 0) - quantity
            drain = prereqs.parse_energy(source.get("drain", "0W"), "W")
            if drain and source_type != "electric":
                raise TestFailure(f"idle drain needs installed-count model: {machine['name']}")
            generated_heat = heat_output(data, machine, seconds, heat_contract)
            if generated_heat:
                flows["@heat:" + str(heat_contract["MAX_HEAT"])] += generated_heat
            if source_type == "heat":
                flows["@heat:" + str(source["min_working_temperature"])] -= joules / 1e6
            catalog.append({"recipe": name, "machine": machine["name"], "item": place_item(data, machine),
                            "module": module if modules else None, "modules": modules, "category": category, "seconds": seconds, "flows": dict(flows), "inputs": inputs,
                            "validation_ingredients": recipe.get("ingredients", []),
                            "validation_outputs": prereqs.recipe_results(recipe),
                            "joules": joules, "energy_type": source_type, "electric_priority": source.get("usage_priority"), "fuel": fuel,
                            "burner_fuel": burner_fuel, "drain_watts": drain,
                            "heat_minimum": source.get("min_working_temperature") if source_type == "heat" else None,
                            "generated_heat_mj": generated_heat, "native_productivity": productivity, "uncertain_outputs": uncertain,
                            "unlock_technologies": [] if recipe.get("enabled", True) else sorted(t for t in technologies if any(
                                e.get("type") == "unlock-recipe" and e["recipe"] == name
                                for e in data["technology"][t].get("effects", [])))})
    for product, spec, machine in extractor_machines(data, boundary):
        resource = data["resource"][spec["resource"]]
        if resource.get("category", "basic-solid") not in machine["resource_categories"]:
            raise TestFailure(f"extractor cannot mine {spec['resource']}")
        yield_factor = spec["yield_fraction"]
        if resource.get("infinite") and yield_factor < resource["minimum"] / resource["normal"]:
            raise TestFailure("declared extraction yield is below the prototype minimum")
        effects, modules = machine_effects(data, machine, module)
        seconds = resource["minable"]["mining_time"] / (machine["mining_speed"] * (1 + effects.get("speed", 0)))
        joules = seconds * prereqs.parse_energy(machine["energy_usage"], "W") * (1 + effects.get("consumption", 0))
        yield_factor *= 1 + effects.get("productivity", 0)
        source = machine["energy_source"]
        if source["type"] == "heat":
            raise TestFailure("unsupported extractor energy source")
        fuel_flows, fuel, burner_fuel = energy_fuel(data, boundary, machine, joules)
        if resource["minable"].get("required_fluid"):
            raise TestFailure("extractor mining fluid needs an explicit input model")
        natural = "@resource:" + spec["resource"]
        inputs = {natural: 1, **{name: -quantity for name, quantity in fuel_flows.items() if quantity < 0}}
        flows = {natural: -1, **fuel_flows}
        products = prereqs.minable_results(resource)
        if product not in {output["name"] for output in products if prereqs.possible_product(output)}:
            raise TestFailure(f"resource does not yield {product}")
        for output in products:
            name = output["name"]
            flows[name] = flows.get(name, 0) + amount(output, "exact") * yield_factor
        generated_heat = heat_output(data, machine, seconds, heat_contract)
        if generated_heat:
            flows["@heat:" + str(heat_contract["MAX_HEAT"])] = generated_heat
        catalog.append({"recipe": "<mine:" + spec["resource"] + ">", "machine": machine["name"],
                        "item": place_item(data, machine), "module": module if modules else None, "modules": modules,
                        "seconds": seconds, "flows": flows,
                        "inputs": inputs, "joules": joules, "energy_type": source["type"], "electric_priority": source.get("usage_priority"), "fuel": fuel,
                        "burner_fuel": burner_fuel,
                        "drain_watts": prereqs.parse_energy(source.get("drain", "0W"), "W"),
                        "generated_heat_mj": generated_heat, "native_productivity": 0,
                        "uncertain_outputs": [], "unlock_technologies": []})
    heat_names = {name for recipe in catalog for name in recipe["flows"] if name.startswith("@heat:")}
    supply = heat_contract and "@heat:" + str(heat_contract["MAX_HEAT"])
    for name in sorted(heat_names):
        if name != supply and float(name.split(":")[1]) < heat_contract["MAX_HEAT"]:
            catalog.append({"recipe": "<heat-delivery:" + name + ">", "machine": None, "item": None,
                            "seconds": 0, "flows": {supply: -1, name: 1}, "inputs": {},
                            "joules": 0, "energy_type": "heat-transfer", "fuel": 0, "burner_fuel": {},
                            "native_productivity": 0, "uncertain_outputs": [], "unlock_technologies": []})
    for name, item in data.get("item", {}).items():
        if item.get("spoil_result"):
            catalog.append({"recipe": "<spoil:" + name + ">", "machine": None, "item": None,
                            "seconds": 0, "residence_seconds": item["spoil_ticks"] / 60,
                            "flows": {name: -1, item["spoil_result"]: 1}, "inputs": {name: 1},
                            "joules": 0, "energy_type": "spoil", "fuel": 0, "burner_fuel": {},
                            "native_productivity": 0, "uncertain_outputs": [], "unlock_technologies": []})
    return catalog, dict(excluded), technologies


def solve_flow(catalog, demands, raw, discard, caps=None):
    """Minimize active machine time with coupled material and fuel conservation."""
    products = sorted(set(demands) | set(raw) | {p for recipe in catalog for p in recipe["flows"]})
    indexes = {name: index for index, name in enumerate(products)}
    columns = [("recipe", row) for row in catalog]
    columns += [("raw", name) for name in sorted(raw)]
    columns += [("discard", name) for name in sorted(set(discard) & set(products))]
    rows, cols, values, costs, bounds = [], [], [], [], []
    for column, (kind, entry) in enumerate(columns):
        if kind == "recipe":
            flows = entry["flows"]
            costs.append(entry["seconds"] + 1e-6)
            bounds.append((0, None))
        elif kind == "raw":
            flows = {entry: 1}
            costs.append(1e-7)
            bounds.append((0, (caps or {}).get(entry)))
        else:
            flows = {entry: -1}
            costs.append(1e-7)
            bounds.append((0, None))
        for name, quantity in flows.items():
            if quantity:
                rows.append(indexes[name]); cols.append(column); values.append(quantity)
    matrix = coo_matrix((values, (rows, cols)), shape=(len(products), len(columns))).tocsc()
    rhs = np.array([demands.get(name, 0) for name in products])
    result = linprog(costs, A_eq=matrix, b_eq=rhs, bounds=bounds, method="highs")
    if not result.success:
        if result.status == 2:
            return {"status": "infeasible", "solver": result.message}
        raise TestFailure(f"planner solver failed: {result.message}")
    residual = matrix @ result.x - rhs
    if np.max(np.abs(residual), initial=0) > 1e-5:
        raise TestFailure(f"material conservation residual: {np.max(np.abs(residual))}")
    recipes, supplies, waste = [], {}, {}
    for (kind, entry), count in zip(columns, result.x):
        if count <= 1e-8:
            continue
        if kind == "recipe":
            recipes.append(dict(entry, cycles_per_minute=float(count)))
        elif kind == "raw":
            supplies[entry] = float(count)
        else:
            waste[entry] = float(count)
    return {"status": "optimal", "recipes": recipes, "raw_per_minute": supplies,
            "discard_per_minute": waste, "conservation_max_error": float(np.max(np.abs(residual), initial=0)),
            "objective_machine_seconds_per_minute": float(result.fun)}


def size_factory(solution):
    if solution["status"] != "optimal":
        return {}
    machines = defaultdict(lambda: {"count": 0, "active_equivalents": 0, "recipes": [], "electric_mw": 0, "electric_installed_mw": 0})
    heat = defaultdict(float)
    electric_by_priority = defaultdict(float)
    gas = 0
    burner_fuel = defaultdict(float)
    electric_active = electric_drain = 0
    items = defaultdict(int)
    uncertain = []
    expected = []
    spoilage = []
    for row in solution["recipes"]:
        if row["machine"] is None:
            if row["energy_type"] != "spoil":
                continue
            spoilage.append({"recipe": row["recipe"], "items_in_transit": row["cycles_per_minute"] * row["residence_seconds"] / 60})
            continue
        active = row["cycles_per_minute"] * row["seconds"] / 60
        count = math.ceil(active - 1e-9)
        machine = machines[row["machine"]]
        machine["count"] += count
        machine["active_equivalents"] += active
        machine["recipes"].append({"name": row["recipe"], "count": count,
                                   "cycles_per_minute": row["cycles_per_minute"]})
        items[row["item"]] += count
        if row["modules"]:
            items[row["module"]] += count * row["modules"]
        gas += row["fuel"] * row["cycles_per_minute"]
        for name, quantity in row["burner_fuel"].items():
            burner_fuel[name] += quantity * row["cycles_per_minute"]
        if row["energy_type"] == "electric":
            active_mw = row["joules"] * row["cycles_per_minute"] / 60 / 1e6
            drain_mw = count * row.get("drain_watts", 0) / 1e6
            electric_by_priority[row.get("electric_priority", "unspecified")] += active_mw + drain_mw
            electric_active += active_mw
            electric_drain += drain_mw
            machine["electric_mw"] += active_mw + drain_mw
            machine["electric_installed_mw"] += count * row["joules"] / row["seconds"] / 1e6 + drain_mw
        if row["energy_type"] == "heat":
            heat[str(row["heat_minimum"])] += row["joules"] * row["cycles_per_minute"] / 60 / 1e6
        if row["uncertain_outputs"]:
            (expected if row.get("expected_outputs") else uncertain).append(row["recipe"])
    return {"process_machines": sum(m["count"] for m in machines.values()),
            "machines": dict(machines), "placement_items": dict(items), "fuel_per_minute": gas,
            "burner_fuel_per_minute": dict(burner_fuel),
            "electric_active_mw": electric_active, "electric_drain_mw": electric_drain,
            "electric_grid_mw": electric_active + electric_drain,
            "electric_mw_by_priority": dict(electric_by_priority),
            "electric_installed_mw": sum(m["electric_installed_mw"] for m in machines.values()),
            "heat_demand_mw_by_minimum_temperature": dict(heat),
            "guaranteed_output_recipes": sorted(set(uncertain)), "expected_output_recipes": sorted(set(expected)), "spoilage_buffers": spoilage}


def startup_reachability(catalog, stock, raw):
    """Check material startup separately from steady-state circulation."""
    reachable = {name for name, count in stock.items() if count > 0} | set(raw)
    while True:
        expanded = reachable | {name for row in catalog if set(row["inputs"]) <= reachable
                                for name, quantity in row["flows"].items() if quantity > 0}
        if expanded == reachable:
            return reachable
        reachable = expanded


def blocked_inputs(catalog, targets, reachable):
    producers = defaultdict(list)
    for recipe in catalog:
        for name, quantity in recipe["flows"].items():
            if quantity > 0:
                producers[name].append(recipe)
    pending = list(set(targets) - reachable)
    seen = set()
    result = []
    while pending:
        name = pending.pop()
        if name in seen:
            continue
        seen.add(name)
        if not producers[name]:
            result.append({"product": name, "recipe": None})
        for recipe in producers[name]:
            missing = sorted(set(recipe["inputs"]) - reachable)
            result.append({"product": name, "recipe": recipe["recipe"], "missing": missing})
            pending.extend(missing)
    return result


def boundary_from_config(data, config, stage):
    args = prereqs.parse_arguments(["@" + str(ROOT / stage["contract"])])
    machines = {entity for _, entity in args.executor}
    machines.update(stage.get("extra_machines", []))
    # Explicit machine catalog; every hand category must have a real executor.
    return {"technologies": stage.get("technologies", args.technology),
            "allow_all_pre_physics": stage.get("allow_all_pre_physics", False),
            "unavailable_science": stage.get("unavailable_science", config.get("unavailable_science", [])),
            "surface": prereqs.resolve_surface(data, stage.get("surface", dict(args.surface_property))),
            "fuel": config.get("fuel"), "burner_fuel": config.get("burner_fuel"), "module": config.get("module_fill"),
            "machines": sorted(stage.get("machines", machines)),
            "electric_grid": config.get("electric_grid", False),
            "forbid_categories": args.forbid_category,
            "excluded_recipes": stage.get("excluded_recipes", []),
            "uncertain_outputs": config["uncertain_outputs"],
            "expected_recipes": config.get("expected_recipes", []),
            "heat_contract": read_heat_contract(ROOT / config["heat_controller"]) if "heat_controller" in config else None,
            "extractors": config["extractors"]}


def research_supply_hours(packs, supplies):
    """Supply bound only when every required science has a declared rate."""
    if any(count > 0 and supplies.get(name, 0) <= 0 for name, count in packs.items()):
        return None
    return max((count / supplies[name] / 60 for name, count in packs.items() if count > 0), default=0)


def require_lab_inputs(lab_name, lab, packs):
    missing = sorted(set(packs) - set(lab["inputs"]))
    if missing:
        raise TestFailure(f"{lab_name} cannot accept research packs: " + ", ".join(missing))


def lab_effects(data, lab_name, module):
    """Return a lab's effects and module count; research productivity is not modeled."""
    effects, modules = machine_effects(data, data["lab"][lab_name], module)
    if effects.get("productivity"):
        raise TestFailure(f"research productivity is not modeled: {lab_name}")
    return effects, modules


def research_schedule(data, cost, supplies, lab_name, module):
    lab = data["lab"][lab_name]
    speed = lab["researching_speed"] * (1 + lab_effects(data, lab_name, module)[0].get("speed", 0))
    pending = {r["name"]: r for r in cost["technologies"]}
    remaining = {}
    children = defaultdict(list)
    ready = []
    max_labs = 0
    for name, row in pending.items():
        technology = data["technology"][name]
        parents = [parent for parent in technology.get("prerequisites", []) if parent in pending]
        remaining[name] = len(parents)
        for parent in parents:
            children[parent].append(name)
        if not parents:
            ready.append(name)
        unit = technology.get("unit", {})
        ingredients = [(p, q) for p, q in unit.get("ingredients", []) if p in row["packs"]]
        if ingredients:
            if any(supplies.get(p, 0) <= 0 for p, _ in ingredients):
                return {"status": "missing_science_supply", "technology": name}
            require_lab_inputs(lab_name, lab, row["packs"])
            units_per_second = min(supplies[p] / 60 / q for p, q in ingredients)
            max_labs = max(max_labs, math.ceil(unit["time"] * units_per_second / speed - 1e-9))
    stocks = defaultdict(float)
    elapsed = 0
    schedule = []
    heapq.heapify(ready)
    while ready:
        name = heapq.heappop(ready)
        row = pending.pop(name)
        packs = row["packs"]
        duration = 0
        if packs:
            duration = max(row["lab_seconds_at_speed_one"] / (max_labs * speed),
                           max(max(0, amount - stocks[p]) / (supplies[p] / 60) for p, amount in packs.items()))
        for p, rate in supplies.items():
            stocks[p] += duration * rate / 60 - packs.get(p, 0)
        elapsed += duration
        schedule.append({"technology": name, "finish_seconds": elapsed})
        for child in children[name]:
            remaining[child] -= 1
            if remaining[child] == 0:
                heapq.heappush(ready, child)
    if pending:
        raise TestFailure("cyclic research prerequisites")
    return {"status": "scheduled", "lab": lab_name, "lab_count": max_labs,
            "hours": elapsed / 3600, "schedule": schedule,
            "interpretation": "Configured science lines and labs are online at time zero. Script checkpoints and research triggers are assumed satisfied when reached. No human construction time is inferred."}


def analyze_stage(data, config, stage):
    boundary = boundary_from_config(data, config, stage)
    catalog, excluded, technologies = recipe_catalog(data, boundary)
    if boundary["expected_recipes"]:
        if boundary["uncertain_outputs"] != "guaranteed":
            raise TestFailure("expected recipes require guaranteed output policy")
        catalog = expected_catalog(catalog, boundary["expected_recipes"])
    raw = list(stage.get("raw", config["raw"]))
    raw += ["@resource:" + spec["resource"] for spec in boundary["extractors"].values()]
    reachable = startup_reachability(catalog, config["prime_stock"], raw)
    research = research_cost(data, stage.get("research_roots", boundary["technologies"]), config["entrance_technologies"])
    if research["unquantified"]:
        raise TestFailure(f"unquantified research: {research['unquantified']}")
    result = {"name": stage["name"], "boundary": boundary, "research": research,
              "executor_cycles": stage.get("executor_cycles", {}),
              "executor_transfers": stage.get("executor_transfers", []),
              "allowed_technologies": sorted(technologies), "eligible_recipe_executors": len(catalog), "excluded": excluded,
              "unreachable_targets": sorted(set(stage["products"]) - reachable),
              "blocked_inputs": blocked_inputs(catalog, stage["products"], reachable), "plans": []}
    result["blocked_leaves"] = sorted({row["product"] for row in result["blocked_inputs"] if row["recipe"] is None})
    discard = list(config["solid_discard"])
    if set(discard) - set(data.get("item", {})):
        raise TestFailure("solid_discard must name resolved solid items")
    if boundary["heat_contract"]:
        discard += ["@heat:" + str(boundary["heat_contract"]["MAX_HEAT"])]
    # Exclude seedless material loops before the flow solve.
    catalog = [row for row in catalog if set(row["inputs"]) <= reachable]
    # Fluid waste requires an actual void recipe and compatible executor.
    for rate in config["science_rates_per_minute"]:
        demands = {name: rate * amount for name, amount in stage["products"].items()}
        research_roots = set(stage.get("research_roots", boundary["technologies"]))
        while True:
            research = research_cost(data, list(research_roots), config["entrance_technologies"])
            schedule = research_schedule(data, research, demands, config["lab"], boundary["module"])
            solve_catalog = list(catalog)
            solve_demands = dict(demands)
            if schedule["status"] == "scheduled" and schedule["lab_count"]:
                lab = data["lab"][config["lab"]]
                count = schedule["lab_count"]
                effects, modules = lab_effects(data, config["lab"], boundary["module"])
                joules = prereqs.parse_energy(lab["energy_usage"], "W") * 60 * count * (1 + effects.get("consumption", 0))
                source = lab["energy_source"]
                if source["type"] == "heat":
                    raise TestFailure("lab requires a declared electric grid or fuel")
                fuel_flows, fuel, burner_fuel = energy_fuel(data, boundary, lab, joules)
                solve_catalog.append({"recipe": "<research-power>", "machine": config["lab"],
                    "item": place_item(data, lab), "module": boundary["module"] if modules else None, "modules": modules,
                    "seconds": 60 * count, "flows": {"@research-power": 1, **fuel_flows},
                    "inputs": {}, "joules": joules, "energy_type": source["type"], "electric_priority": source.get("usage_priority"), "fuel": fuel,
                    "burner_fuel": burner_fuel,
                    "drain_watts": prereqs.parse_energy(source.get("drain", "0W"), "W"),
                    "native_productivity": 0, "uncertain_outputs": [], "unlock_technologies": []})
                solve_demands["@research-power"] = 1
            solution = solve_flow(solve_catalog, solve_demands, raw, discard)
            if solution["status"] == "infeasible":
                relaxed = solve_flow(solve_catalog, solve_demands, raw, list(data.get("item", {})) + discard)
                solution["relaxed_solid_disposal"] = {"status": relaxed["status"], "discard_per_minute": relaxed.get("discard_per_minute")}
            plan = {"rate_per_minute": rate, "demands_per_minute": demands,
                    "flow": solution, "factory": size_factory(solution), "research_schedule": schedule}
            if solution["status"] == "optimal":
                machine_items = plan["factory"]["placement_items"]
                build = {name: max(0, count - config["wreck_machines"].get(name, 0))
                         for name, count in machine_items.items()}
                for name, count in stage.get("construction_items", {}).items():
                    build[name] = build.get(name, 0) + count
                build = {name: count for name, count in build.items() if count}
                construction = solve_flow(catalog, build, raw, discard)
                plan["construction"] = {"items": build, "flow": construction,
                                        "blocked_inputs": blocked_inputs(catalog, build, reachable),
                                        "interpretation": "Continuous construction-flow lower bound. Flow amounts are batch totals, not rates. Fractional crafts and productivity credits are not a finite build schedule."}
                used_technologies = set(research_roots)
                for recipe in solution["recipes"] + construction.get("recipes", []):
                    if recipe["unlock_technologies"]:
                        choices = [prereqs.technology_closure(data["technology"], {t}) for t in recipe["unlock_technologies"]]
                        used_technologies.update(min(choices, key=lambda s: (len(s), sorted(s))))
                plan["research"] = research_cost(data, list(used_technologies), config["entrance_technologies"])
                packs = plan["research"]["packs"]
                plan["base_research_supply_hours"] = research_supply_hours(packs, demands)
                plan["startup_unreachable_recipe_inputs"] = sorted({p for r in solution["recipes"] for p in r["inputs"] if p not in reachable})
            if solution["status"] != "optimal" or used_technologies <= research_roots:
                break
            research_roots.update(used_technologies)
        result["plans"].append(plan)
    return result


def overview(report):
    return [{"name": stage["name"], "unreachable_targets": stage["unreachable_targets"],
             "plans": [{"rate": plan["rate_per_minute"], "status": plan["flow"]["status"],
                        "machines": plan["factory"].get("process_machines"),
                        "fuel_per_minute": plan["factory"].get("fuel_per_minute"),
                        "burner_fuel_per_minute": plan["factory"].get("burner_fuel_per_minute"),
                        "spoiled_per_minute": {row["recipe"][len("<spoil:"):-1]: row["cycles_per_minute"]
                                               for row in plan["flow"].get("recipes", []) if row["energy_type"] == "spoil"},
                        "discard_per_minute": plan["flow"].get("discard_per_minute"),
                        "electric_grid_mw": plan["factory"].get("electric_grid_mw"),
                        "heat_mw": plan["factory"].get("heat_demand_mw_by_minimum_temperature"),
                        "raw_per_minute": plan["flow"].get("raw_per_minute"),
                        "research_hours": plan.get("base_research_supply_hours"),
                        "scheduled_research_hours": plan.get("research_schedule", {}).get("hours"),
                        "labs": plan.get("research_schedule", {}).get("lab_count"),
                        "construction_status": plan.get("construction", {}).get("flow", {}).get("status")}
                       for plan in stage["plans"]]} for stage in report["stages"]]


def compare_argon(data, spec):
    allowed = pre_physics_technologies(data["technology"])
    rows = prereqs.describe_recipes(data, spec["recipes"])
    for row in rows:
        row["available_before_physics"] = row["enabled"] or bool(set(row["unlock_technologies"]) & allowed)
        row["surface_availability"] = {str(t): prereqs.allowed_on_surface(data["recipe"][row["name"]],
            prereqs.resolve_surface(data, {"nullius-ambient-temperature": t}))
            for t in spec["surface_temperatures"]}
    return rows


def write_executor_fixture(report, stage_name, path):
    from generate_factorio_scenario_manifest import lua
    if report.get("provenance", {}).get("prototype_overlay_sha256"):
        raise TestFailure("hypothetical prototypes cannot be exported as a shipping executor fixture")
    stage = next(s for s in report["stages"] if s["name"] == stage_name)
    plan = stage["plans"][0]
    if plan["flow"]["status"] != "optimal":
        raise TestFailure("executor fixture requires a feasible flow")
    rows = []
    for row in plan["flow"]["recipes"]:
        if not row["machine"] or row["recipe"].startswith("<"):
            continue
        # The native fixture fills fluid fuel boxes only.
        if row["burner_fuel"]:
            raise TestFailure(f"executor fixtures cannot fuel the burner {row['machine']}")
        if row["modules"]:
            raise TestFailure(f"executor fixtures cannot install modules in {row['machine']}")
        default_cycles = max(1, math.ceil(1 / row["native_productivity"] - 1e-9)) if row["native_productivity"] else 3
        rows.append({"recipe": row["recipe"], "machine": row["machine"], "cycles": stage.get("executor_cycles", {}).get(row["recipe"], default_cycles),
                     "seconds_per_cycle": row["seconds"], "ingredients": row["validation_ingredients"],
                     "outputs": row["validation_outputs"], "fuel_per_cycle": row["fuel"],
                     "electric": row["energy_type"] == "electric",
                     "heat": row["energy_type"] == "heat", "productivity": row["native_productivity"]})
    fixture = {"schema": 1, "fuel": stage["boundary"]["fuel"], "executors": rows,
               "transfers": stage.get("executor_transfers", []),
               "surface_temperature": stage["boundary"]["surface"]["nullius-ambient-temperature"],
               "surface_properties": stage["boundary"]["surface"],
               "electric_grid_watts_per_executor": 1000000000 if stage["boundary"].get("electric_grid") else 0,
               "boundary_technologies": stage["allowed_technologies"],
               "deadline": math.ceil(max(r["seconds_per_cycle"] * r["cycles"] for r in rows) * 60) + 3600}
    from run_factorio_tests import MAX_UNTIL_TICK
    if fixture["deadline"] + 30 > MAX_UNTIL_TICK:
        raise TestFailure(f"executor fixture deadline {fixture['deadline']} exceeds {MAX_UNTIL_TICK} ticks")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("-- Generated by tools/plan_factorio_factory.py.\nreturn " + lua(fixture) + "\n")
    metadata = path.parent / "test.json"
    if metadata.is_file():
        settings = json.loads(metadata.read_text())
        settings["until_tick"] = fixture["deadline"] + 30
        metadata.write_text(json.dumps(settings) + "\n")


def compact(report):
    return {"schema": 1, "provenance": report["provenance"], "assumptions": report["assumptions"],
            "argon_comparison": report["argon_comparison"],
            "stages": [{"name": stage["name"], "unreachable_targets": stage["unreachable_targets"],
                "plans": [{"rate_per_minute": plan["rate_per_minute"], "status": plan["flow"]["status"],
                    "factory": plan["factory"], "raw_per_minute": plan["flow"].get("raw_per_minute"),
                    "discard_per_minute": plan["flow"].get("discard_per_minute"),
                    "base_research_supply_hours": plan.get("base_research_supply_hours"),
                    "construction_status": plan.get("construction", {}).get("flow", {}).get("status"),
                    "construction_blocked_inputs": plan.get("construction", {}).get("blocked_inputs"),
                    "research_schedule": {k: v for k, v in plan.get("research_schedule", {}).items() if k != "schedule"},
                    "startup_unreachable_recipe_inputs": plan.get("startup_unreachable_recipe_inputs")}
                    for plan in stage["plans"]]} for stage in report["stages"]]}


def material_consumption(plan, product):
    """Gross recipe input, including circulating material, at the solved rate."""
    return sum(row["inputs"].get(product, 0) * row["cycles_per_minute"]
               for row in plan["flow"].get("recipes", []))


def analyze_science_scale(data, report, spec, entrance):
    """Research budgets and gross pack inputs; no construction-time estimate."""
    budgets = {name: research_cost(data, roots, entrance)
               for name, roots in spec["research_roots"].items()}
    for stage in report["stages"]:
        for plan in stage["plans"]:
            if stage["name"] in spec["factory_stages"] and plan["flow"]["status"] == "optimal":
                budgets[f"{stage['name']}@{plan['rate_per_minute']:g}"] = plan["research"]
    rows = []
    for name, budget in budgets.items():
        if budget["unquantified"]:
            raise TestFailure("science analysis requires exact research costs")
        packs = {}
        for pack in spec["packs"]:
            count = budget["packs"].get(pack, 0)
            drivers = sorted(({"technology": t["name"], "packs": t["packs"].get(pack, 0)}
                              for t in budget["technologies"] if t["packs"].get(pack, 0)),
                             key=lambda t: (-t["packs"], t["technology"]))
            packs[pack] = {"total": count,
                "supply_hours": {str(rate): count / rate / 60 for rate in spec["rates"]},
                "required_rate_per_minute": {str(hours): count / hours / 60 for hours in spec["hours"]},
                "top_technologies": drivers[:10]}
        rows.append({"boundary": name, "all_packs": budget["packs"], "packs": packs,
                     "technology_count": budget["technology_count"]})
    lines = []
    for stage in report["stages"]:
        for plan in stage["plans"]:
            if plan["flow"]["status"] != "optimal":
                continue
            for pack in spec["packs"]:
                producers = []
                products = {pack, pack.replace("nullius-", "nullius-box-", 1)}
                for recipe in plan["flow"]["recipes"]:
                    outputs = {p: recipe["flows"].get(p, 0) + recipe["inputs"].get(p, 0) for p in products}
                    outputs = {p: q for p, q in outputs.items() if q > 0}
                    if not outputs:
                        continue
                    product, output = next(iter(sorted(outputs.items())))
                    cycles = recipe["cycles_per_minute"]
                    producers.append({"recipe": recipe["recipe"], "machine": recipe["machine"],
                        "count": math.ceil(cycles * recipe["seconds"] / 60 - 1e-9),
                        "product": product, "output_per_minute": output * cycles,
                        "inputs_per_minute": {p: q * cycles for p, q in recipe["inputs"].items()}})
                if producers:
                    lines.append({"stage": stage["name"], "rate": plan["rate_per_minute"], "pack": pack,
                        "producers": producers, "factory_machines": plan["factory"]["process_machines"],
                        "fuel_per_minute": plan["factory"]["fuel_per_minute"],
                        "heat_mw": sum(plan["factory"]["heat_demand_mw_by_minimum_temperature"].values()),
                        "construction_status": plan["construction"]["flow"]["status"]})
    return {"budgets": rows, "production_lines": lines,
            "infeasible_stages": [s["name"] for s in report["stages"] if any(p["flow"]["status"] != "optimal" for p in s["plans"])]}


def write_science_scale(report, path):
    analysis = report["science_analysis"]
    lines = ["# Vulcanus geology and climatology scale", "",
             "Generated by `tools/plan_factorio_factory.py` from fresh resolved prototypes.", "",
             "Research starts after the pneumatic technology prerequisite closure.",
             "Rates and times are supply bounds. They exclude factory construction and checkpoint timing.", "",
             "| Research boundary | Pack | Total | Hours at 60/min | Hours at 120/min | Rate for 8 h | Rate for 4 h |",
             "|---|---|---:|---:|---:|---:|---:|"]
    for budget in analysis["budgets"]:
        for pack, row in budget["packs"].items():
            lines.append(f"| {budget['boundary']} | {pack} | {row['total']:,.0f} | "
                         f"{row['supply_hours']['60']:.2f} | {row['supply_hours']['120']:.2f} | "
                         f"{row['required_rate_per_minute']['8']:.2f} | {row['required_rate_per_minute']['4']:.2f} |")
    lines += ["", "## Production capacity", "",
              "Factory columns apply to the entire named stage. Do not add repeated stage rows.",
              "Station counts exclude transport, storage, and heat delivery.", "",
              "| Stage | Rate | Pack | Final stations | Factory stations | Fuel/min | Heat MW | Construction |",
              "|---|---:|---|---|---:|---:|---:|---|"]
    for row in analysis["production_lines"]:
        stations = "; ".join(f"{p['recipe']}: {p['count']}" for p in row["producers"])
        lines.append(f"| {row['stage']} | {row['rate']:g} | {row['pack']} | {stations} | "
                     f"{row['factory_machines']} | {row['fuel_per_minute']:,.0f} | {row['heat_mw']:.2f} | {row['construction_status']} |")
    lines += ["", "## Largest research costs", ""]
    for budget in analysis["budgets"]:
        if "@" in budget["boundary"] and not budget["boundary"].endswith("@120"):
            continue
        for pack, row in budget["packs"].items():
            lines += [f"### {budget['boundary']}: {pack}", "", "| Technology | Packs |", "|---|---:|"]
            lines += [f"| {t['technology']} | {t['packs']:,.0f} |" for t in row["top_technologies"]]
            lines.append("")
    lines += ["## Model boundary", ""]
    lines += [f"- **{k}:** {v}" for k, v in report["assumptions"].items()]
    path.write_text("\n".join(lines) + "\n")


def write_comparison(report, path):
    spec = report.get("comparison")
    if not spec:
        raise TestFailure("--comparison-output requires a comparison configuration")
    materials = spec["materials"]
    lines = ["# " + spec["title"], "",
             "Generated by `tools/plan_factorio_factory.py`.", "",
             "| Route | Product | Units/min | Flow | Construction | Machines | Active machine equivalents | "
             + " | ".join(name + " input/min" for name in materials) + " | Fuel/min | Heat MW |",
             "|---|---|---:|---|---|---:|---:|" + "---:|" * (len(materials) + 2)]
    for stage in report["stages"]:
        for plan in stage["plans"]:
            if plan["flow"]["status"] != "optimal":
                raise TestFailure("comparison requires optimal flows: " + stage["name"])
            demands = plan["demands_per_minute"]
            if "product" not in spec and len(demands) != 1:
                raise TestFailure("comparison needs one target per stage or an explicit product")
            product = spec.get("product", next(iter(demands)))
            factory = plan["factory"]
            numbers = [sum(m["active_equivalents"] for m in factory["machines"].values()),
                       *[material_consumption(plan, name) for name in materials], factory["fuel_per_minute"],
                       sum(factory["heat_demand_mw_by_minimum_temperature"].values())]
            lines.append(f"| {stage['name']} | {product} | {plan['demands_per_minute'][product]:g} | optimal | "
                         f"{plan['construction']['flow']['status']} | {factory['process_machines']} | "
                         + " | ".join(f"{n:,.2f}" for n in numbers) + " |")
    lines += ["", "Material input includes all selected recipes. It is a gross flow, not net extraction.",
              "Machine counts exclude pipes, inserters, storage, and heat delivery.",
              "Active machine equivalents exclude station rounding.", ""]
    lines += [f"- **{name}:** {value}" for name, value in report["assumptions"].items()]
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n")


def write_markdown(report, path):
    lines = ["# Vulcanus factory capacity", "", "Generated by `tools/plan_factorio_factory.py`.", "",
             "Rates apply to each science type in the stage. Stages are separate capacity comparisons.",
             "Do not add their research times. A flow result does not prove a connected factory.", "",
             "| Stage | Packs/min | Flow | Machines | Labs | Research supply h | Scheduled research h | Construction |",
             "|---|---:|---|---:|---:|---:|---:|---|"]
    def number(value):
        return "—" if value is None else f"{value:,.2f}"
    for stage in overview(report):
        for plan in stage["plans"]:
            lines.append(f"| {stage['name']} | {plan['rate']:g} | {plan['status']} | "
                         f"{plan['machines'] or '—'} | {plan['labs'] or '—'} | "
                         f"{number(plan['research_hours'])} | {number(plan['scheduled_research_hours'])} | "
                         f"{plan['construction_status'] or '—'} |")
    lines += ["", "## Fuel and heat", "",
              "| Stage | Packs/min | Fuel units/min | Heat demand MW | Geyser extraction cycles/min |",
              "|---|---:|---:|---:|---:|"]
    for stage in overview(report):
        for plan in stage["plans"]:
            heat = sum(plan["heat_mw"].values()) if plan["heat_mw"] else None
            raw = (plan["raw_per_minute"] or {}).get("@resource:sulfuric-acid-geyser")
            lines.append(f"| {stage['name']} | {plan['rate']:g} | {number(plan['fuel_per_minute'])} | "
                         f"{number(heat)} | {number(raw)} |")
    lines += ["", "## Largest machine groups", "",
              "Counts include station rounding. Each row lists the five largest groups.", "",
              "| Stage | Packs/min | Machine counts |", "|---|---:|---|"]
    for stage in report["stages"]:
        for plan in stage["plans"]:
            groups = sorted(plan["factory"].get("machines", {}).items(),
                            key=lambda pair: (-pair[1]["count"], pair[0]))[:5]
            entries = "; ".join(f"{name}: {row['count']}" for name, row in groups)
            lines.append(f"| {stage['name']} | {plan['rate_per_minute']:g} | {entries or '—'} |")
    lines += ["", "## Construction failures", ""]
    failures = {(stage["name"], row["product"]) for stage in report["stages"]
                for plan in stage["plans"]
                for row in plan.get("construction", {}).get("blocked_inputs", [])}
    if failures:
        lines += [f"- `{stage}` cannot produce `{product}` under its construction boundary."
                  for stage, product in sorted(failures)]
        lines += ["", "Open the required construction research or supply the missing equipment before",
                  "using these rows as factory expansion contracts."]
    else:
        lines += ["No blocked construction inputs were reported. Check flow status for balance failures."]
    lines += ["", "## Model boundary", ""]
    lines += [f"- **{name}:** {value}" for name, value in report["assumptions"].items()]
    lines += ["", "Seed reachability checks material presence. It does not prove that finite seed quantities",
              "can start all selected machines. Construction is a continuous material-flow lower bound;",
              "fractional crafts and productivity credits do not define a finite construction schedule.",
              "Recipes with constrained fluid temperatures are excluded and listed in the full report.",
              "Transport, storage, heat delivery, and manual construction time need a connected scenario.", "",
              "## First physics", "",
              "Upstream ordinary air separation supplies residual gas before physics science.",
              "Fork commit `ecc2e04d7a947f0fc0bb6d9212b0d3f44c3af208` restricted that route",
              "on Vulcanus and added an atmosphere recipe without residual gas. The current restrictions",
              "use ambient temperature. The local residual-gas recipe restores a pre-physics route",
              "at air separation 2 without producing oxygen. Its three outputs fit the first distillery.", "",
              "| Recipe | Before physics | Surface 0 | Surface 200 |",
              "|---|---|---|---|"]
    for row in report["argon_comparison"]:
        surfaces = row["surface_availability"]
        lines.append(f"| {row['name']} | {row['available_before_physics']} | {surfaces.get('0')} | {surfaces.get('200')} |")
    lines += ["", "The first-physics row includes all six earlier science lines at the same rate.",
              "The basic-science row includes volcanism 1 to permit extractor construction.", "",
              "## Reproduce", "", "```bash",
              "python tools/plan_factorio_factory.py --overview --summary-output docs/data/vulcanus-factory-plan.json --markdown-output /tmp/vulcanus-factory-plan.md", "```", "",
              "Use the [factory planner skill](../.agents/skills/factorio-factory-planner/SKILL.md)",
              "for configuration, query commands, and executor validation.", "",
              f"Prototype SHA256: `{report['provenance']['dump_sha256']}`.", ""]
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines))


def update_markdown_section(path, name, body):
    start, end = f"<!-- {name}:start -->", f"<!-- {name}:end -->"
    source = path.read_text()
    if source.count(start) != 1 or source.count(end) != 1 or source.index(start) >= source.index(end):
        raise TestFailure("document requires one ordered marker pair: " + name)
    before, rest = source.split(start)
    _, after = rest.split(end)
    path.write_text(before + start + "\n" + body.rstrip() + "\n" + end + after)


def update_vulcanus_physics(report, path):
    stage = next(s for s in report["stages"] if s["name"] == "first-physics")
    lines = ["", "| Packs/min each | Stations | Labs | Fuel gas/min | Process heat MW | Supply hours | Scheduled hours |",
             "|---:|---:|---:|---:|---:|---:|---:|"]
    for p in stage["plans"]:
        if p["flow"]["status"] != "optimal" or p["construction"]["flow"]["status"] != "optimal":
            raise TestFailure("physics documentation requires feasible production and construction")
        f = p["factory"]
        lines.append(f"| {p['rate_per_minute']} | {f['process_machines']} | {p['research_schedule']['lab_count']} | "
                     f"{f['fuel_per_minute']:,.0f} | {sum(f['heat_demand_mw_by_minimum_temperature'].values()):.2f} | "
                     f"{p['base_research_supply_hours']:.3f} | {p['research_schedule']['hours']:.3f} |")
    research = next(p for p in stage["plans"] if p["rate_per_minute"] == 120)["research"]
    lines += ["", "Research for the 120/min factory, including selected recipe and construction unlocks:", "",
              "| Science | Required packs |", "|---|---:|"]
    lines += [f"| {pack} | {count:,.0f} |" for pack, count in sorted(research["packs"].items())]
    lines += ["", "Largest geology and climatology research costs:", "", "| Science | Technology | Packs |", "|---|---|---:|"]
    for pack in ("nullius-geology-pack", "nullius-climatology-pack"):
        drivers = sorted(research["technologies"], key=lambda t: (-t["packs"].get(pack, 0), t["name"]))[:3]
        lines += [f"| {pack} | {t['name']} | {t['packs'].get(pack, 0):,.0f} |" for t in drivers]
    update_markdown_section(path, "physics-capacity", "\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=ROOT / "tests/progression/planner/vulcanus.json")
    parser.add_argument("--output", type=Path, default=Path("/tmp/vulcanus-factory-plan.json"))
    parser.add_argument("--data-raw", type=Path, help="Reuse a matching prototype snapshot")
    parser.add_argument("--factorio", type=Path, default=prereqs.default_factorio())
    parser.add_argument("--dependency-mod-directory", type=Path, default=prereqs.default_dependency_mods())
    parser.add_argument("--mod-under-test", type=Path, default=ROOT / "nullius-star")
    parser.add_argument("--read-plan", type=Path)
    parser.add_argument("--stage")
    parser.add_argument("--inspect-entity", action="append", default=[])
    parser.add_argument("--field")
    parser.add_argument("--overview", action="store_true")
    parser.add_argument("--rate", type=float)
    parser.add_argument("--recipe")
    parser.add_argument("--product", help="Filter blocked-input diagnostics to one product")
    parser.add_argument("--summary-output", type=Path)
    parser.add_argument("--markdown-output", type=Path)
    parser.add_argument("--executor-fixture", type=Path)
    parser.add_argument("--comparison-output", type=Path)
    parser.add_argument("--science-output", type=Path)
    parser.add_argument("--update-vulcanus-doc", type=Path)
    args = parser.parse_args()
    if args.read_plan:
        report = json.loads(args.read_plan.read_text())
    else:
        config = json.loads(args.config.read_text())
        validate_config(config)
        if args.stage and args.stage not in {s["name"] for s in config["stages"]}:
            raise TestFailure(f"unknown stage: {args.stage}")
        dump_args = prereqs.parse_arguments([])
        dump_args.factorio = args.factorio
        dump_args.dependency_mod_directory = args.dependency_mod_directory
        dump_args.mod_under_test = args.mod_under_test
        directory = None
        try:
            if args.data_raw:
                dump_path = args.data_raw
                data = json.loads(dump_path.read_text())
            else:
                data, directory = prereqs.dump_resolved_data(dump_args)
                dump_path = directory / "script-output/data-raw-dump.json"
            if args.inspect_entity:
                print(json.dumps({name: {key: value for key, value in entity(data, name)[1].items()
                    if key in ("name", "energy_source", "energy_usage", "crafting_speed", "fluid_boxes", "crafting_categories", "minable", "placeable_by", "heat_buffer", "infinite", "normal", "minimum", "mining_speed", "resource_categories", "category")}
                    for name in args.inspect_entity}, indent=2))
                return
            overlay_path = ROOT / config["prototype_overlay"] if config.get("prototype_overlay") else None
            prereqs.merge_prototype_overlay(data, overlay_path)
            report = {"schema": 1, "provenance": {
                "prototype_overlay_sha256": hashlib.sha256(overlay_path.read_bytes()).hexdigest() if overlay_path else None,
                "planner_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
                "config_sha256": hashlib.sha256(args.config.read_bytes()).hexdigest(),
                "revision": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
                "dump_sha256": hashlib.sha256(dump_path.read_bytes()).hexdigest(),
                "config": str(args.config.resolve().relative_to(ROOT)), "snapshot_reused": bool(args.data_raw)},
                "comparison": config.get("comparison"),
                "assumptions": config["assumptions"], "argon_comparison": compare_argon(data, config["argon_comparison"]) if "argon_comparison" in config else [], "stages": []}
            for stage in config["stages"]:
                if args.stage and stage["name"] != args.stage:
                    continue
                print("Plan " + stage["name"], file=sys.stderr, flush=True)
                report["stages"].append(analyze_stage(data, config, stage))
            if "science_analysis" in config:
                report["science_analysis"] = analyze_science_scale(data, report, config["science_analysis"], config["entrance_technologies"])
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
        finally:
            if directory:
                shutil.rmtree(directory)
    if args.executor_fixture:
        if not args.stage:
            raise TestFailure("--executor-fixture requires --stage")
        write_executor_fixture(report, args.stage, args.executor_fixture)
    if args.update_vulcanus_doc:
        update_vulcanus_physics(report, args.update_vulcanus_doc)
    if args.science_output:
        write_science_scale(report, args.science_output)
    if args.comparison_output:
        write_comparison(report, args.comparison_output)
    if args.markdown_output:
        write_markdown(report, args.markdown_output)
    if args.summary_output:
        args.summary_output.parent.mkdir(parents=True, exist_ok=True)
        args.summary_output.write_text(json.dumps(compact(report), indent=2, sort_keys=True) + "\n")
    selected = report
    if args.stage:
        selected = next(row for row in report["stages"] if row["name"] == args.stage)
    if args.rate is not None:
        selected = next(p for p in selected["plans"] if p["rate_per_minute"] == args.rate)
    if args.recipe:
        selected = [r for r in selected["flow"]["recipes"] if r["recipe"] == args.recipe]
    if args.product:
        selected = [row for row in selected["blocked_inputs"] if row["product"] == args.product]
    if args.field:
        for key in args.field.split("."):
            if not isinstance(selected, dict) or key not in selected:
                raise TestFailure(f"unknown plan field: {args.field}")
            selected = selected[key]
    elif not args.product and not args.recipe:
        selected = compact(report)
    if args.overview:
        selected = overview(report)
    print(json.dumps(selected, indent=2, sort_keys=True))


if __name__ == "__main__":
    try:
        main()
    except (TestFailure, OSError, ValueError, StopIteration) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        raise SystemExit(1)
