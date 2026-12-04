"""Normalize supported Factorio prototype schemas at the analysis boundary."""

import math

from run_factorio_tests import TestFailure


def recipe_categories(recipe):
    """Return alternative executor categories, not a single preferred category."""
    if "categories" in recipe:
        if "category" in recipe or "additional_categories" in recipe:
            raise TestFailure("recipe mixes 2.0 and 2.1 category fields")
        values = recipe["categories"]
    else:
        additional = recipe.get("additional_categories", [])
        if not isinstance(additional, list):
            raise TestFailure("additional_categories must be a list of names")
        values = [recipe.get("category", "crafting"), *additional]
    if not isinstance(values, list) or not values or any(not isinstance(v, str) or not v for v in values):
        raise TestFailure("recipe categories must be a nonempty list of names")
    return tuple(dict.fromkeys(values))


def _product_probabilities(entry):
    if "probability" in entry and "independent_probability" in entry:
        raise TestFailure("product mixes probability and independent_probability")
    shared = entry.get("shared_probability", {"min": 0, "max": 1})
    if not isinstance(shared, dict) or set(shared) != {"min", "max"}:
        raise TestFailure("shared_probability must contain min and max")
    probability = entry.get("independent_probability", entry.get("probability", 1))
    for value in (probability, shared["min"], shared["max"]):
        if (isinstance(value, bool) or not isinstance(value, (int, float))
                or not math.isfinite(value) or not 0 <= value <= 1):
            raise TestFailure("product probability must be finite and between 0 and 1")
    if shared["min"] > shared["max"]:
        raise TestFailure("shared_probability min must not exceed max")
    return probability, shared["min"], shared["max"]


def deterministic_product(entry):
    """Report whether both probability rolls always give the product."""
    return _product_probabilities(entry) == (1, 0, 1)


def product_amount_bounds(entry):
    """Return possible quantities when the product's probability rolls succeed."""
    if "amount" in entry:
        low = high = entry["amount"]
    else:
        low = entry["amount_min"]
        high = max(low, entry["amount_max"])
    extra = entry.get("extra_count_fraction", 0)
    if not 0 <= extra <= 1:
        raise TestFailure("extra_count_fraction must be between 0 and 1")
    return low + (extra == 1), high + (extra > 0)


def expected_amount(entry):
    """Return the mean quantity one craft gives, with every probability roll applied."""
    if "amount" in entry:
        mean = entry["amount"]
    else:
        mean = (entry["amount_min"] + max(entry["amount_min"], entry["amount_max"])) / 2
    extra = entry.get("extra_count_fraction", 0)
    if not 0 <= extra <= 1:
        raise TestFailure("extra_count_fraction must be between 0 and 1")
    probability, low, high = _product_probabilities(entry)
    return probability * (high - low) * (mean + extra)


def product_text(entry):
    """Format a result as its amount or range, extra count chance and probability rolls."""
    if "amount" in entry:
        text = f"{entry['amount']:g}"
    else:
        text = f"{entry['amount_min']:g}-{max(entry['amount_min'], entry['amount_max']):g}"
    extra = entry.get("extra_count_fraction", 0)
    if extra:
        text += f" (+1 at {extra:g})"
    probability, low, high = _product_probabilities(entry)
    if probability != 1:
        text += f" at {probability:g}"
    if (low, high) != (0, 1):
        text += f" shared {low:g}-{high:g}"
    return f"{text} {entry['name']}"


def possible_product(entry):
    """Report whether a craft or mining operation can give a positive quantity."""
    probability, low, high = _product_probabilities(entry)
    return probability > 0 and low < high and product_amount_bounds(entry)[1] > 0
