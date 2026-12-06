#!/usr/bin/env python3
"""Trace production prerequisites from Factorio's resolved prototypes."""

from __future__ import annotations

import argparse
import functools
import heapq
from collections import defaultdict, deque
import json
import math
from pathlib import Path
import re
import shutil
import sys
from typing import Any

from run_factorio_tests import (
    TestFailure,
    default_dependency_mods,
    default_factorio,
    prepare_config,
    prepare_mods,
    run_factorio,
    tail,
)


from factorio_schema import (recipe_categories, deterministic_product, expected_amount, possible_product,
                             product_amount_bounds, product_text)
from factorio_package import workspace_target
if __package__:
    from . import run_directories
else:
    import run_directories

Prototype = dict[str, Any]
IGNORED_RECIPE_CATEGORIES = {"recycling", "recycling-or-hand-crafting"}
NATURAL_MINABLE_PROTOTYPE_TYPES = {
    "fish",
    "resource",
    "simple-entity",
    "tree",
}

ENERGY_PREFIXES = {
    "": 1.0,
    "k": 1_000.0,
    "M": 1_000_000.0,
    "G": 1_000_000_000.0,
}


def parse_target(value: str) -> tuple[str, float]:
    if "=" not in value:
        return value, 1.0
    name, raw_count = value.rsplit("=", 1)
    try:
        count = float(raw_count)
    except ValueError as error:
        raise argparse.ArgumentTypeError("expected ITEM or ITEM=COUNT") from error
    if not name or not math.isfinite(count) or count <= 0:
        raise argparse.ArgumentTypeError("target count must be finite and positive")
    return name, count


def parse_name_assignment(value: str) -> tuple[str, str]:
    try:
        name, assigned = value.split("=", 1)
    except ValueError as error:
        raise argparse.ArgumentTypeError("expected NAME=VALUE") from error
    if not name or not assigned:
        raise argparse.ArgumentTypeError("expected nonempty NAME=VALUE")
    return name, assigned


def parse_energy(value: str | None, expected_unit: str) -> float | None:
    if value is None:
        return None
    match = re.fullmatch(r"([0-9]+(?:\.[0-9]+)?)([kMG]?)([JW])", value)
    if match is None or match.group(3) != expected_unit:
        raise TestFailure(f"unsupported energy value: {value}")
    return float(match.group(1)) * ENERGY_PREFIXES[match.group(2)]


def deterministic_amount(entry: Prototype) -> float:
    if not deterministic_product(entry):
        raise TestFailure(
            f"probabilistic amount is not an exact contract: {entry['name']}"
        )
    low, high = product_amount_bounds(entry)
    if low == high:
        return float(low)
    raise TestFailure(f"ranged amount is not an exact contract: {entry['name']}")


def merge_prototype_overlay(data: Prototype, path: Path | None) -> None:
    if path is None:
        return
    overlay = json.loads(path.expanduser().resolve().read_text(encoding="utf-8"))
    if not isinstance(overlay, dict):
        raise TestFailure("prototype overlay root must be an object")
    for prototype_type, prototypes in overlay.items():
        if not isinstance(prototypes, dict):
            raise TestFailure(f"prototype overlay {prototype_type} must be an object")
        destination = data.setdefault(prototype_type, {})
        if not isinstance(destination, dict):
            raise TestFailure(f"resolved prototype type {prototype_type} is not an object")
        for prototype_name, prototype in prototypes.items():
            if prototype_name in destination:
                raise TestFailure(
                    f"prototype overlay refuses to replace existing {prototype_type} "
                    f"{prototype_name}"
                )
            if not isinstance(prototype, dict):
                raise TestFailure(
                    f"prototype overlay {prototype_type}.{prototype_name} must be an object"
                )
            destination[prototype_name] = prototype


def parse_assignment(value: str) -> tuple[str, float]:
    try:
        name, raw_number = value.split("=", 1)
        return name, float(raw_number)
    except ValueError as error:
        raise argparse.ArgumentTypeError("expected NAME=NUMBER") from error


def dump_resolved_data(args: argparse.Namespace) -> tuple[Prototype, Path | None]:
    if args.data_raw is not None:
        path = args.data_raw.expanduser().resolve()
        return json.loads(path.read_text(encoding="utf-8")), None

    run_directory = run_directories.create("factorio-prerequisites-")
    try:
        factorio = args.factorio.expanduser().resolve()
        dependency_mods = args.dependency_mod_directory.expanduser().resolve()
        if not factorio.is_file():
            raise TestFailure(f"Factorio executable not found: {factorio}")
        if not dependency_mods.is_dir():
            raise TestFailure(
                f"dependency mod directory not found: {dependency_mods}"
            )
        for directory in ("saves", "script-output", "temp"):
            (run_directory / directory).mkdir(parents=True)
        config = prepare_config(run_directory, factorio)
        run_mods = run_directory / "mods"
        subject = args.mod_under_test.expanduser().resolve()
        # Test-support machines run gameplay recipe categories without surface
        # conditions; resolved data must be the shipped prototypes only.
        prepare_mods(run_mods, dependency_mods, subject, workspace_target(factorio, subject),
                     test_support=False)
        log_path = run_directory / "dump.log"
        completed = run_factorio(
            [
                str(factorio),
                "--config",
                str(config),
                "--mod-directory",
                str(run_mods),
                "--disable-audio",
                "--dump-data",
            ],
            log_path,
            args.timeout_seconds,
        )
        if completed.returncode != 0:
            raise TestFailure(
                f"Factorio prototype dump exited {completed.returncode}\n"
                f"{tail(log_path)}"
            )
        dump_path = run_directory / "script-output" / "data-raw-dump.json"
        if not dump_path.is_file():
            raise TestFailure(f"Factorio did not create {dump_path}")
        return json.loads(dump_path.read_text(encoding="utf-8")), run_directory
    except BaseException:
        shutil.rmtree(run_directory, ignore_errors=True)
        raise


def transition_step(step: Prototype) -> bool:
    """Whether a route step turns one item into another without a recipe: spoilage or burning."""
    return "spoil_ticks" in step or "burnt_in" in step


def recipe_results(recipe: Prototype) -> list[Prototype]:
    if recipe.get("results"):
        return recipe["results"]
    if recipe.get("result"):
        return [
            {
                "type": "item",
                "name": recipe["result"],
                "amount": recipe.get("result_count", 1),
            }
        ]
    return []


# A machine runs a recipe only when each fluid ingredient and result has its own
# port in the right direction, honoring the recipe's fluid box indexes.
def runs_recipe(machine, recipe):
    """A machine with a fixed recipe runs only that recipe."""
    return machine.get("fixed_recipe") in (None, recipe["name"])


def fluid_ports_fit(recipe, machine):
    inputs = [i for i in recipe.get("ingredients", []) if i.get("type") == "fluid"]
    outputs = [i for i in recipe_results(recipe) if i.get("type") == "fluid"]
    ports = machine.get("fluid_boxes", [])
    if not isinstance(ports, list):
        ports = [p for p in ports.values() if isinstance(p, dict)]
    requests = [(direction, fluid) for direction, fluids in
                (("input", inputs), ("output", outputs)) for fluid in fluids]
    used = set()

    def match(index):
        if index == len(requests):
            return True
        direction, fluid = requests[index]
        available = [(i, p) for i, p in enumerate(ports)
                     if p.get("production_type", "input-output") in (direction, "input-output")]
        for local_index, (port_index, port) in enumerate(available, 1):
            if port_index in used or port.get("filter", fluid["name"]) != fluid["name"]:
                continue
            if fluid.get("fluidbox_index") and fluid["fluidbox_index"] != local_index:
                continue
            reserved = {port_index}
            if fluid.get("fluidbox_index"):
                extras = set(fluid.get("optional_fluidbox_indexes", []))
                reserved.update(i for n, (i, _) in enumerate(available, 1) if n in extras)
            if reserved.intersection(used) or any(
                ports[i].get("filter", fluid["name"]) != fluid["name"] for i in reserved
            ):
                continue
            used.update(reserved)
            if match(index + 1):
                return True
            used.difference_update(reserved)
        return False

    return match(0)


def recipe_primary_products(recipe: Prototype) -> list[str]:
    """Return products that may implicitly select this recipe as their route."""
    main_product = recipe.get("main_product")
    results = recipe_results(recipe)
    if main_product:
        return [main_product] if any(p["name"] == main_product and possible_product(p) for p in results) else []
    if len(results) == 1 and possible_product(results[0]):
        return [results[0]["name"]]
    return []


def describe_recipes(data: Prototype, names: list[str]) -> list[Prototype]:
    recipes: dict[str, Prototype] = data.get("recipe", {})
    unlockers: dict[str, list[str]] = defaultdict(list)
    for technology_name, technology in data.get("technology", {}).items():
        for effect in technology.get("effects") or []:
            if effect.get("type") == "unlock-recipe":
                unlockers[effect["recipe"]].append(technology_name)

    descriptions = []
    for name in names:
        recipe = recipes.get(name)
        if recipe is None:
            raise TestFailure(f"recipe prototype not found: {name}")
        categories = recipe_categories(recipe)
        descriptions.append(
            {
                "name": name,
                "enabled": bool(recipe.get("enabled", True)),
                "category": categories[0] if len(categories) == 1 else None,
                "categories": list(categories),
                "subgroup": recipe.get("subgroup"),
                "order": recipe.get("order"),
                "energy_required": float(recipe.get("energy_required", 0.5)),
                "allow_productivity": bool(recipe.get("allow_productivity")),
                "maximum_productivity": recipe.get("maximum_productivity"),
                "ingredients": recipe.get("ingredients") or [],
                "results": recipe_results(recipe),
                "surface_conditions": recipe.get("surface_conditions") or [],
                "unlock_technologies": sorted(unlockers.get(name, [])),
            }
        )
    return descriptions


def describe_products(data: Prototype, names: list[str]) -> list[Prototype]:
    known_products: set[str] = set()
    for prototype_type in ("item", "fluid", "tool"):
        known_products.update(data.get(prototype_type, {}))
    producers: dict[str, list[str]] = defaultdict(list)
    for recipe_name, recipe in data.get("recipe", {}).items():
        for result in recipe_results(recipe):
            producers[result["name"]].append(recipe_name)
            known_products.add(result["name"])

    unknown = sorted(set(names) - known_products)
    if unknown:
        raise TestFailure(
            "product prototypes not found: " + ", ".join(unknown)
        )

    descriptions = []
    for name in names:
        recipe_names = sorted(producers.get(name, []))
        descriptions.append(
            {
                "name": name,
                "producers": describe_recipes(data, recipe_names),
            }
        )
    return descriptions


def describe_category_executors(data: Prototype, category: str) -> list[Prototype]:
    executors = []
    for prototype_type in ("assembling-machine", "furnace", "rocket-silo"):
        for name, machine in data.get(prototype_type, {}).items():
            if category not in (machine.get("crafting_categories") or []):
                continue
            energy_source = machine.get("energy_source") or {}
            executors.append(
                {
                    "kind": "machine",
                    "name": name,
                    "prototype_type": prototype_type,
                    "energy_source_type": energy_source.get("type"),
                }
            )
    for name, character in data.get("character", {}).items():
        if category in (character.get("crafting_categories") or []):
            executors.append(
                {
                    "kind": "character",
                    "name": name,
                    "prototype_type": "character",
                    "energy_source_type": None,
                }
            )
    return sorted(
        executors,
        key=lambda executor: (
            executor["kind"], executor["name"], executor["prototype_type"]
        ),
    )


def describe_placeable_entities(data: Prototype, prefix: str) -> list[Prototype]:
    """Describe resolved entities reached through item place_result fields."""
    place_items: dict[str, list[str]] = defaultdict(list)
    hidden_items: set[str] = set()
    for prototypes in data.values():
        if not isinstance(prototypes, dict):
            continue
        for item_name, prototype in prototypes.items():
            if not isinstance(prototype, dict) or "place_result" not in prototype:
                continue
            place_items[prototype["place_result"]].append(item_name)
            if prototype.get("hidden") or "hidden" in (prototype.get("flags") or []):
                hidden_items.add(item_name)

    result = []
    for prototype_type, prototypes in data.items():
        if not isinstance(prototypes, dict):
            continue
        for name, prototype in prototypes.items():
            if (
                name not in place_items
                or not name.startswith(prefix)
                or not isinstance(prototype, dict)
                or "place_result" in prototype
                or (
                    "collision_box" not in prototype
                    and "selection_box" not in prototype
                )
            ):
                continue
            energy_source = prototype.get("energy_source") or {}
            result.append(
                {
                    "name": name,
                    "prototype_type": prototype_type,
                    "place_items": sorted(place_items[name]),
                    "energy_source_type": energy_source.get("type"),
                    "energy_usage": prototype.get("energy_usage"),
                    "drain": energy_source.get("drain"),
                    "collision_box": prototype.get("collision_box"),
                    "crafting_speed": prototype.get("crafting_speed"),
                    "mining_speed": prototype.get("mining_speed"),
                    "crafting_categories": sorted(
                        prototype.get("crafting_categories") or []
                    ),
                    "resource_categories": sorted(
                        prototype.get("resource_categories") or []
                    ),
                    "fluid_capacity": (prototype.get("fluid_box") or {}).get("volume"),
                    "radar_range": prototype.get("radar_range"),
                    "heat_buffer": {key: prototype["heat_buffer"][key] for key in
                                    ("max_temperature", "specific_heat", "max_transfer")
                                    if key in prototype.get("heat_buffer", {})},
                    "consumption": prototype.get("consumption"),
                    "hidden": (
                        bool(prototype.get("hidden"))
                        or "hidden" in (prototype.get("flags") or [])
                        or all(item in hidden_items for item in place_items[name])
                    ),
                }
            )
    return sorted(result, key=lambda entity: (entity["name"], entity["prototype_type"]))


