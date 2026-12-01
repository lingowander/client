#!/usr/bin/env python3
"""Generator regressions that the published schemas do not exercise."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import generate_types as gen  # noqa: E402


class GenerateTypesTest(unittest.TestCase):
    def test_integer_def_checker_is_int(self) -> None:
        checker = gen.compile_checker(
            "checkExampleCount",
            {
                "type": "integer",
                "minimum": 0,
                "maximum": 3,
                "description": "count",
            },
        )
        text = "\n".join(gen.emit_checker(checker, {}))
        self.assertIn("void checkExampleCount(int value, String path)", text)
        self.assertIn("validateInteger(value, path, minimum: 0, maximum: 3);", text)
        self.assertNotIn("double", text)
        self.assertNotIn("validateNumber", text)

    def test_string_lists_do_not_share_a_pattern_variable(self) -> None:
        alpha = gen.Field(
            json_name="alpha_ids",
            dart_name="alphaIds",
            kind="list",
            optional=False,
            description="",
            item=gen.Field(
                json_name="alpha_ids_item",
                dart_name="alphaIdsItem",
                kind="string",
                optional=False,
                description="",
                pattern=r"^a+$",
            ),
        )
        beta = gen.Field(
            json_name="beta_ids",
            dart_name="betaIds",
            kind="list",
            optional=False,
            description="",
            item=gen.Field(
                json_name="beta_ids_item",
                dart_name="betaIdsItem",
                kind="string",
                optional=False,
                description="",
                pattern=r"^b+$",
            ),
        )
        cls = gen.ClassType(
            name="Sample",
            doc_key="turn_output",
            def_name="Sample",
            description="sample",
        )
        cls.fields = [alpha, beta]
        patterns: dict[str, str] = {}
        text = "\n".join(gen.emit_class(cls, patterns))
        self.assertIn("pattern: _alphaIdsItemPattern", text)
        self.assertIn("pattern: _betaIdsItemPattern", text)
        self.assertNotIn("_itemPattern", text)
        self.assertEqual(patterns["alphaIdsItem"], r"^a+$")
        self.assertEqual(patterns["betaIdsItem"], r"^b+$")

    def test_optional_object_list_has_no_empty_if(self) -> None:
        choices = gen.Field(
            json_name="choices",
            dart_name="choices",
            kind="list",
            optional=True,
            description="",
            item=gen.Field(
                json_name="choices_item",
                dart_name="choicesItem",
                kind="object",
                optional=False,
                description="",
                type_name="TurnOutputChoice",
            ),
        )
        cls = gen.ClassType(
            name="Sample",
            doc_key="turn_output",
            def_name=None,
            description="sample",
        )
        cls.fields = [choices]
        text = "\n".join(gen.emit_class(cls, {}))
        self.assertIn("List<TurnOutputChoice>.unmodifiable(choices)", text)
        self.assertNotIn("if (frozenChoices != null)", text)


if __name__ == "__main__":
    unittest.main()
