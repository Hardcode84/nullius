#!/usr/bin/env python3
"""Unit tests for the Factorio-backed prototype locale audit."""

from __future__ import annotations

from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

from check_factorio_locale import (
    LocaleEntry,
    audit_locale,
    collect_locale_references,
    collect_source_locale_references,
    default_locale_key,
    prototype_type_domains,
    parse_locale_catalog,
    recipe_uses_product_name,
    requires_resolved_name,
    resolved_prototype_tables,
    strip_lua_comments,
    visible_in_ui,
)


class CheckFactorioLocaleTest(unittest.TestCase):
    def test_parses_catalogue_with_locations(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            locale = Path(temporary)
            path = locale / "items.cfg"
            path.write_text(
                "root=Root\n; comment\n[item-name]\nnullius-a=Alpha=Beta\n",
                encoding="utf-8",
            )

            entries = parse_locale_catalog(locale)

        self.assertEqual(entries["item-name.nullius-a"].path, path)
        self.assertEqual(entries["root"].line, 1)
        self.assertEqual(entries["item-name.nullius-a"].line, 4)
        self.assertEqual(entries["item-name.nullius-a"].value, "Alpha=Beta")

    def test_collects_nested_localised_string_keys(self) -> None:
        references = collect_locale_references(
            {
                "localised_name": [
                    "",
                    ["item-name.nullius-a"],
                    " ",
                    ["recipe-name.nullius-format", ["fluid-name.nullius-water"]],
                ]
            }
        )

        self.assertEqual(
            set(references),
            {
                "item-name.nullius-a",
                "recipe-name.nullius-format",
                "fluid-name.nullius-water",
            },
        )

    def test_collects_source_references_but_not_comments(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "optional.lua").write_text(
                '-- {"item-name.nullius-commented"}\n'
                'local name = {"item-name.nullius-optional"}\n'
                'local technology = "nullius-optional-2"\n'
                '--[[ {"item-name.nullius-block-commented"} ]]\n',
                encoding="utf-8",
            )

            references = collect_source_locale_references(
                root,
                {
                    "item-name.nullius-optional",
                    "technology-name.nullius-optional",
                },
            )

        self.assertIn("item-name.nullius-optional", references)
        self.assertIn("technology-name.nullius-optional", references)
        self.assertNotIn("item-name.nullius-commented", references)
        self.assertNotIn("item-name.nullius-block-commented", references)
        self.assertTrue(references["item-name.nullius-optional"][0].endswith(":2"))

    def test_comment_stripping_preserves_newlines_and_string_dashes(self) -> None:
        source = 'local key = "item-name.nullius--active" -- comment\n--[[x\ny]]\n'
        stripped = strip_lua_comments(source)

        self.assertIn('"item-name.nullius--active"', stripped)
        self.assertEqual(stripped.count("\n"), source.count("\n"))

    def test_source_directory_links_and_cycles(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            staged = root / "staged"
            staged.mkdir()
            source = root / "source"
            (source / "nested").mkdir(parents=True)
            (source / "nested/optional.lua").write_text(
                'local name = {"item-name.nullius-optional"}\n', encoding="utf-8"
            )
            (staged / "prototypes").symlink_to(source, target_is_directory=True)
            (staged / "repeated").symlink_to(source, target_is_directory=True)
            (source / "nested/back").symlink_to(staged, target_is_directory=True)
            (staged / "data.lua").symlink_to(root / "entry.lua")
            (root / "entry.lua").write_text(
                'local name = {"recipe-name.nullius-entry"}\n', encoding="utf-8"
            )

            references = collect_source_locale_references(staged)

            self.assertEqual(references, {
                "item-name.nullius-optional": [str(staged / "prototypes/nested/optional.lua") + ":1"],
                "recipe-name.nullius-entry": [str(staged / "data.lua") + ":1"],
            })

    def test_source_broken_link_fails(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "prototypes").symlink_to(root / "missing", target_is_directory=True)
            with self.assertRaises(FileNotFoundError):
                collect_source_locale_references(root)

    def test_discards_non_prototype_tables(self) -> None:
        tables = resolved_prototype_tables(
            {
                "item": {
                    "nullius-a": {
                        "type": "item",
                        "name": "nullius-a",
                    }
                },
                "utility-constants": {"default": {"type": "utility-constants"}},
            }
        )

        self.assertEqual(set(tables), {"item"})

    def test_recipe_name_follows_factorio_product_rules(self) -> None:
        same_product = {
            "results": [{"type": "item", "name": "nullius-a", "amount": 1}]
        }
        alternate_product = {
            "results": [{"type": "item", "name": "nullius-a", "amount": 1}]
        }
        self.assertTrue(recipe_uses_product_name("nullius-a", same_product))
        self.assertFalse(
            requires_resolved_name("nullius-a", same_product, "recipe")
        )
        self.assertFalse(
            recipe_uses_product_name("nullius-a-vulcanus", alternate_product)
        )
        self.assertTrue(
            requires_resolved_name(
                "nullius-a-vulcanus", alternate_product, "recipe"
            )
        )
        self.assertTrue(
            requires_resolved_name(
                "nullius-a",
                {"main_product": "", "results": same_product["results"]},
                "recipe",
            )
        )
        self.assertFalse(
            requires_resolved_name(
                "nullius-a",
                {
                    "main_product": "nullius-a",
                    "results": [
                        {"name": "nullius-a"},
                        {"name": "nullius-byproduct"},
                    ],
                },
                "recipe",
            )
        )
        self.assertTrue(
            requires_resolved_name(
                "nullius-a",
                {"results": [{"name": "a"}, {"name": "b"}]},
                "recipe",
            )
        )
        self.assertTrue(
            requires_resolved_name(
                "nullius-a",
                {"localised_name": ["recipe-name.nullius-a"]},
                "recipe",
            )
        )
        self.assertTrue(requires_resolved_name("nullius-a", {}, "item"))

    def test_disabled_technology_is_not_visible(self) -> None:
        self.assertFalse(visible_in_ui({"enabled": False}, "technology"))
        self.assertTrue(visible_in_ui({"enabled": False}, "recipe"))

    def test_numbered_technology_uses_base_locale_key(self) -> None:
        self.assertEqual(
            default_locale_key(
                "technology-name",
                "nullius-actuation-3",
                "technology",
            ),
            "technology-name.nullius-actuation",
        )
        self.assertEqual(
            default_locale_key(
                "technology-name",
                "nullius-example-3",
                "technology",
            ),
            "technology-name.nullius-example",
        )

    def test_maps_factorio_prototype_inheritance_to_locale_domains(self) -> None:
        self.assertEqual(
            prototype_type_domains(
                {
                    "prototypes": [
                        {
                            "name": "EntityPrototype",
                            "parent": "Prototype",
                            "abstract": True,
                        },
                        {
                            "name": "MachinePrototype",
                            "typename": "machine",
                            "parent": "EntityPrototype",
                        },
                        {
                            "name": "RecipePrototype",
                            "typename": "recipe",
                            "parent": "Prototype",
                        },
                        {
                            "name": "CustomInputPrototype",
                            "typename": "custom-input",
                            "parent": "Prototype",
                        },
                    ]
                }
            ),
            {
                "machine": "entity",
                "recipe": "recipe",
                "bool-setting": "mod-setting",
                "double-setting": "mod-setting",
                "int-setting": "mod-setting",
                "string-setting": "mod-setting",
            },
        )

    def test_surface_property_needs_its_unit_key(self) -> None:
        data_raw = {"surface-property": {
            "nullius-default-unit": {"type": "surface-property", "name": "nullius-default-unit"},
            "nullius-explicit-unit": {"type": "surface-property", "name": "nullius-explicit-unit",
                                      "localised_unit_key": "surface-property-unit.nullius-shared"},
            "nullius-unitless": {"type": "surface-property", "name": "nullius-unitless"},
        }}
        dumps = {
            domain: {"names": {}, "descriptions": {}}
            for domain in __import__("check_factorio_locale").LOCALE_DOMAINS
        }
        catalog = {key: LocaleEntry(key, Path("misc.cfg"), line, "__1__") for line, key in enumerate([
            "surface-property-unit.nullius-default-unit", "surface-property-unit.nullius-shared",
            "surface-property-unit.nullius-stale"], 1)}

        report = audit_locale(data_raw, dumps, catalog, "nullius-", {})

        self.assertEqual(report["missing_keys"], [{
            "key": "surface-property-unit.nullius-unitless",
            "references": ["surface-property.nullius-unitless.<unit>"]}])
        self.assertEqual([entry["key"] for entry in report["unused_keys"]],
                         ["surface-property-unit.nullius-stale"])

    def test_reports_missing_and_unused_entries(self) -> None:
        data_raw = {
            "item": {
                "nullius-good": {
                    "type": "item",
                    "name": "nullius-good",
                },
                "nullius-explicit": {
                    "type": "item",
                    "name": "nullius-explicit",
                    "localised_name": ["item-name.nullius-missing-key"],
                },
                "nullius-format": {
                    "type": "item",
                    "name": "nullius-format",
                    "localised_name": ["nullius.missing-format"],
                },
                "nullius-missing-prototype": {
                    "type": "item",
                    "name": "nullius-missing-prototype",
                },
            },
            "recipe": {
                "nullius-same-product": {
                    "type": "recipe",
                    "name": "nullius-same-product",
                    "results": [{"name": "nullius-same-product"}],
                },
                "nullius-alternate": {
                    "type": "recipe",
                    "name": "nullius-alternate",
                    "results": [{"name": "nullius-same-product"}],
                },
            },
        }
        dumps = {
            domain: {"names": {}, "descriptions": {}}
            for domain in __import__("check_factorio_locale").LOCALE_DOMAINS
        }
        dumps["item"]["names"] = {
            "nullius-good": "Good",
            "nullius-explicit": "Explicit",
            "nullius-format": "Format",
        }
        catalog = {
            "item-name.nullius-good": LocaleEntry(
                "item-name.nullius-good", Path("item.cfg"), 1, "Good"
            ),
            "item-name.nullius-unused": LocaleEntry(
                "item-name.nullius-unused", Path("item.cfg"), 2, "Unused"
            ),
        }

        report = audit_locale(
            data_raw,
            dumps,
            catalog,
            "nullius-",
            {"item": "item", "recipe": "recipe"},
            {"item-name.nullius-unused": ["optional.lua:1"]},
        )

        self.assertEqual(
            report["missing_prototypes"],
            [
                {
                    "prototype_type": "item",
                    "name": "nullius-missing-prototype",
                    "domain": "item",
                },
                {
                    "prototype_type": "recipe",
                    "name": "nullius-alternate",
                    "domain": "recipe",
                },
            ],
        )
        self.assertEqual(
            [entry["key"] for entry in report["missing_keys"]],
            ["item-name.nullius-missing-key", "nullius.missing-format"],
        )
        self.assertEqual(report["unused_keys"], [])


if __name__ == "__main__":
    unittest.main()