def describe_consumers(data: Prototype, names: list[str]) -> list[Prototype]:
    known_products: set[str] = set()
    for prototype_type in ("item", "fluid", "tool"):
        known_products.update(data.get(prototype_type, {}))

    unknown = sorted(set(names) - known_products)
    if unknown:
        raise TestFailure(
            "product prototypes not found: " + ", ".join(unknown)
        )

    consumers: dict[str, list[str]] = defaultdict(list)
    for recipe_name, recipe in data.get("recipe", {}).items():
        for ingredient in recipe.get("ingredients") or []:
            if ingredient["name"] in known_products:
                consumers[ingredient["name"]].append(recipe_name)

    descriptions = []
    for name in names:
        recipe_names = sorted(set(consumers.get(name, [])))
        recipes = describe_recipes(data, recipe_names)
        for recipe in recipes:
            input_amount = sum(
                deterministic_amount(ingredient)
                for ingredient in recipe["ingredients"]
                if ingredient["name"] == name
            )
            returned_amount = sum(
                deterministic_amount(result)
                for result in recipe["results"]
                if result["name"] == name
            )
            recipe["input_amount"] = input_amount
            recipe["returned_amount"] = returned_amount
            recipe["net_consumption"] = input_amount - returned_amount
            recipe["executors"] = list({(row["prototype_type"], row["name"]): row
                for category in recipe["categories"]
                for row in describe_category_executors(data, category)}.values())
            recipe["electricity_required"] = (
                all(
                    executor["energy_source_type"] == "electric"
                    for executor in recipe["executors"]
                )
                if recipe["executors"]
                else None
            )
        descriptions.append({"name": name, "consumers": recipes})
    return descriptions


def describe_technologies(data: Prototype, names: list[str]) -> list[Prototype]:
    technologies: dict[str, Prototype] = data.get("technology", {})
    dependents: dict[str, list[str]] = defaultdict(list)
    for candidate_name, candidate in technologies.items():
        for prerequisite in candidate.get("prerequisites") or []:
            dependents[prerequisite].append(candidate_name)
    descriptions = []
    for name in names:
        technology = technologies.get(name)
        if technology is None:
            raise TestFailure(f"technology prototype not found: {name}")
        descriptions.append(
            {
                "name": name,
                "prerequisites": sorted(technology.get("prerequisites") or []),
                "dependents": sorted(dependents.get(name, [])),
                "unit": technology.get("unit"),
                "research_trigger": technology.get("research_trigger"),
                "effects": technology.get("effects") or [],
                "max_level": technology.get("max_level"),
            }
        )
    return descriptions


def describe_research_closures(data: Prototype, names: list[str]) -> list[Prototype]:
    technologies: dict[str, Prototype] = data.get("technology", {})
    descriptions = []
    for name in names:
        if name not in technologies:
            raise TestFailure(f"technology prototype not found: {name}")
        closure = technology_closure(technologies, {name})
        pack_units: dict[str, float] = defaultdict(float)
        lab_seconds = 0.0
        triggered = []
        for member in sorted(closure):
            unit = technologies[member].get("unit")
            if member.startswith("nullius-checkpoint-"):
                continue
            if unit is None:
                triggered.append(member)
                continue
            count = unit.get("count")
            if count is None:
                raise TestFailure(
                    f"research closure of {name} has no fixed cost: {member}"
                )
            lab_seconds += count * unit["time"]
            for ingredient in unit["ingredients"]:
                pack_units[ingredient[0]] += count * ingredient[1]
        descriptions.append(
            {
                "name": name,
                "technologies": sorted(closure),
                "triggered_technologies": triggered,
                "pack_units": dict(sorted(pack_units.items())),
                "lab_seconds": lab_seconds,
            }
        )
    return descriptions


def find_electric_required_paths(
    targets: list[str], selected_recipes: list[Prototype]
) -> list[Prototype]:
    """Find selected production steps that require an electric executor."""
    steps = {step["product"]: step for step in selected_recipes}
    matches: list[Prototype] = []

    for target in targets:
        pending = deque([(target, [])])
        visited: set[str] = set()
        while pending:
            product, path = pending.popleft()
            if product in visited:
                continue
            visited.add(product)
            step = steps.get(product)
            if step is None:
                continue
            executor = step.get("executor") or {}
            if (executor.get("energy_source") or {}).get("type") == "electric":
                matches.append(
                    {
                        "target": target,
                        "product": product,
                        "producer": step["producer"],
                        "executor": executor["name"],
                        "path": path,
                    }
                )
            dependencies = [
                ingredient["name"] for ingredient in step.get("ingredients", [])
            ]
            provider = step.get("provider")
            if provider and not provider.startswith("<"):
                dependencies.append(provider)
            if step.get("fuel"):
                dependencies.append(step["fuel"])
            for dependency in dependencies:
                pending.append(
                    (
                        dependency,
                        [
                            *path,
                            {
                                "product": product,
                                "producer": step["producer"],
                                "dependency": dependency,
                            },
                        ],
                    )
                )
    return matches


def minable_results(prototype: Prototype) -> list[Prototype]:
    minable = prototype.get("minable") or {}
    if minable.get("results"):
        return minable["results"]
    if minable.get("result"):
        return [{"type": "item", "name": minable["result"], "amount": minable.get("count", 1)}]
    return []


def resolve_surface(data: Prototype, declared: dict[str, float]) -> dict[str, float]:
    """Complete declared values with defaults, as Factorio does for a surface."""
    properties: dict[str, Prototype] = data.get("surface-property", {})
    unknown = sorted(set(declared) - set(properties))
    if unknown:
        raise TestFailure("unknown surface properties: " + ", ".join(unknown))
    surface = {name: float(prototype["default_value"]) for name, prototype in properties.items()}
    surface.update(declared)
    return surface


def allowed_on_surface(
    prototype: Prototype, surface_properties: dict[str, float]
) -> bool:
    """Check a recipe's or machine's conditions against a surface completed by resolve_surface."""
    for condition in prototype.get("surface_conditions") or []:
        value = surface_properties[condition["property"]]
        if value < condition.get("min", float("-inf")):
            return False
        if value > condition.get("max", float("inf")):
            return False
    return True


def technology_closure(
    technologies: dict[str, Prototype], names: set[str]
) -> set[str]:
    closure: set[str] = set()
    pending = list(names)
    while pending:
        name = pending.pop()
        if name in closure:
            continue
        closure.add(name)
        technology = technologies.get(name)
        if technology is not None:
            pending.extend(technology.get("prerequisites") or [])
    return closure


def moved_research_changes(
    technologies: dict[str, Prototype],
    former_prerequisites: dict[str, list[str]],
    exempt: set[str],
) -> dict[str, tuple[set[str], set[str]]]:
    """Return the lost and gained closure of each technology changed by moved research.

    The former tree is the resolved tree with the given prerequisites restored.
    Technologies in exempt are not compared.
    """
    former = {
        name: {
            **technology,
            "prerequisites": former_prerequisites.get(
                name, technology.get("prerequisites")
            ),
        }
        for name, technology in technologies.items()
    }
    changes = {}
    for name in sorted(technologies.keys() - exempt):
        current = technology_closure(technologies, {name})
        expected = technology_closure(former, {name})
        if current != expected:
            changes[name] = (expected - current, current - expected)
    return changes


def moved_research_violations(
    technologies: dict[str, Prototype],
    former_prerequisites: dict[str, list[str]],
    exempt: set[str],
    released: frozenset[str] = frozenset(),
    gained: frozenset[str] = frozenset(),
) -> list[str]:
    """Report closure changes caused by moved research.

    Every technology outside exempt must keep the closure the former tree gave
    it, except that it may stop requiring the released technologies and start
    requiring the gained ones.
    """
    return [
        f"{name} closure: lost {sorted(lost)}, gained {sorted(new)}"
        for name, (lost, new) in moved_research_changes(
            technologies, former_prerequisites, exempt
        ).items()
        if lost - released or new - gained
    ]


def recipe_unlockers(technologies: dict[str, Prototype], recipe: str) -> list[str]:
    """Return the sorted technologies that unlock a recipe."""
    return sorted(
        name
        for name, technology in technologies.items()
        for effect in technology.get("effects") or []
        if effect.get("type") == "unlock-recipe" and effect.get("recipe") == recipe
    )


def find_dependency_paths(
    data: Prototype,
    args: argparse.Namespace,
    dependencies: list[str],
) -> Prototype:
    """Find shortest structural recipe paths from targets to dependencies."""
    recipes: dict[str, Prototype] = data.get("recipe", {})
    technologies: dict[str, Prototype] = data.get("technology", {})
    assumed_technologies = technology_closure(
        technologies, set(args.technology)
    )
    surface_properties = resolve_surface(data, dict(args.surface_property))
    forbidden_categories = set(getattr(args, "forbid_category", []))
    known_recipe_categories = {
        category for recipe in recipes.values() for category in recipe_categories(recipe)
    }
    unknown_forbidden_categories = sorted(
        forbidden_categories - known_recipe_categories
    )
    if unknown_forbidden_categories:
        raise TestFailure(
            "unknown forbidden crafting categories: "
            + ", ".join(unknown_forbidden_categories)
        )

    unlockers: dict[str, list[str]] = defaultdict(list)
    for technology_name, technology in technologies.items():
        for effect in technology.get("effects") or []:
            if effect.get("type") == "unlock-recipe":
                unlockers[effect["recipe"]].append(technology_name)

    def available_at_boundary(recipe_name: str) -> bool:
        recipe = recipes[recipe_name]
        if recipe.get("enabled", True):
            return True
        return any(
            technology_closure(technologies, {technology_name})
            <= assumed_technologies
            for technology_name in unlockers.get(recipe_name, [])
        )

    producers: dict[str, list[str]] = defaultdict(list)
    eligible_recipes: set[str] = set()
    known_products: set[str] = set()
    for prototype_type in ("item", "fluid", "tool"):
        known_products.update(data.get(prototype_type, {}))
    for recipe_name, recipe in recipes.items():
        for ingredient in recipe.get("ingredients") or []:
            known_products.add(ingredient["name"])
        for result in recipe_results(recipe):
            known_products.add(result["name"])
        allowed_categories = set(recipe_categories(recipe)) - IGNORED_RECIPE_CATEGORIES - forbidden_categories
        if (
            not allowed_categories
            or recipe.get("hidden")
            or not allowed_on_surface(recipe, surface_properties)
            or not available_at_boundary(recipe_name)
        ):
            continue
        eligible_recipes.add(recipe_name)
        for product in recipe_primary_products(recipe):
            producers[product].append(recipe_name)

    unknown_targets = sorted(set(args.targets) - known_products)
    if unknown_targets:
        raise TestFailure(
            "dependency query targets are unknown: " + ", ".join(unknown_targets)
        )
    unknown_dependencies = sorted(set(dependencies) - known_products)
    if unknown_dependencies:
        raise TestFailure(
            "dependency query products are unknown: "
            + ", ".join(unknown_dependencies)
        )

    recipe_overrides = dict(getattr(args, "recipe", []))
    for product, recipe_name in recipe_overrides.items():
        recipe = recipes.get(recipe_name)
        if recipe is None:
            raise TestFailure(
                f"dependency-query recipe does not exist: {recipe_name}"
            )
        if product not in {
            result["name"] for result in recipe_results(recipe) if possible_product(result)
        }:
            raise TestFailure(
                f"dependency-query recipe {recipe_name} does not produce {product}"
            )
        if recipe_name not in eligible_recipes:
            raise TestFailure(
                f"recipe {recipe_name} is not available for dependency-query "
                f"product {product} at the declared boundary"
            )
        if recipe_name not in producers[product]:
            producers[product].append(recipe_name)

    boundaries = set(getattr(args, "available", [])) | set(
        getattr(args, "raw", [])
    )
    edges: dict[str, list[Prototype]] = defaultdict(list)
    for product, candidate_names in producers.items():
        if product in boundaries:
            continue
        selected_names = candidate_names
        if product in recipe_overrides:
            selected_names = [recipe_overrides[product]]
        for recipe_name in selected_names:
            for ingredient in recipes[recipe_name].get("ingredients") or []:
                edges[product].append(
                    {
                        "product": product,
                        "producer": recipe_name,
                        "ingredient": ingredient["name"],
                    }
                )
        edges[product].sort(
            key=lambda edge: (edge["ingredient"], edge["producer"])
        )

    matches = []
    missing = []
    for target in args.targets:
        for dependency in dependencies:
            if target == dependency:
                matches.append(
                    {"target": target, "dependency": dependency, "path": []}
                )
                continue
            pending: deque[tuple[str, list[Prototype]]] = deque([(target, [])])
            visited = {target}
            match_path: list[Prototype] | None = None
            while pending and match_path is None:
                product, path = pending.popleft()
                for edge in edges.get(product, []):
                    next_product = edge["ingredient"]
                    next_path = [*path, edge]
                    if next_product == dependency:
                        match_path = next_path
                        break
                    if next_product not in visited:
                        visited.add(next_product)
                        pending.append((next_product, next_path))
            if match_path is None:
                missing.append({"target": target, "dependency": dependency})
            else:
                matches.append(
                    {
                        "target": target,
                        "dependency": dependency,
                        "path": match_path,
                    }
                )

    return {
        "targets": list(args.targets),
        "dependencies": list(dependencies),
        "assumed_technologies": sorted(assumed_technologies),
        "available": sorted(set(getattr(args, "available", []))),
        "raw": sorted(set(getattr(args, "raw", []))),
        "forbidden_categories": sorted(forbidden_categories),
        "matches": matches,
        "missing": missing,
    }


def analyze(data: Prototype, args: argparse.Namespace) -> Prototype:
    recipes: dict[str, Prototype] = data.get("recipe", {})
    technologies: dict[str, Prototype] = data.get("technology", {})
    assumed_technologies = technology_closure(
        technologies, set(args.technology)
    )
    surface_properties = resolve_surface(data, dict(args.surface_property))
    forbidden_categories = set(getattr(args, "forbid_category", []))
    known_recipe_categories = {
        category for recipe in recipes.values() for category in recipe_categories(recipe)
    }
    unknown_forbidden_categories = sorted(
        forbidden_categories - known_recipe_categories
    )
    if unknown_forbidden_categories:
        raise TestFailure(
            "unknown forbidden crafting categories: "
            + ", ".join(unknown_forbidden_categories)
        )

    forbidden_products = set(getattr(args, "forbid_product", []))
    known_products = set(data.get("fluid", {}))
    for prototypes in data.values():
        if isinstance(prototypes, dict):
            known_products.update(name for name, prototype in prototypes.items()
                                  if isinstance(prototype, dict) and "stack_size" in prototype)
    unknown = forbidden_products - known_products
    if unknown:
        raise TestFailure("unknown forbidden products: " + ", ".join(sorted(unknown)))

    producers: dict[str, list[str]] = defaultdict(list)
    eligible_recipes: set[str] = set()
    unlockers: dict[str, list[str]] = defaultdict(list)
    extraction_sources: dict[str, list[str]] = defaultdict(list)
    machine_items: dict[str, list[str]] = defaultdict(list)
    category_machine_entities: dict[str, dict[str, list[tuple[str, str]]]] = (
        defaultdict(lambda: defaultdict(list))
    )

    # A placed machine runs its fixed recipe even when the recipe is hidden.
    fixed_recipes = {
        prototype["fixed_recipe"]
        for prototype_type in ("assembling-machine", "furnace")
        for prototype in data.get(prototype_type, {}).values()
        if prototype.get("fixed_recipe")
    }
    outputs = {}
    for recipe_name, recipe in recipes.items():
        allowed_categories = set(recipe_categories(recipe)) - IGNORED_RECIPE_CATEGORIES - forbidden_categories
        if not allowed_categories:
            continue
        if ((recipe.get("hidden") and recipe_name not in fixed_recipes)
                or not allowed_on_surface(recipe, surface_properties)):
            continue
        eligible_recipes.add(recipe_name)
        outputs[recipe_name] = [result["name"] for result in recipe_results(recipe) if possible_product(result)]
        for product in outputs[recipe_name]:
            producers[product].append(recipe_name)

    recipe_overrides = dict(getattr(args, "recipe", []))
    for product, recipe_name in recipe_overrides.items():
        recipe = recipes.get(recipe_name)
        if recipe is None:
            raise TestFailure(f"selected recipe does not exist: {recipe_name}")
        if product not in {
            result["name"] for result in recipe_results(recipe) if possible_product(result)
        }:
            raise TestFailure(
                f"selected recipe {recipe_name} does not produce {product}"
            )
        if recipe_name not in eligible_recipes:
            raise TestFailure(
                f"selected recipe {recipe_name} is not available for {product} "
                "at the declared boundary"
            )
    # A recipe target is crafted once; it does not produce its products for
    # the route, so a recipe that feeds its own inputs needs another source.
    craft_targets = {f"<recipe:{name}>": name for name in getattr(args, "craft", [])}
    for recipe_name in craft_targets.values():
        if recipe_name not in recipes:
            raise TestFailure(f"crafted recipe does not exist: {recipe_name}")
        if recipe_name not in eligible_recipes:
            raise TestFailure(
                f"crafted recipe {recipe_name} is not available at the declared boundary"
            )
    targets = list(args.targets) + list(craft_targets)
    # A line recipe grows its product from that product. The product's selected
    # recipe founds the line once; the route resolves that seed as its own
    # step, and the line then needs no other source of the product.
    line_recipes = dict(getattr(args, "line", []))
    line_seeds = {f"<seed:{product}>": product for product in line_recipes}
    for product, recipe_name in line_recipes.items():
        recipe = recipes.get(recipe_name)
        if recipe is None:
            raise TestFailure(f"line recipe does not exist: {recipe_name}")
        if recipe_name not in eligible_recipes:
            raise TestFailure(f"line recipe {recipe_name} is not available at the declared boundary")
        if product not in outputs[recipe_name] or product not in {
            ingredient["name"] for ingredient in recipe.get("ingredients") or []
        }:
            raise TestFailure(f"line recipe {recipe_name} does not grow {product} from {product}")
        if recipe_overrides.get(product, recipe_name) == recipe_name:
            raise TestFailure(f"line {product} needs another selected recipe as its seed")

    for technology_name, technology in technologies.items():
        # A hidden technology is never shown for research; a disabled one may
        # still be enabled by script, as optional research is.
        if technology.get("hidden"):
            continue
        for effect in technology.get("effects") or []:
            if effect.get("type") == "unlock-recipe":
                unlockers[effect["recipe"]].append(technology_name)

    # The search asks for each recipe's research many times; the answer only
    # depends on this analysis's fixed technologies and assumptions.
    @functools.cache
    def missing_technologies(recipe_name: str) -> frozenset[str] | None:
        recipe = recipes[recipe_name]
        if recipe.get("enabled", True):
            return frozenset()
        choices = [
            frozenset(technology_closure(technologies, {technology_name})
                      - assumed_technologies)
            for technology_name in unlockers.get(recipe_name, [])
        ]
        if not choices:
            return None
        return min(choices, key=lambda choice: (len(choice), sorted(choice)))

    for prototype_type in NATURAL_MINABLE_PROTOTYPE_TYPES:
        prototypes = data.get(prototype_type, {})
        for prototype_name, prototype in prototypes.items():
            if not isinstance(prototype, dict):
                continue
            for result in minable_results(prototype):
                if not possible_product(result):
                    continue
                extraction_sources[result["name"]].append(
                    f"{prototype_type}:{prototype_name}"
                )

    for prototypes in data.values():
        if not isinstance(prototypes, dict):
            continue
        for prototype_name, prototype in prototypes.items():
            if not isinstance(prototype, dict):
                continue
            place_result = prototype.get("place_result")
            if place_result:
                machine_items[place_result].append(prototype_name)

    for prototype_type in ("assembling-machine", "furnace", "rocket-silo"):
        for machine_name, machine in data.get(prototype_type, {}).items():
            for result in minable_results(machine):
                machine_items[machine_name].append(result["name"])

    category_machines: dict[str, list[str]] = defaultdict(list)
    for prototype_type in ("assembling-machine", "furnace", "rocket-silo"):
        for machine_name, machine in data.get(prototype_type, {}).items():
            # A machine that cannot be built on the declared surface executes nothing there.
            if not allowed_on_surface(machine, surface_properties):
                continue
            for category in machine.get("crafting_categories") or []:
                items = machine_items.get(machine_name) or []
                for item_name in items:
                    category_machines[category].append(item_name)
                    category_machine_entities[category][item_name].append(
                        (prototype_type, machine_name)
                    )

    for lab_name in data.get("lab", {}):
        for item_name in machine_items.get(lab_name) or []:
            category_machines["<research>"].append(item_name)

    character_categories: dict[str, list[str]] = defaultdict(list)
    for character_name, character in data.get("character", {}).items():
        for category in character.get("crafting_categories") or []:
            character_categories[category].append(character_name)

    available = set(args.available)
    available_machines = set(getattr(args, "available_machine", []))
    # Repeated --executor values for one category allow each entity; the
    # recipe's fluid ports pick among them.
    executor_overrides: dict[str, set[str]] = defaultdict(set)
    for category, entity in getattr(args, "executor", []):
        runners = {
            name
            for entities in category_machine_entities.get(category, {}).values()
            for _, name in entities
        }
        if entity not in runners:
            raise TestFailure(
                f"executor {entity} cannot run {category}; candidates: "
                + (", ".join(sorted(runners)) or "none")
            )
        executor_overrides[category].add(entity)
    # A recipe executor replaces its categories' executors for that recipe only.
    recipe_executors: dict[str, set[str]] = defaultdict(set)
    for recipe_name, entity in getattr(args, "recipe_executor", []):
        recipe = recipes.get(recipe_name)
        if recipe is None:
            raise TestFailure(f"recipe executor names an unknown recipe: {recipe_name}")
        if not any(
            entity == name
            for category in recipe_categories(recipe)
            for entities in category_machine_entities.get(category, {}).values()
            for _, name in entities
        ):
            raise TestFailure(f"executor {entity} cannot run {recipe_name}")
        recipe_executors[recipe_name].add(entity)

    def executor_override(category: str, recipe: Prototype) -> set[str] | None:
        return recipe_executors.get(recipe.get("name")) or executor_overrides.get(category)
    machine_only_categories = set(getattr(args, "machine_category", []))
    raw = set(getattr(args, "raw", []))
    invalid_raw = sorted(raw - set(extraction_sources))
    selected_recipes: dict[str, str] = {}
    alternatives: dict[str, list[str]] = {}
    raw_sources: dict[str, list[str]] = {}
    unresolved: list[str] = []
    categories: set[str] = set()
    required_technologies: set[str] = set()

    # Entities a placed item supplies for one recipe: allowed by the executor
    # selection and with fluid ports for the recipe.
    def recipe_entities(category: str, item_name: str, recipe: Prototype) -> list[tuple[str, str]]:
        override = executor_override(category, recipe)
        return [
            (prototype_type, name)
            for prototype_type, name in category_machine_entities.get(category, {}).get(item_name, [])
            if (override is None or name in override)
            and runs_recipe(data[prototype_type][name], recipe)
            and fluid_ports_fit(recipe, data[prototype_type][name])
        ]

    # The entity an item runs a recipe as comes first: its own entity, then by name.
    def selected_entities(category: str, item_name: str, recipe: Prototype) -> list[tuple[str, str]]:
        return sorted(
            set(recipe_entities(category, item_name, recipe)),
            key=lambda candidate: (candidate[1] != item_name, candidate),
        )

    item_fuels = sorted(
        (name, frozenset(item.get("fuel_categories") or ["chemical"]))
        for name, item in data.get("item", {}).items()
        if (parse_energy(item.get("fuel_value"), "J") or 0) > 0
    )
    fluid_fuels = sorted(
        name for name, fluid in data.get("fluid", {}).items()
        if (parse_energy(fluid.get("fuel_value"), "J") or 0) > 0
    )

    def entity_fuel(machine: Prototype, states) -> tuple[str | None, tuple[frozenset[str], int]] | None:
        """Return the best reachable fuel an entity burns, (None, empty) when it
        burns none, or None when it burns fuel and none is reachable."""
        source = machine.get("energy_source") or {}
        if source.get("type") == "burner":
            accepted = set(source.get("fuel_categories") or ["chemical"])
            names = [name for name, categories in item_fuels if categories & accepted]
        elif source.get("type") == "fluid":
            if not source.get("burns_fluid"):
                raise TestFailure(f"fluid energy source of {machine['name']} does not burn its fluid")
            fluid_filter = (source.get("fluid_box") or {}).get("filter")
            names = [name for name in fluid_fuels if fluid_filter in (None, name)]
        else:
            return None, (frozenset(), 0)
        options = sorted(((states[name], name) for name in names if name in states),
                         key=lambda option: (state_key(option[0]), option[1]))
        return (options[0][1], options[0][0]) if options else None

    def executor_contract(category: str, provider_name: str, recipe: Prototype) -> Prototype:
        if provider_name.startswith("<character:"):
            character_name = provider_name.removeprefix("<character:").removesuffix(
                ">"
            )
            character = data.get("character", {}).get(character_name, {})
            return {
                "kind": "character",
                "name": character_name,
                "crafting_speed": float(character.get("crafting_speed", 1)),
                "alternatives": sorted(
                    set(character_categories.get(category, []))
                ),
            }

        item_name = provider_name
        if provider_name.startswith("<available:"):
            item_name = provider_name.removeprefix("<available:").removesuffix(">")
        candidates = selected_entities(category, item_name, recipe)
        override = executor_override(category, recipe)
        # Provider selection admits only items with a fitting entity.
        assert candidates, f"no {category} entity of {item_name} fits {recipe['name']}"
        selected_type, selected_name = candidates[0]
        machine = data[selected_type][selected_name]
        energy_source = machine.get("energy_source") or {}
        return {
            "kind": "machine",
            "item": item_name,
            "prototype_type": selected_type,
            "name": selected_name,
            "crafting_speed": float(machine.get("crafting_speed", 1)),
            "energy_usage": machine.get("energy_usage"),
            "energy_source": {
                "type": energy_source.get("type"),
                "effectivity": float(energy_source.get("effectivity", 1)),
                "fuel_categories": energy_source.get("fuel_categories") or ["chemical"],
                "burnt_inventory_size": energy_source.get("burnt_inventory_size", 0),
                "minimum_working_temperature": energy_source.get(
                    "min_working_temperature"
                ),
                "maximum_temperature": energy_source.get("max_temperature"),
            },
            "alternatives": [name for _, name in candidates],
            "explicit_override": override is not None,
        }

    spoil_sources: dict[str, list[str]] = defaultdict(list)
    for item_name, item in data.get("item", {}).items():
        if item.get("spoil_result"):
            spoil_sources[item["spoil_result"]].append(item_name)

    # Burning a fuel in a burner with a burnt result slot leaves its burnt
    # result. Entities burn where they can be placed; equipment burns in a grid.
    burn_sources: dict[str, list[str]] = defaultdict(list)
    for item_name, item in data.get("item", {}).items():
        if item.get("burnt_result"):
            burn_sources[item["burnt_result"]].append(item_name)
    equipment_items: dict[str, list[str]] = defaultdict(list)
    for item_name, item in data.get("item", {}).items():
        if item.get("place_as_equipment_result"):
            equipment_items[item["place_as_equipment_result"]].append(item_name)
    burner_items: dict[str, set[str]] = defaultdict(set)
    for prototype_type, prototypes in data.items():
        if not isinstance(prototypes, dict) or prototype_type == "item":
            continue
        for prototype_name, prototype in prototypes.items():
            if not isinstance(prototype, dict):
                continue
            for field in ("energy_source", "burner"):
                burner = prototype.get(field)
                if (not isinstance(burner, dict) or burner.get("type") != "burner"
                        or not burner.get("burnt_inventory_size")):
                    continue
                if prototype_name in equipment_items:
                    items = equipment_items[prototype_name]
                elif allowed_on_surface(prototype, surface_properties):
                    items = machine_items.get(prototype_name) or []
                else:
                    items = []
                for category in burner.get("fuel_categories") or ["chemical"]:
                    burner_items[category].update(items)

    def burner_options(fuel: str, states) -> list[tuple[str, tuple[frozenset[str], int]]]:
        """Return the items placing a burner of the fuel, best first."""
        categories = data["item"][fuel].get("fuel_categories") or ["chemical"]
        options = []
        for item_name in sorted(set().union(*(burner_items.get(category, set()) for category in categories))):
            if item_name in available_machines:
                options.append((f"<available:{item_name}>", (frozenset(), 0)))
            elif item_name in states:
                options.append((item_name, states[item_name]))
        return sorted(options, key=lambda option: state_key(option[1]))

    def burn_state(fuel: str, states) -> tuple[tuple[frozenset[str], int], tuple] | None:
        """Return the state of burning a fuel and the burner that gives it."""
        burners = burner_options(fuel, states)
        if fuel not in states or not burners:
            return None
        burner_state, fuel_state = burners[0][1], states[fuel]
        return ((fuel_state[0] | burner_state[0], 1 + max(fuel_state[1], burner_state[1])),
                (burners[0][0], burner_state, "<burn>", fuel))

    # Bootstrap stock seeds reachability, so a machine can start on stocked
    # fuel, but it is finite and never settles a route.
    production_state: dict[str, tuple[frozenset[str], int]] = {
        product: (frozenset(), 0)
        for product in (set(available) | raw | {name for name, _ in getattr(args, "stock", [])})
    }

    def state_key(state: tuple[frozenset[str], int]) -> tuple[int, int, list[str]]:
        technologies_needed, depth = state
        return len(technologies_needed), depth, sorted(technologies_needed)

    def category_providers(
        category: str,
        states: dict[str, tuple[frozenset[str], int]],
        recipe: Prototype,
    ) -> list[tuple[str, tuple[frozenset[str], int], str | None]]:
        characters = sorted(set(character_categories.get(category, [])))
        override = executor_override(category, recipe)
        # Hand crafting takes and makes items only.
        hand = not any(
            entry.get("type") == "fluid"
            for entry in (recipe.get("ingredients") or []) + recipe_results(recipe)
        )
        if characters and hand and override is None and category not in machine_only_categories:
            return [(f"<character:{characters[0]}>", (frozenset(), 0), None)]
        candidates: list[tuple[str, tuple[frozenset[str], int], str | None]] = []
        # An exact executor also selects the item that places it. A machine
        # runs only once a fuel its energy source burns is reachable.
        for item_name in sorted(set(category_machines.get(category, []))):
            entities = selected_entities(category, item_name, recipe)
            if not entities:
                continue
            if item_name in available_machines:
                item_state = (frozenset(), 0)
                name = f"<available:{item_name}>"
            elif item_name in states:
                item_state = states[item_name]
                name = item_name
            else:
                continue
            fuel = entity_fuel(data[entities[0][0]][entities[0][1]], states)
            if fuel is None:
                continue
            fuel_name, fuel_state = fuel
            candidates.append((name, (item_state[0] | fuel_state[0], max(item_state[1], fuel_state[1])), fuel_name))
        return sorted(candidates, key=lambda candidate: state_key(candidate[1]))

    # Every executor that can run one of the categories, best first; the sort
    # is stable, so ties keep category and then item order.
    def provider_options(recipe, states):
        options = []
        for category in recipe_categories(recipe):
            if category in forbidden_categories or category in IGNORED_RECIPE_CATEGORIES:
                continue
            options.extend(
                (name, state, category, fuel)
                for name, state, fuel in category_providers(category, states, recipe)
            )
        return sorted(options, key=lambda option: state_key(option[1]))

    def best_provider(recipe, states):
        options = provider_options(recipe, states)
        return options[0] if options else None

    changed = True
    while changed:
        changed = False
        for result, sources in spoil_sources.items():
            for source in sources:
                if source not in production_state:
                    continue
                source_technologies, source_depth = production_state[source]
                candidate_state = (source_technologies, source_depth + 1)
                if result not in production_state or state_key(candidate_state) < state_key(
                    production_state[result]
                ):
                    production_state[result] = candidate_state
                    changed = True
        for result, fuels in burn_sources.items():
            for fuel in fuels:
                burned = burn_state(fuel, production_state)
                if burned is not None and (result not in production_state or state_key(burned[0]) < state_key(
                    production_state[result]
                )):
                    production_state[result] = burned[0]
                    changed = True
        # A product keeps the first minimal state it reaches, and combined
        # research is not monotone in ingredient states, so the visiting order
        # decides the fixed point. Visit recipes in a fixed order.
        for recipe_name in sorted(eligible_recipes):
            recipe = recipes[recipe_name]
            recipe_technologies = missing_technologies(recipe_name)
            if recipe_technologies is None:
                continue
            ingredients = recipe.get("ingredients") or []
            if not all(
                ingredient["name"] in production_state
                for ingredient in ingredients
            ):
                continue
            provider = best_provider(recipe, production_state)
            if provider is None:
                continue
            ingredient_states = [
                production_state[ingredient["name"]] for ingredient in ingredients
            ]
            provider_state = provider[1]
            combined_technologies = frozenset(recipe_technologies).union(
                provider_state[0], *(state[0] for state in ingredient_states)
            )
            candidate_state = (
                combined_technologies,
                1 + max(
                    (state[1] for state in [provider_state, *ingredient_states]),
                    default=-1,
                ),
            )
            for product in outputs[recipe_name]:
                if product not in production_state or state_key(
                    candidate_state
                ) < state_key(production_state[product]):
                    production_state[product] = candidate_state
                    changed = True

    def recipe_score(
        recipe_name: str, product: str
    ) -> tuple[int, int, int, int, int, str]:
        recipe = recipes[recipe_name]
        technology_requirements = missing_technologies(recipe_name)
        product_state = production_state.get(product)
        ingredient_states = [
            production_state.get(ingredient["name"])
            for ingredient in recipe.get("ingredients") or []
        ]
        provider = best_provider(recipe, production_state)
        if technology_requirements is not None and all(
            state is not None for state in ingredient_states
        ) and provider is not None:
            provider_state = provider[1]
            candidate_technologies = frozenset(technology_requirements).union(
                provider_state[0],
                *(state[0] for state in ingredient_states if state is not None),
            )
            candidate_depth = 1 + max(
                (
                    state[1]
                    for state in [provider_state, *ingredient_states]
                    if state is not None
                ),
                default=-1,
            )
            candidate_state = (candidate_technologies, candidate_depth)
        else:
            candidate_state = None
        establishes_product = candidate_state == product_state
        return (
            0 if recipe_overrides.get(product) == recipe_name else 1,
            0 if establishes_product else 1,
            0 if recipe.get("enabled", True) else 1,
            state_key(candidate_state)[0]
            if candidate_state is not None
            else len(technologies) + 1,
            state_key(candidate_state)[1]
            if candidate_state is not None
            else len(recipes) + 1,
            recipe_name,
        )

    # A marginal route prices a material flow through machines that already
    # stand, as the marginal manifest does: an executor must be reachable at
    # the boundary, but its machine is not built as part of the route.
    builds_machines = not getattr(args, "marginal", False)

    def recipe_options(names: list[str]) -> list[tuple]:
        options = []
        for name in names:
            recipe = recipes[name]
            ingredients = [
                ingredient["name"] for ingredient in recipe.get("ingredients") or []
            ]
            for provider in provider_options(recipe, production_state):
                machine = [] if provider[0].startswith("<") or not builds_machines else [provider[0]]
                options.append((name, ingredients + machine, provider))
        return options

    # The selected route is acyclic. A producer is accepted only when none of
    # its inputs, its executor's item included, is still being resolved;
    # otherwise the next producer in score order is tried. A loop such as
    # filling a barrel with the fluid it later returns has no source.
    def producer_options(product: str) -> tuple[list[str], list[tuple]]:
        if product in line_seeds:
            grown = line_seeds[product]
            name = recipe_overrides[grown]
            if grown not in production_state or missing_technologies(name) is None:
                return [name], []
            return [name], recipe_options([name])
        if product in line_recipes:
            name = line_recipes[product]
            if product not in production_state or missing_technologies(name) is None:
                return [name], []
            return [name], [
                (option, [item for item in inputs if item != product] + [f"<seed:{product}>"], provider)
                for option, inputs, provider in recipe_options([name])
            ]
        if product in craft_targets:
            name = craft_targets[product]
            if missing_technologies(name) is None or not all(
                ingredient["name"] in production_state
                for ingredient in recipes[name].get("ingredients") or []
            ):
                return [name], []
            return [name], recipe_options([name])
        candidates = sorted(
            set(producers.get(product, [])),
            key=lambda recipe_name: recipe_score(recipe_name, product),
        )
        requested_recipe = recipe_overrides.get(product)
        if requested_recipe is not None and requested_recipe not in candidates:
            rendered = ", ".join(candidates) or "none"
            raise TestFailure(
                f"recipe {requested_recipe} does not produce {product}; "
                f"candidates: {rendered}"
            )
        product_state = production_state.get(product)
        product_spoil_sources = sorted(
            source
            for source in spoil_sources.get(product, [])
            if source in production_state
            and product_state
            == (production_state[source][0], production_state[source][1] + 1)
        )
        burned = {fuel: burn_state(fuel, production_state) for fuel in sorted(burn_sources.get(product, []))}
        product_burn_sources = [fuel for fuel, state in burned.items()
                                if state is not None and state[0] == product_state]
        labels = ([f"<spoil:{name}>" for name in product_spoil_sources]
                  + [f"<burn:{name}>" for name in product_burn_sources] + candidates)
        spoil = [
            (f"<spoil:{name}>", [name], None) for name in product_spoil_sources
        ] + [
            (f"<burn:{fuel}>", [fuel] + ([burned[fuel][1][0]] if builds_machines
                                         and not burned[fuel][1][0].startswith("<") else []),
             burned[fuel][1])
            for fuel in product_burn_sources
        ]
        if product not in production_state:
            return labels, []
        if requested_recipe is not None:
            if missing_technologies(requested_recipe) is None:
                return labels, []
            names = [requested_recipe]
        else:
            names = [
                name
                for name in candidates
                if missing_technologies(name) is not None
                and all(
                    ingredient["name"] in production_state
                    for ingredient in recipes[name].get("ingredients") or []
                )
            ]
        options = recipe_options(names)
        if requested_recipe is not None:
            return labels, options
        recipe_establishes_product = bool(
            candidates and recipe_score(candidates[0], product)[1] == 0
        )
        if spoil and not recipe_establishes_product:
            return labels, spoil + options
        return labels, options + spoil

    settled: set[str] = set(available)
    resolving: set[str] = set()
    selected_providers: dict[str, tuple] = {}
    cyclic_rejections: dict[str, list[dict[str, str]]] = {}
    # A product fails again while every product its last failure waited on is
    # still being resolved and nothing has settled since, so the search never
    # repeats that failure. A newly settled product can open a producer.
    failures: dict[str, tuple[frozenset[str], int]] = {}

    # The least fixed point of products some acyclic route can settle: the
    # boundary, products without producers (settled as unresolved), and every
    # product with a producer whose inputs are all derivable. A product outside
    # it fails without a search; otherwise the search retries it under every
    # new set of resolving products, which grows exponentially when a boundary
    # leaves a large cyclic region of the recipe graph without a source.
    def derivable_products(roots: list[str]) -> set[str]:
        options_by_product: dict[str, list[tuple]] = {}
        pending = list(roots)
        while pending:
            product = pending.pop()
            if product in options_by_product or product in settled or product in raw:
                continue
            options_by_product[product] = producer_options(product)[1]
            pending.extend(name for _, inputs, _ in options_by_product[product] for name in inputs)
        derivable = settled | raw | {
            product for product, options in options_by_product.items() if not options
        }
        changed = True
        while changed:
            changed = False
            for product, options in options_by_product.items():
                if product not in derivable and any(
                    all(name in derivable for name in inputs) for _, inputs, _ in options
                ):
                    derivable.add(product)
                    changed = True
        return derivable

    derivable = derivable_products(targets)

    # Returns None on success, or the products still being resolved that
    # every producer waited on. An unreachable product is settled as
    # unresolved and reported.
    def resolve(product: str) -> frozenset[str] | None:
        if product in settled:
            return None
        if product in resolving:
            return frozenset({product})
        if product not in derivable:
            # Each rejection names an underivable input; record those too, so
            # the report reaches the products that lack a source.
            pending = [product]
            while pending:
                name = pending.pop()
                if name in cyclic_rejections:
                    continue
                rejected = []
                for producer, inputs, _ in producer_options(name)[1]:
                    entry = {"producer": producer, "input": next(item for item in inputs if item not in derivable)}
                    if entry not in rejected:
                        rejected.append(entry)
                        pending.append(entry["input"])
                cyclic_rejections[name] = rejected
            return frozenset()
        if product in failures:
            waited, settled_count = failures[product]
            if settled_count == len(settled) and waited <= resolving:
                return waited
        if product in raw:
            raw_sources[product] = sorted(set(extraction_sources[product]))
            settled.add(product)
            return None
        labels, options = producer_options(product)
        if not options:
            unresolved.append(product)
            settled.add(product)
            return None
        resolving.add(product)
        rejected = []
        waited: set[str] = set()
        for producer, inputs, provider in options:
            blocking = None
            for name in inputs:
                cause = resolve(name)
                if cause is not None:
                    blocking = name
                    waited.update(cause)
                    break
            if blocking is None:
                resolving.discard(product)
                settled.add(product)
                selected_recipes[product] = producer
                alternatives[product] = labels
                if provider is not None:
                    selected_providers[product] = provider
                return None
            entry = {"producer": producer, "input": blocking}
            if entry not in rejected:
                rejected.append(entry)
        resolving.discard(product)
        cyclic_rejections[product] = rejected
        failures[product] = (frozenset(waited - {product}), len(settled))
        return failures[product][0]

    for target in targets:
        if resolve(target) is not None:
            unresolved.append(target)
    # A machine runs once its fuel is reachable without that machine, so the
    # fuel's route is resolved apart from the products the machine makes.
    resolved_fuels: set[str] = set()
    while pending_fuels := sorted({provider[3] for provider in selected_providers.values()
                                   if provider[3]} - resolved_fuels):
        derivable.update(derivable_products(pending_fuels))
        for fuel in pending_fuels:
            resolved_fuels.add(fuel)
            if resolve(fuel) is not None:
                unresolved.append(fuel)

    # Abandoned producers may have settled inputs no selected step uses.
    used: set[str] = set()
    pending = deque(targets)
    while pending:
        product = pending.popleft()
        if product in used:
            continue
        used.add(product)
        producer = selected_recipes.get(product)
        if producer is None:
            continue
        if producer.startswith("<spoil:"):
            pending.append(producer.removeprefix("<spoil:").removesuffix(">"))
            continue
        if producer.startswith("<burn:"):
            pending.append(producer.removeprefix("<burn:").removesuffix(">"))
            provider_name, provider_state, _, _ = selected_providers[product]
            if not builds_machines:
                required_technologies.update(provider_state[0])
            elif not provider_name.startswith("<"):
                pending.append(provider_name)
            continue
        pending.extend(
            ingredient["name"] for ingredient in recipes[producer].get("ingredients") or []
        )
        if product in line_recipes:
            pending.append(f"<seed:{product}>")
        provider_name, provider_state, category, fuel = selected_providers[product]
        categories.add(category)
        if fuel:
            pending.append(fuel)
        if not builds_machines:
            # The standing machine still needs its research at the boundary.
            required_technologies.update(provider_state[0])
        elif not provider_name.startswith("<"):
            pending.append(provider_name)
        required_technologies.update(missing_technologies(producer))
    selected_recipes = {
        product: producer for product, producer in selected_recipes.items() if product in used
    }
    raw_sources = {product: sources for product, sources in raw_sources.items() if product in used}
    unresolved = [product for product in unresolved if product in used]
    # A failed target reports every product whose producers all closed loops.
    cyclic = {
        product: rejected
        for product, rejected in sorted(cyclic_rejections.items())
        if product not in selected_recipes
    } if any(target in cyclic_rejections and target not in selected_recipes
             for target in targets) else {}

    selected = []
    for product, recipe_name in sorted(selected_recipes.items()):
        if recipe_name.startswith("<spoil:"):
            source = recipe_name.removeprefix("<spoil:").removesuffix(">")
            selected.append(
                {
                    "product": product,
                    "producer": recipe_name,
                    "category": "<spoil>",
                    "ingredients": [{"type": "item", "name": source}],
                    "results": [
                        {"type": "item", "name": product, "amount": 1}
                    ],
                    "spoil_ticks": data.get("item", {})
                    .get(source, {})
                    .get("spoil_ticks"),
                    "rank": production_state[product][1],
                    "alternatives": alternatives[product],
                }
            )
            continue
        if recipe_name.startswith("<burn:"):
            fuel = recipe_name.removeprefix("<burn:").removesuffix(">")
            selected.append(
                {
                    "product": product,
                    "producer": recipe_name,
                    "category": "<burn>",
                    "provider": selected_providers[product][0],
                    "ingredients": [{"type": "item", "name": fuel}],
                    "results": [{"type": "item", "name": product, "amount": 1}],
                    "burnt_in": selected_providers[product][0],
                    "rank": production_state[product][1],
                    "alternatives": alternatives[product],
                }
            )
            continue
        recipe = recipes[recipe_name]
        provider_name, _, selected_category, fuel = selected_providers[product]
        selected.append(
            {
                "product": product,
                "producer": recipe_name,
                "category": selected_category,
                "categories": list(recipe_categories(recipe)),
                "provider": provider_name,
                "fuel": fuel,
                "executor": executor_contract(
                    selected_category, provider_name, recipe
                ),
                "ingredients": recipe.get("ingredients") or [],
                "results": recipe_results(recipe),
                "energy_required": float(recipe.get("energy_required", 0.5)),
                # A recipe target is no product; manifests reject recipe targets.
                "rank": (production_state[line_seeds.get(product, product)][1]
                         if product not in craft_targets else None),
                "line": product in line_recipes,
                "unlock_technologies": sorted(unlockers.get(recipe_name, [])),
                "alternatives": alternatives[product],
            }
        )

    blocked_recipes = []
    examined = set()
    pending_blocked = list(unresolved)
    while pending_blocked:
        product = pending_blocked.pop()
        if product in examined:
            continue
        examined.add(product)
        candidates = sorted(producers.get(product, []))
        if not candidates:
            blocked_recipes.append({"product": product, "recipe": None})
        for name in candidates:
            recipe = recipes[name]
            missing = sorted({ingredient["name"] for ingredient in recipe.get("ingredients", [])
                              if ingredient["name"] not in production_state})
            blocked_recipes.append({"product": product, "recipe": name,
                                    "blocked_ingredients": missing,
                                    "missing_executor": best_provider(recipe, production_state) is None})
            pending_blocked.extend(missing)

    report = {
        "targets": targets,
        "assumed_technologies": sorted(assumed_technologies),
        "available": sorted(available),
        "available_machines": sorted(available_machines),
        "raw": sorted(raw),
        "forbidden_categories": sorted(forbidden_categories),
        "selected_recipes": selected,
        "required_technologies": sorted(required_technologies),
        "crafting_categories": {
            category: {
                "machine_items": sorted(
                    set(category_machines.get(category, []))
                ),
                "characters": sorted(
                    set(character_categories.get(category, []))
                ),
            }
            for category in sorted(categories)
        },
        "raw_sources": raw_sources,
        "invalid_raw": invalid_raw,
        "unresolved": sorted(set(unresolved)),
        "blocked_recipes": blocked_recipes,
        "cyclic_producers": cyclic,
    }
    used_products = set(targets)
    for step in selected:
        used_products.add(step["product"])
        if step.get("provider"):
            used_products.add(step["provider"])
        if step.get("fuel"):
            used_products.add(step["fuel"])
        used_products.update(ingredient["name"] for ingredient in step["ingredients"])
    report["forbidden_dependencies"] = sorted(forbidden_products & used_products)
    report["electric_required_paths"] = find_electric_required_paths(
        targets, selected
    )
    return report


def add_raw_bootstrap_for_execution(
    steps: list[Prototype],
    raw_inputs: dict[str, float],
    available_inputs: dict[str, float],
    initial_stock: dict[str, float],
    raw_products: set[str],
) -> dict[str, float]:
    ledger: dict[str, float] = defaultdict(float)
    for source in (raw_inputs, available_inputs, initial_stock):
        for name, amount in source.items():
            ledger[name] += amount
    remaining = [float(step["cycles"]) for step in steps]
    added: dict[str, float] = defaultdict(float)

    # Each round runs one cycle of the highest-indexed ready step. A step's
    # readiness changes only with its own remaining cycles or the ledger of
    # its inputs, so only the consumers of changed names are re-evaluated.
    inputs: list[list[tuple[str, float]]] = []
    outputs: list[list[tuple[str, float]]] = []
    consumers: dict[str, list[int]] = defaultdict(list)
    for index, step in enumerate(steps):
        divisor = 1 if transition_step(step) else float(step["cycles"])
        needs = [
            (ingredient["name"], float(ingredient["amount"]) / divisor)
            for ingredient in step["ingredients"]
        ]
        fuel = step.get("fuel")
        if fuel:
            needs.append((fuel["name"], float(fuel["amount_per_cycle"])))
        inputs.append(needs)
        outputs.append([
            (output["name"], float(output["amount"]) / divisor)
            for output in step["outputs"]
        ])
        for name in {name for name, _ in needs}:
            consumers[name].append(index)

    ready = [False] * len(steps)
    ready_heap: list[int] = []

    def refresh(indices) -> None:
        for index in indices:
            now = remaining[index] > 1e-9 and not any(
                ledger[name] + 1e-9 < amount for name, amount in inputs[index]
            )
            if now and not ready[index]:
                heapq.heappush(ready_heap, -index)
            ready[index] = now

    refresh(range(len(steps)))
    unfinished = sum(amount > 1e-9 for amount in remaining)
    while unfinished:
        while ready_heap and not ready[-ready_heap[0]]:
            heapq.heappop(ready_heap)
        if ready_heap:
            selected = -ready_heap[0]
            changed = set()
            for name, amount in inputs[selected]:
                ledger[name] -= amount
                changed.add(name)
            for name, amount in outputs[selected]:
                ledger[name] += amount
                changed.add(name)
            atomic = transition_step(steps[selected])
            remaining[selected] = 0 if atomic else remaining[selected] - 1
            if remaining[selected] <= 1e-9:
                unfinished -= 1
            affected = {selected}
            for name in changed:
                affected.update(consumers.get(name, ()))
            refresh(affected)
            continue

        candidates: list[tuple[float, str]] = []
        for index, step in enumerate(steps):
            if remaining[index] <= 1e-9:
                continue
            divisor = 1 if transition_step(step) else float(step["cycles"])
            for ingredient in step["ingredients"]:
                name = ingredient["name"]
                if name not in raw_products:
                    continue
                required = float(ingredient["amount"]) / divisor
                deficit = required - ledger[name]
                if deficit > 1e-9:
                    candidates.append((deficit, name))
        if not candidates:
            blocked = []
            for index, amount in enumerate(remaining):
                if amount <= 1e-9:
                    continue
                step = steps[index]
                divisor = 1 if transition_step(step) else float(step["cycles"])
                missing = [
                    f"{ingredient['name']} {ledger[ingredient['name']]:g}/"
                    f"{float(ingredient['amount']) / divisor:g}"
                    for ingredient in step["ingredients"]
                    if ledger[ingredient["name"]] + 1e-9
                    < float(ingredient["amount"]) / divisor
                ]
                blocked.append(f"{step['producer']} [{', '.join(missing)}]")
            raise TestFailure(
                "quantified production manifest is not executable; blocked steps: "
                + ", ".join(blocked)
            )
        deficit, name = min(candidates)
        ledger[name] += deficit
        raw_inputs[name] += deficit
        added[name] += deficit
        refresh(consumers.get(name, ()))

    return dict(sorted(added.items()))


def declared_fuels(data: Prototype, fuels: list[str]) -> dict[str, Prototype]:
    """Resolve each declared fuel to its kind, fuel value and, for items, categories and burnt result."""
    resolved = {}
    for name in fuels:
        fluid, item = data.get("fluid", {}).get(name), data.get("item", {}).get(name)
        prototype = fluid or item
        if prototype is None:
            raise TestFailure(f"fuel prototype not found: {name}")
        value = parse_energy(prototype.get("fuel_value"), "J")
        if not value:
            raise TestFailure(f"fuel has no positive fuel value: {name}")
        resolved[name] = {"kind": "fluid" if fluid else "item", "value": value,
                          "categories": [] if fluid else item.get("fuel_categories") or ["chemical"],
                          "burnt_result": None if fluid else item.get("burnt_result")}
    return resolved


def executor_fuel(executor: Prototype, fuels: dict[str, Prototype],
                  unfuelled_burners: bool) -> tuple[str, float, str | None] | None:
    """Return the declared fuel an executor burns, its value and its burnt result.

    A fluid-burning executor takes the one declared fluid fuel; a burner takes the
    one declared item fuel of a category it accepts. An energy or fuel bound prices
    its burners' energy itself, so its manifest leaves burners unfuelled.
    """
    source = executor.get("energy_source") or {}
    if source.get("type") == "fluid":
        matches = [name for name, fuel in fuels.items() if fuel["kind"] == "fluid"]
    elif source.get("type") == "burner":
        if unfuelled_burners:
            return None
        matches = [name for name, fuel in fuels.items()
                   if fuel["kind"] == "item" and set(fuel["categories"]) & set(source["fuel_categories"])]
    else:
        return None
    if len(matches) != 1:
        raise TestFailure(f"{source['type']} executor {executor['name']} requires exactly one --fuel it burns, "
                          f"declared {sorted(matches)}")
    name = matches[0]
    burnt = fuels[name]["burnt_result"] if source.get("burnt_inventory_size") else None
    return name, fuels[name]["value"], burnt


def build_production_manifest(
    data: Prototype,
    report: Prototype,
    target_quantities: dict[str, float],
    fuels: list[str],
    initial_stock: dict[str, float] | None = None,
    marginal: bool = False,
    expected: bool = False,
    unfuelled_burners: bool = False,
) -> Prototype:
    if report["unresolved"] or report["invalid_raw"]:
        raise TestFailure("cannot quantify an unresolved prerequisite graph")
    # An expected manifest prices a mean flow; every product yields its mean.
    result_amount = expected_amount if expected else deterministic_amount

    steps_by_product = {
        step["product"]: step for step in report["selected_recipes"]
    }
    demands: dict[str, float] = defaultdict(float, target_quantities)
    for step in [] if marginal else report["selected_recipes"]:
        provider = step.get("provider")
        if provider and not provider.startswith("<"):
            demands[provider] = max(demands[provider], 1)

    stock: dict[str, float] = defaultdict(float, initial_stock or {})
    deferred_surplus: dict[str, float] = defaultdict(float)
    raw_inputs: dict[str, float] = defaultdict(float)
    available_inputs: dict[str, float] = defaultdict(float)
    fuel_consumption: dict[str, float] = defaultdict(float)
    quantified_steps: list[Prototype] = []
    raw = set(report["raw"])
    available = set(report["available"])

    fuel_kinds = declared_fuels(data, fuels)
    burnt_results: dict[str, float] = defaultdict(float)
    fuel_dependency_products: set[str] = set()
    if fuels:
        pending_fuel_products = list(fuels)
        while pending_fuel_products:
            dependency = pending_fuel_products.pop()
            if dependency in fuel_dependency_products:
                continue
            fuel_dependency_products.add(dependency)
            dependency_step = steps_by_product.get(dependency)
            if dependency_step is None:
                continue
            pending_fuel_products.extend(
                ingredient["name"]
                for ingredient in dependency_step["ingredients"]
            )

    # Recipe overrides can make a consumer shallower than one of its selected
    # ingredients.  A reconvergent branch may therefore add demand after that
    # ingredient was quantified once; the stock ledger absorbs any surplus and
    # a later pass quantifies only the remaining demand.
    while demands:
        product = max(
            demands,
            key=lambda name: (
                name not in fuel_dependency_products,
                steps_by_product.get(name, {}).get("rank", 0),
                name,
            ),
        )
        requested = demands.pop(product)
        if requested <= 1e-9:
            continue
        from_stock = min(stock[product], requested)
        stock[product] -= from_stock
        required = requested - from_stock
        if required <= 1e-9:
            continue
        if product in raw:
            raw_inputs[product] += required
            continue
        if product in available:
            available_inputs[product] += required
            continue

        step = steps_by_product.get(product)
        if step is None:
            raise TestFailure(f"quantitative route has no producer for {product}")
        if step["category"] == "<spoil>":
            source = step["ingredients"][0]["name"]
            demands[source] += required
            quantified_steps.append(
                {
                    "product": product,
                    "producer": step["producer"],
                    "requested": requested,
                    "from_stock": from_stock,
                    "cycles": required,
                    "ingredients": [
                        {"type": "item", "name": source, "amount": required}
                    ],
                    "outputs": [
                        {"type": "item", "name": product, "amount": required}
                    ],
                    "spoil_ticks": step["spoil_ticks"],
                }
            )
            continue
        if step["category"] == "<burn>":
            source = step["ingredients"][0]["name"]
            demands[source] += required
            quantified_steps.append(
                {
                    "product": product,
                    "producer": step["producer"],
                    "requested": requested,
                    "from_stock": from_stock,
                    "cycles": required,
                    "ingredients": [{"type": "item", "name": source, "amount": required}],
                    "outputs": [{"type": "item", "name": product, "amount": required}],
                    "burnt_in": step["burnt_in"],
                }
            )
            continue

        product_results = [
            result for result in step["results"] if result["name"] == product
        ]
        if not product_results:
            raise TestFailure(f"selected recipe does not produce {product}")
        output_per_cycle = sum(
            result_amount(result) for result in product_results
        )
        # A line spends part of its own product on every cycle; its seed is a
        # fixed cost outside the flow.
        own_input_per_cycle = sum(
            deterministic_amount(ingredient)
            for ingredient in step["ingredients"]
            if step.get("line") and ingredient["name"] == product
        )
        output_per_cycle -= own_input_per_cycle
        if output_per_cycle <= 0:
            raise TestFailure(f"selected recipe has no positive output for {product}")

        executor = step["executor"]
        crafting_speed = float(executor["crafting_speed"])
        if crafting_speed <= 0:
            raise TestFailure(
                f"executor has nonpositive crafting speed: {executor['name']}"
            )
        seconds_per_cycle = float(step["energy_required"]) / crafting_speed
        ticks_per_cycle = math.ceil(seconds_per_cycle * 60 - 1e-12)
        energy_usage_watts = parse_energy(executor.get("energy_usage"), "W")
        energy_per_cycle_joules = (
            energy_usage_watts * seconds_per_cycle
            if energy_usage_watts is not None
            else None
        )
        energy_source = executor.get("energy_source") or {}
        fuel_per_cycle = None
        fuel = executor_fuel(executor, fuel_kinds, unfuelled_burners)
        if fuel is not None:
            fuel_name, fuel_value, burnt_result = fuel
            effectivity = float(energy_source.get("effectivity", 1))
            if effectivity <= 0 or energy_per_cycle_joules is None:
                raise TestFailure(
                    f"cannot calculate fuel for executor {executor['name']}"
                )
            fuel_per_cycle = energy_per_cycle_joules / effectivity / fuel_value

        effective_output_per_cycle = output_per_cycle
        if fuel_per_cycle is not None and product == fuel_name:
            effective_output_per_cycle -= fuel_per_cycle
            if effective_output_per_cycle <= 0:
                raise TestFailure(
                    f"fuel recipe {step['producer']} does not power itself"
                )
        cycles = math.ceil((required / effective_output_per_cycle) - 1e-12)

        result_per_cycle: dict[str, float] = defaultdict(float)
        for result in step["results"]:
            result_per_cycle[result["name"]] += result_amount(result)

        ingredients = []
        catalyst_products: set[str] = set()
        for ingredient in step["ingredients"]:
            amount_per_cycle = deterministic_amount(ingredient)
            amount = amount_per_cycle * cycles
            ingredients.append(
                {
                    "type": ingredient.get("type", "item"),
                    "name": ingredient["name"],
                    "amount": amount,
                }
            )
            if step.get("line") and ingredient["name"] == product:
                stock[product] -= amount
                continue
            returned_per_cycle = result_per_cycle.get(ingredient["name"], 0)
            if returned_per_cycle > 0:
                reusable = min(amount_per_cycle, returned_per_cycle)
                demands[ingredient["name"]] += (
                    amount - reusable * (cycles - 1)
                )
                deferred_surplus[ingredient["name"]] += (
                    returned_per_cycle * cycles - reusable * (cycles - 1)
                )
                catalyst_products.add(ingredient["name"])
            else:
                demands[ingredient["name"]] += amount

        outputs = []
        for result in step["results"]:
            amount = result_amount(result) * cycles
            outputs.append(
                {
                    "type": result.get("type", "item"),
                    "name": result["name"],
                    "amount": amount,
                }
            )
            if result["name"] not in catalyst_products:
                stock[result["name"]] += amount
        stock[product] -= required
        if fuel_per_cycle is not None:
            total_fuel = fuel_per_cycle * cycles
            fuel_consumption[fuel_name] += total_fuel
            if product == fuel_name:
                stock[product] -= total_fuel
            else:
                demands[fuel_name] += total_fuel
            # A burner with a burnt slot returns one burnt result per burned fuel item.
            if burnt_result is not None:
                stock[burnt_result] += total_fuel
                burnt_results[burnt_result] += total_fuel

        quantified_steps.append(
            {
                "product": product,
                "producer": step["producer"],
                "requested": requested,
                "from_stock": from_stock,
                "cycles": cycles,
                "ingredients": ingredients,
                "outputs": outputs,
                "executor": executor,
                "seconds_per_cycle": seconds_per_cycle,
                "ticks_per_cycle": ticks_per_cycle,
                "total_ticks_single_executor": ticks_per_cycle * cycles,
                "energy_per_cycle_joules": energy_per_cycle_joules,
                "fuel": (
                    {
                        "name": fuel_name,
                        "amount_per_cycle": fuel_per_cycle,
                        "total_amount": fuel_per_cycle * cycles,
                        "burnt_result": burnt_result,
                    }
                    if fuel_per_cycle is not None
                    else None
                ),
                "heat": (
                    {
                        "minimum_working_temperature": energy_source.get(
                            "minimum_working_temperature"
                        ),
                        "maximum_temperature": energy_source.get(
                            "maximum_temperature"
                        ),
                        "energy_per_cycle_joules": energy_per_cycle_joules,
                    }
                    if energy_source.get("type") == "heat"
                    else None
                ),
            }
        )

    for name, amount in deferred_surplus.items():
        stock[name] += amount

    # Spoilage needs no machine and burning releases energy. Every other step
    # spends its executor's energy.
    machine_energy_joules = 0.0
    unpriced_energy_steps: list[str] = []
    for step in quantified_steps:
        if transition_step(step):
            continue
        if step["energy_per_cycle_joules"] is None:
            unpriced_energy_steps.append(step["producer"])
        else:
            machine_energy_joules += step["energy_per_cycle_joules"] * step["cycles"]

    bootstrap_raw_inputs = {} if marginal else add_raw_bootstrap_for_execution(
        quantified_steps,
        raw_inputs,
        available_inputs,
        initial_stock or {},
        raw,
    )
    for name, amount in bootstrap_raw_inputs.items():
        stock[name] += amount

    return {
        "targets": target_quantities,
        "initial_stock": dict(sorted((initial_stock or {}).items())),
        "steps": quantified_steps,
        "raw_inputs": dict(sorted(raw_inputs.items())),
        "bootstrap_raw_inputs": bootstrap_raw_inputs,
        "available_inputs": dict(sorted(available_inputs.items())),
        "fuel_consumption": dict(sorted(fuel_consumption.items())),
        "burnt_results": dict(sorted(burnt_results.items())),
        "machine_energy_joules": machine_energy_joules,
        "unpriced_energy_steps": sorted(set(unpriced_energy_steps)),
        "surplus": {
            name: amount
            for name, amount in sorted(stock.items())
            if amount > 1e-9
        },
    }


def energy_bound(
    data: Prototype, manifest: Prototype, target_quantities: dict[str, float]
) -> Prototype:
    """Compare the machine energy of a manifest with the fuel value it yields."""
    if manifest["unpriced_energy_steps"]:
        raise TestFailure(
            "energy bound needs executor energy for: "
            + ", ".join(manifest["unpriced_energy_steps"])
        )
    target_fuel_value = 0.0
    for name, quantity in sorted(target_quantities.items()):
        fuel_value = parse_energy(
            data.get("item", {}).get(name, {}).get("fuel_value"), "J"
        )
        if not fuel_value:
            raise TestFailure(f"energy bound target has no fuel value: {name}")
        target_fuel_value += fuel_value * quantity
    return {
        "machine_energy_joules": manifest["machine_energy_joules"],
        "target_fuel_value_joules": target_fuel_value,
        "holds": manifest["machine_energy_joules"] > target_fuel_value,
    }


def fuel_bound(
    data: Prototype, manifest: Prototype, target_quantities: dict[str, float]
) -> Prototype:
    """Compare the fuel value of the targets with the fuel their machines burn."""
    if manifest["unpriced_energy_steps"]:
        raise TestFailure(
            "fuel bound needs executor energy for: "
            + ", ".join(manifest["unpriced_energy_steps"])
        )
    categories: set[str] = set()
    target_fuel_value = 0.0
    for name, quantity in sorted(target_quantities.items()):
        item = data.get("item", {}).get(name, {})
        fuel_value = parse_energy(item.get("fuel_value"), "J")
        if not fuel_value:
            raise TestFailure(f"fuel bound target has no fuel value: {name}")
        categories.update(item.get("fuel_categories") or ["chemical"])
        target_fuel_value += fuel_value * quantity
    burned = 0.0
    for step in manifest["steps"]:
        if transition_step(step):
            continue
        source = step["executor"]["energy_source"]
        if source["type"] != "burner" or not categories & set(source["fuel_categories"]):
            raise TestFailure(
                f"fuel bound step {step['producer']} does not burn the target fuel"
            )
        burned += step["energy_per_cycle_joules"] * step["cycles"] / source["effectivity"]
    return {
        "burned_fuel_joules": burned,
        "target_fuel_value_joules": target_fuel_value,
        "holds": target_fuel_value > burned,
    }


def print_human(report: Prototype, compact: bool = False) -> None:
    print("Targets: " + ", ".join(report["targets"]))
    forbidden = ", ".join(report["forbidden_categories"]) or "none"
    print("Forbidden crafting categories: " + forbidden)
    print("Forbidden dependencies: " + (", ".join(report.get("forbidden_dependencies", [])) or "none"))
    print(f"Selected production steps: {len(report['selected_recipes'])}")
    for step in ([] if compact else report["selected_recipes"]):
        ingredients = ", ".join(
            ingredient["name"] for ingredient in step["ingredients"]
        ) or "none"
        print(
            f"  {step['product']} <- {step['producer']} "
            f"[{step['category']} via {step.get('provider', 'n/a')}] ({ingredients})"
        )

    print(f"\nCrafting categories: {len(report['crafting_categories'])}")
    for category, providers in ({} if compact else report["crafting_categories"]).items():
        machines = ", ".join(providers["machine_items"]) or "none"
        characters = ", ".join(providers["characters"]) or "none"
        print(f"  {category}: machines={machines}; characters={characters}")

    print("\nRequired technologies beyond assumptions:")
    for technology in report["required_technologies"]:
        print(f"  {technology}")
    if not report["required_technologies"]:
        print("  none")

    print("\nExtracted/raw boundaries:")
    for product, sources in sorted(report["raw_sources"].items()):
        print(f"  {product}: {', '.join(sources)}")
    if not report["raw_sources"]:
        print("  none")

    print("\nUnresolved products:")
    for product in report["unresolved"]:
        print(f"  {product}")
    if not report["unresolved"]:
        print("  none")
    for product, rejected in report["cyclic_producers"].items():
        loops = ", ".join(f"{entry['producer']} needs {entry['input']}" for entry in rejected)
        print(f"  {product} closes a loop: {loops}")

    print("\nInvalid declared raw products:")
    for product in report["invalid_raw"]:
        print(f"  {product}")
    if not report["invalid_raw"]:
        print("  none")

    print("\nElectric-required paths:")
    if compact:
        print(f"  {len(report['electric_required_paths'])} paths (omit --compact for details)")
    for match in ([] if compact else report["electric_required_paths"]):
        chain = [match["target"]]
        chain.extend(edge["dependency"] for edge in match["path"])
        print(
            f"  {' -> '.join(chain)}: {match['producer']} "
            f"requires {match['executor']}"
        )
    if not compact and not report["electric_required_paths"]:
        print("  none")

    manifest = report.get("production_manifest")
    if manifest is not None:
        print("\nProduction manifest:")
        for step in manifest["steps"]:
            if "spoil_ticks" in step:
                print(
                    f"  {step['product']}: spoil {step['ingredients'][0]['amount']:g} "
                    f"{step['ingredients'][0]['name']} for {step['spoil_ticks']} ticks"
                )
                continue
            if "burnt_in" in step:
                print(
                    f"  {step['product']}: burn {step['ingredients'][0]['amount']:g} "
                    f"{step['ingredients'][0]['name']} in {step['burnt_in']}"
                )
                continue
            inputs = ", ".join(
                f"{entry['amount']:g} {entry['name']}"
                for entry in step["ingredients"]
            ) or "none"
            outputs = ", ".join(
                f"{entry['amount']:g} {entry['name']}"
                for entry in step["outputs"]
            ) or "none"
            fuel = step.get("fuel")
            fuel_text = (
                f"; fuel={fuel['total_amount']:g} {fuel['name']}"
                if fuel is not None
                else ""
            )
            heat = step.get("heat")
            heat_text = (
                "; heat="
                f"{heat['minimum_working_temperature']}.."
                f"{heat['maximum_temperature']} C, "
                f"{heat['energy_per_cycle_joules']:g} J/cycle"
                if heat is not None
                else ""
            )
            print(
                f"  {step['product']}: {step['cycles']} x {step['producer']} "
                f"on {step['executor']['name']} "
                f"({step['total_ticks_single_executor']} ticks); "
                f"inputs={inputs}; outputs={outputs}{fuel_text}{heat_text}"
            )
        for boundary in (
            "initial_stock",
            "raw_inputs",
            "available_inputs",
            "fuel_consumption",
            "surplus",
        ):
            values = ", ".join(
                f"{amount:g} {name}"
                for name, amount in manifest[boundary].items()
            ) or "none"
            print(f"  {boundary}: {values}")
        print(f"  machine_energy_joules: {manifest['machine_energy_joules']:g}")
        unpriced = ", ".join(manifest["unpriced_energy_steps"]) or "none"
        print(f"  unpriced_energy_steps: {unpriced}")
    bound = report.get("energy_bound")
    if bound is not None:
        print(
            "Energy bound: machine energy "
            f"{bound['machine_energy_joules']:g} J against target fuel value "
            f"{bound['target_fuel_value_joules']:g} J"
        )
    bound = report.get("fuel_bound")
    if bound is not None:
        print(
            "Fuel bound: target fuel value "
            f"{bound['target_fuel_value_joules']:g} J against burned fuel "
            f"{bound['burned_fuel_joules']:g} J"
        )


def print_dependency_paths(report: Prototype) -> None:
    matches = {
        (match["target"], match["dependency"]): match
        for match in report["matches"]
    }
    print("Dependency paths:")
    for target in report["targets"]:
        for dependency in report["dependencies"]:
            match = matches.get((target, dependency))
            if match is None:
                print(f"  {target} -> {dependency}: no")
                continue
            print(f"  {target} -> {dependency}: yes")
            if not match["path"]:
                print(f"    {target} is {dependency}")
                continue
            for edge in match["path"]:
                print(
                    f"    {edge['product']} --{edge['producer']}--> "
                    f"{edge['ingredient']}"
                )


def parse_arguments(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Trace item prerequisites through resolved Factorio prototypes.",
        fromfile_prefix_chars="@",
    )
    parser.add_argument(
        "targets", nargs="*", metavar="ITEM[=COUNT]", type=parse_target
    )
    parser.add_argument("--compact", action="store_true",
                        help="omit step, executor, and electric-path details from text reports")
    parser.add_argument("--data-raw", type=Path)
    parser.add_argument("--mod-under-test", type=Path, default=Path(__file__).resolve().parents[1] / "nullius-star")
    parser.add_argument(
        "--prototype-overlay",
        type=Path,
        help="add planned prototypes without replacing resolved prototypes",
    )
    parser.add_argument("--factorio", type=Path, default=default_factorio())
    parser.add_argument(
        "--dependency-mod-directory", type=Path, default=default_dependency_mods()
    )
    parser.add_argument("--timeout-seconds", type=int, default=300)
    parser.add_argument("--technology", action="append", default=[])
    parser.add_argument("--available", action="append", default=[])
    parser.add_argument(
        "--raw",
        action="append",
        default=[],
        help="item or fluid accepted from a natural minable prototype",
    )
    parser.add_argument(
        "--available-machine",
        action="append",
        default=[],
        help="machine item available for recipe execution but not as an item input",
    )
    parser.add_argument(
        "--executor",
        type=parse_name_assignment,
        action="append",
        default=[],
        metavar="CATEGORY=ENTITY",
        help="select the exact runtime entity for a crafting category",
    )
    parser.add_argument(
        "--recipe",
        type=parse_name_assignment,
        action="append",
        default=[],
        metavar="PRODUCT=RECIPE",
        help="select an exact producer when a product has multiple routes",
    )
    parser.add_argument(
        "--recipe-executor",
        type=parse_name_assignment,
        action="append",
        default=[],
        metavar="RECIPE=ENTITY",
        help="run one recipe on an exact entity instead of its category executor",
    )
    parser.add_argument(
        "--craft",
        action="append",
        default=[],
        metavar="RECIPE",
        help=(
            "require one batch of a recipe to be craftable at the boundary "
            "without selecting it as the producer of its products"
        ),
    )
    parser.add_argument(
        "--machine-category",
        action="append",
        default=[],
        metavar="CATEGORY",
        help="require a placeable machine even when a character can craft the category",
    )
    parser.add_argument(
        "--forbid-category",
        action="append",
        default=[],
        metavar="CATEGORY",
        help="exclude a crafting category unavailable at the campaign boundary",
    )
    parser.add_argument(
        "--fuel",
        action="append",
        default=[],
        help="fuel burned in --manifest mode: one fluid for fluid-burning executors, "
        "and one item per fuel category burners accept",
    )
    parser.add_argument(
        "--marginal",
        action="store_true",
        help=(
            "price --manifest targets as a per-unit material flow: omit machine "
            "construction and the execution-order check"
        ),
    )
    parser.add_argument(
        "--stock",
        type=parse_assignment,
        action="append",
        default=[],
        metavar="ITEM=COUNT",
        help="finite starting stock consumed before production is expanded",
    )
    parser.add_argument(
        "--manifest",
        action="store_true",
        help="calculate exact batches, inputs, outputs, ticks, fuel, and heat",
    )
    parser.add_argument(
        "--surface-property", type=parse_assignment, action="append", default=[]
    )
    parser.add_argument(
        "--require-no-additional-technologies",
        action="store_true",
        help="fail if the selected route needs technology outside --technology",
    )
    parser.add_argument(
        "--require-no-electricity",
        action="store_true",
        help="fail if any selected production step requires an electric executor",
    )
    parser.add_argument(
        "--require-energy-above-fuel-value",
        action="store_true",
        help="in --manifest mode, fail unless the machines spend more energy than "
        "the fuel value of the targets",
    )
    parser.add_argument(
        "--require-fuel-value-above-energy",
        action="store_true",
        help="in --manifest mode, fail unless the targets hold more fuel value than "
        "their burner machines burn",
    )
    parser.add_argument(
        "--expected",
        action="store_true",
        help="in --marginal mode, price every product at its mean yield",
    )
    parser.add_argument(
        "--line",
        type=parse_name_assignment,
        action="append",
        default=[],
        metavar="PRODUCT=RECIPE",
        help="in --marginal mode, grow PRODUCT with RECIPE from its own stock; a "
        "--craft recipe must seed it",
    )
    parser.add_argument("--forbid-product", action="append", default=[], metavar="ITEM_OR_FLUID",
                        help="fail if a selected recipe or executor requires this product")
    parser.add_argument("--json", action="store_true", dest="json_output")
    parser.add_argument(
        "--describe-recipe",
        action="append",
        default=[],
        metavar="RECIPE",
        help="describe an exact resolved recipe prototype without tracing it",
    )
    parser.add_argument(
        "--describe-product",
        action="append",
        default=[],
        metavar="ITEM",
        help="describe every resolved recipe that produces an item or fluid",
    )
    parser.add_argument(
        "--describe-consumers",
        action="append",
        default=[],
        metavar="ITEM",
        help="describe every resolved recipe that consumes an item or fluid",
    )
    parser.add_argument(
        "--describe-research-closure",
        action="append",
        default=[],
        metavar="TECHNOLOGY",
        help=(
            "total the research packs and lab time of a technology and its "
            "whole prerequisite closure"
        ),
    )
    parser.add_argument(
        "--describe-technology",
        action="append",
        default=[],
        metavar="TECHNOLOGY",
        help=(
            "describe a resolved technology's prerequisites, direct dependents, "
            "cost, trigger, and effects"
        ),
    )
    parser.add_argument(
        "--describe-placeable-prefix",
        metavar="PREFIX",
        help=(
            "describe every resolved placeable entity whose name starts with PREFIX"
        ),
    )
    parser.add_argument(
        "--find-dependency",
        action="append",
        default=[],
        metavar="ITEM",
        help=(
            "find shortest recursive ingredient paths from each target to ITEM "
            "using recipes available at the declared technology and surface boundary"
        ),
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None, *, resolved_data: Prototype | None = None) -> int:
    args = parse_arguments(argv)
    run_directory: Path | None = None
    try:
        if resolved_data is None:
            data, run_directory = dump_resolved_data(args)
        elif args.prototype_overlay:
            data = {kind: prototypes.copy() for kind, prototypes in resolved_data.items()}
        else:
            data = resolved_data
        merge_prototype_overlay(data, args.prototype_overlay)
        if (
            args.describe_recipe
            or args.describe_product
            or args.describe_consumers
            or args.describe_technology
            or args.describe_research_closure
            or args.describe_placeable_prefix is not None
        ):
            if args.targets:
                raise TestFailure(
                    "prototype inspection cannot be combined with prerequisite targets"
                )
            inspection_modes = sum(
                bool(values)
                for values in (
                    args.describe_recipe,
                    args.describe_product,
                    args.describe_consumers,
                    args.describe_technology,
                    args.describe_research_closure,
                    args.describe_placeable_prefix is not None,
                )
            )
            if inspection_modes != 1:
                raise TestFailure(
                    "choose exactly one prototype inspection mode"
                )
            if args.describe_recipe:
                descriptions = describe_recipes(data, args.describe_recipe)
            elif args.describe_product:
                descriptions = describe_products(data, args.describe_product)
            elif args.describe_consumers:
                descriptions = describe_consumers(data, args.describe_consumers)
            elif args.describe_research_closure:
                descriptions = describe_research_closures(
                    data, args.describe_research_closure
                )
            elif args.describe_placeable_prefix is not None:
                descriptions = describe_placeable_entities(
                    data, args.describe_placeable_prefix
                )
            else:
                descriptions = describe_technologies(
                    data, args.describe_technology
                )
            if args.json_output:
                print(json.dumps(descriptions, indent=2, sort_keys=True))
            elif args.describe_placeable_prefix is not None:
                for entity in descriptions:
                    categories = entity["crafting_categories"] or entity[
                        "resource_categories"
                    ]
                    print(
                        f"{entity['name']}: {entity['prototype_type']} "
                        f"[{entity['energy_source_type'] or 'passive'}]"
                    )
                    print("  items: " + ", ".join(entity["place_items"]))
                    print("  categories: " + (", ".join(categories) or "none"))
                    print(
                        f"  energy: {entity['energy_usage'] or 'none'}; "
                        f"drain: {entity['drain'] or 'none'}"
                    )
                    print("  collision box: " + json.dumps(entity["collision_box"]))
                    for speed in ("crafting_speed", "mining_speed"):
                        if entity[speed] is not None:
                            print(f"  {speed.replace('_', ' ')}: {entity[speed]}")
            elif args.describe_research_closure:
                for closure in descriptions:
                    print(f"{closure['name']}:")
                    print(f"  technologies: {len(closure['technologies'])}")
                    print(f"  triggered: {len(closure['triggered_technologies'])}")
                    checkpoints = [name for name in closure["technologies"]
                                   if name.startswith("nullius-checkpoint-")]
                    print(f"  checkpoints: {', '.join(checkpoints) or 'none'}")
                    print(f"  lab seconds: {closure['lab_seconds']:g}")
                    for pack, units in closure["pack_units"].items():
                        print(f"  {pack}: {units:g}")
            elif args.describe_technology:
                for technology in descriptions:
                    prerequisites = ", ".join(technology["prerequisites"])
                    print(f"{technology['name']}:")
                    print(f"  prerequisites: {prerequisites or 'none'}")
                    dependents = ", ".join(technology["dependents"])
                    print(f"  dependents: {dependents or 'none'}")
                    print(
                        "  unit: "
                        + json.dumps(technology["unit"], sort_keys=True)
                    )
                    print(
                        "  research_trigger: "
                        + json.dumps(
                            technology["research_trigger"], sort_keys=True
                        )
                    )
                    print(
                        "  effects: "
                        + json.dumps(technology["effects"], sort_keys=True)
                    )
            elif args.describe_product or args.describe_consumers:
                for product in descriptions:
                    print(f"{product['name']}:")
                    recipes = product.get("producers", product.get("consumers", []))
                    if not recipes:
                        label = "producers" if args.describe_product else "consumers"
                        print(f"  {label}: none")
                    for recipe in recipes:
                        print(
                            f"  {recipe['name']}: {recipe['energy_required']:g}s "
                            f"[{','.join(recipe['categories'])}]"
                        )
                        if args.describe_consumers and not args.compact:
                            print(
                                f"    consumption: {recipe['input_amount']:g} in, "
                                f"{recipe['returned_amount']:g} returned, "
                                f"{recipe['net_consumption']:g} net"
                            )
                            executors = ", ".join(
                                f"{executor['name']}"
                                f"[{executor['energy_source_type'] or executor['kind']}]"
                                for executor in recipe["executors"]
                            )
                            print(f"    executors: {executors or 'none'}")
                            print(
                                "    electricity_required: "
                                + (
                                    "unknown"
                                    if recipe["electricity_required"] is None
                                    else str(recipe["electricity_required"]).lower()
                                )
                            )
                        print(
                            "    inputs: "
                            + ", ".join(
                                f"{entry.get('amount', 1):g} {entry['name']}"
                                for entry in recipe["ingredients"]
                            )
                        )
                        print(
                            "    outputs: "
                            + ", ".join(product_text(entry) for entry in recipe["results"])
                        )
                        unlocks = ", ".join(recipe["unlock_technologies"])
                        if not unlocks:
                            unlocks = "enabled" if recipe["enabled"] else "none"
                        print(f"    unlocks: {unlocks}")
            else:
                for recipe in descriptions:
                    print(
                        f"{recipe['name']}: {recipe['energy_required']:g}s "
                        f"[{','.join(recipe['categories'])}]"
                    )
                    print(
                        "  inputs: "
                        + ", ".join(
                            f"{entry.get('amount', 1):g} {entry['name']}"
                            for entry in recipe["ingredients"]
                        )
                    )
                    print(
                        "  outputs: "
                        + ", ".join(product_text(entry) for entry in recipe["results"])
                    )
            return 0
        if not args.targets and not args.craft:
            raise TestFailure(
                "provide at least one prerequisite target or prototype inspection"
            )
        if args.craft and (args.manifest or args.find_dependency):
            raise TestFailure("--craft cannot be combined with --manifest or --find-dependency")
        target_quantities: dict[str, float] = defaultdict(float)
        target_names: list[str] = []
        for target_name, target_count in args.targets:
            if target_name not in target_quantities:
                target_names.append(target_name)
            target_quantities[target_name] += target_count
        if args.manifest:
            target_names += [fuel for fuel in args.fuel if fuel not in target_names]
        args.targets = target_names
        if args.find_dependency:
            report = find_dependency_paths(data, args, args.find_dependency)
            if args.json_output:
                print(json.dumps(report, indent=2, sort_keys=True))
            else:
                print_dependency_paths(report)
            return 0
        if args.expected and not (args.manifest and args.marginal):
            raise TestFailure("--expected requires --manifest --marginal")
        if args.line and not (args.manifest and args.marginal):
            raise TestFailure("--line requires --manifest --marginal")
        if args.require_energy_above_fuel_value and args.require_fuel_value_above_energy:
            raise TestFailure("energy bounds in both directions cannot both hold")
        report = analyze(data, args)
        if args.manifest:
            initial_stock: dict[str, float] = defaultdict(float)
            for stock_name, stock_count in args.stock:
                if not math.isfinite(stock_count) or stock_count <= 0:
                    raise TestFailure(
                        f"initial stock must be finite and positive: {stock_name}"
                    )
                initial_stock[stock_name] += stock_count
            report["production_manifest"] = build_production_manifest(
                data,
                report,
                dict(target_quantities),
                args.fuel,
                dict(initial_stock),
                args.marginal,
                args.expected,
                args.require_energy_above_fuel_value or args.require_fuel_value_above_energy,
            )
        if args.require_energy_above_fuel_value:
            if not args.manifest:
                raise TestFailure("--require-energy-above-fuel-value requires --manifest")
            report["energy_bound"] = energy_bound(
                data, report["production_manifest"], dict(target_quantities)
            )
        if args.require_fuel_value_above_energy:
            if not args.manifest:
                raise TestFailure("--require-fuel-value-above-energy requires --manifest")
            report["fuel_bound"] = fuel_bound(
                data, report["production_manifest"], dict(target_quantities)
            )
        if args.json_output:
            print(json.dumps(report, indent=2, sort_keys=True))
        else:
            print_human(report, compact=args.compact)
        failed_technology_contract = (
            args.require_no_additional_technologies
            and bool(report["required_technologies"])
        )
        failed_electricity_contract = (
            args.require_no_electricity
            and bool(report["electric_required_paths"])
        )
        return (
            1
            if report["unresolved"]
            or report["invalid_raw"]
            or report["forbidden_dependencies"]
            or failed_technology_contract
            or failed_electricity_contract
            or (args.require_energy_above_fuel_value
                and not report["energy_bound"]["holds"])
            or (args.require_fuel_value_above_energy
                and not report["fuel_bound"]["holds"])
            else 0
        )
    except (TestFailure, OSError, json.JSONDecodeError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 2
    finally:
        if run_directory is not None:
            shutil.rmtree(run_directory)


if __name__ == "__main__":
    raise SystemExit(main())
