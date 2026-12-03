from concurrent.futures import wait
from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from types import SimpleNamespace
import zipfile

from tools.run_factorio_tests import (
    DEPENDENCY_MODS,
    MAX_UNTIL_TICK,
    MOD_UNDER_TEST,
    SCENARIOS,
    TEST_SUPPORT_MOD,
    TestFailure,
    deadline_for,
    metadata_for,
    timeout_for,
    format_duration,
    prepare_mods,
    print_case_result,
    safe_archive_members,
    validate_until_tick,
    write_result_json,
)
from tools.factorio_multiplayer import prepare_support_overlay


class FactorioTestRunnerTests(unittest.TestCase):
    def test_support_overlay_preserves_staged_manifest_and_sources(self) -> None:
        for version in ("2.0", "2.1"):
            for multiplayer, settings in ((False, False), (False, True), (True, False), (True, True)):
                with self.subTest(version=version, multiplayer=multiplayer, settings=settings), tempfile.TemporaryDirectory() as temporary:
                    root = Path(temporary)
                    dependencies = root / "dependencies"
                    dependencies.mkdir()
                    for name in DEPENDENCY_MODS:
                        (dependencies / f"{name}_1.0.0.zip").touch()
                    subject = root / "subject"
                    subject.mkdir()
                    (subject / "info.json").write_text(json.dumps({
                        "factorio_version": version, "version": "1.2.3",
                    }))
                    scenario = root / "scenario"
                    scenario.mkdir()
                    if settings:
                        (scenario / "settings-updates.lua").write_text("-- startup settings\n")
                    prepare_mods(root / "mods", dependencies, subject)
                    support = root / "mods/factorio-test-support"
                    before = {p.name: (p.resolve(), p.read_bytes()) for p in support.iterdir() if p.is_file()}

                    prepare_support_overlay(root, scenario, 6000, multiplayer)

                    self.assertFalse(support.is_symlink())
                    for name, (source, contents) in before.items():
                        self.assertEqual((support / name).resolve(), source)
                        self.assertEqual((support / name).read_bytes(), contents)
                        self.assertEqual(source.read_bytes(), contents)
                    metadata = json.loads((support / "info.json").read_text())
                    self.assertEqual(metadata["factorio_version"], version)
                    self.assertEqual(metadata["dependencies"], ["nullius-star = 1.2.3"])
                    self.assertEqual((support / "settings-updates.lua").exists(), settings)
                    if settings:
                        self.assertEqual((support / "settings-updates.lua").resolve(), scenario / "settings-updates.lua")
                    self.assertEqual((support / "control.lua").exists(), multiplayer)
                    if multiplayer:
                        self.assertIn("on_nth_tick(6001", (support / "control.lua").read_text())
                        self.assertIn("game.tick > 6000", (support / "control.lua").read_text())

    def test_support_overlay_rejects_conflicts_before_writing(self) -> None:
        for conflict in ("control.lua", "settings-updates.lua"):
            with self.subTest(conflict=conflict), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                support = root / "mods/factorio-test-support"
                support.mkdir(parents=True)
                (support / conflict).write_text("-- retained entry point\n")
                scenario = root / "scenario"
                scenario.mkdir()
                (scenario / "settings-updates.lua").write_text("-- scenario settings\n")
                with self.assertRaisesRegex(TestFailure, "conflicts? with"):
                    prepare_support_overlay(root, scenario, 10, True)
                self.assertEqual(list(support.iterdir()), [support / conflict])
                self.assertEqual((support / conflict).read_text(), "-- retained entry point\n")

    def test_multiplayer_metadata_and_deadline(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            scenarios = Path(temporary)
            scenario = scenarios / "shared-body"
            scenario.mkdir()
            (scenario / "control.lua").write_text("-- scenario fixture\n")
            metadata = scenario / "test.json"
            metadata.write_text(json.dumps({
                "schema": 1, "until_tick": 30000, "multiplayer": True,
            }))
            with patch("tools.run_factorio_tests.SCENARIOS", scenarios):
                self.assertEqual(deadline_for(SimpleNamespace(until_tick=None), metadata_for("shared-body")), 30000)
                self.assertEqual(deadline_for(SimpleNamespace(until_tick=10), metadata_for("shared-body")), 10)
                with self.assertRaisesRegex(TestFailure, "maximum"):
                    deadline_for(SimpleNamespace(until_tick=32001), metadata_for("shared-body"))
                metadata.write_text(json.dumps({"schema": 1, "until_tick": 32001}))
                with self.assertRaisesRegex(TestFailure, "maximum 32000"):
                    deadline_for(SimpleNamespace(until_tick=10), metadata_for("shared-body"))
                metadata.write_text(json.dumps({
                    "schema": 1, "until_tick": 30000, "multiplayer": "true",
                }))
                with self.assertRaisesRegex(TestFailure, "multiplayer metadata"):
                    deadline_for(SimpleNamespace(until_tick=None), metadata_for("shared-body"))
                metadata.write_text(json.dumps({"schema": 1, "until_tick": 10,
                                                 "timeout_seconds": 0}))
                with self.assertRaisesRegex(TestFailure, "timeout_seconds"):
                    metadata_for("shared-body")

    def test_graphical_scenarios_require_explicit_selection(self):
        from tools.run_factorio_tests import main

        headless = "fulgora-terrain"
        graphical = "astronomy-connectors"
        for flags, suite, expected in (
                ([], "headless", [headless]),
                (["--suite", "optional"], "optional", [graphical]),
                (["--suite", "all"], "all", [headless, graphical]),
                ([graphical], "named", [graphical])):
            with (self.subTest(flags=flags),
                  patch.object(sys, "argv", ["runner", "--json", *flags]),
                  patch("tools.run_factorio_tests.discover_cases", return_value=[headless, graphical]),
                  patch("tools.run_factorio_tests.run_case",
                        side_effect=lambda args, case: {"case": case, "status": "pass"}) as run,
                  redirect_stdout(StringIO()) as output):
                self.assertEqual(main(), 0)
                self.assertEqual([call.args[1] for call in run.call_args_list], expected)
                self.assertEqual(json.loads(output.getvalue())["suite"], suite)

    def test_auto_reserves_slots_through_multiplayer_completion(self):
        from tools.run_factorio_tests import main

        def metadata(case):
            return {"until_tick": 12, "multiplayer": case.startswith("multi")}

        def run_case(args, case):
            return {"case": case, "status": "pass"}

        ordered = ["multi-a", "single-a", "single-b", "multi-b"]
        # A waiting multiplayer case does not hold back single cases behind it.
        blocked = ["multi-a", "single-a", "multi-b", "single-b"]
        for cases, arguments, expected in (
                (ordered, ["-n", "auto"], [[0, 1], [2, 3]]),
                (ordered, ["--worker-slots", "2"], [[0], [3], [1, 2]]),
                (ordered, ["-n", "2"], [[0, 1], [2, 3]]),
                (ordered, ["-n", "4"], [[0, 1, 2, 3]]),
                (blocked, ["--worker-slots", "10"], [[0, 1, 3], [2]])):
            batches = []

            def finish_batch(futures, return_when):
                batches.append(sorted(futures.values()))
                return wait(futures)

            with (self.subTest(cases=cases, arguments=arguments),
                  patch.object(sys, "argv", ["runner", *arguments, "--json", *cases]),
                  patch("tools.run_factorio_tests.auto_worker_budget", return_value=9),
                  patch("tools.run_factorio_tests.metadata_for", side_effect=metadata),
                  patch("tools.run_factorio_tests.run_case", side_effect=run_case),
                  patch("tools.run_factorio_tests.wait", side_effect=finish_batch),
                  redirect_stdout(StringIO()) as output):
                self.assertEqual(main(), 0)
                self.assertEqual(batches, expected)
                self.assertEqual([r["case"] for r in json.loads(output.getvalue())["results"]], cases)

    def test_scenario_wall_clock_timeout(self) -> None:
        default = SimpleNamespace(timeout_seconds=None)
        self.assertEqual(timeout_for(default, {}), 300)
        self.assertEqual(timeout_for(default, {"timeout_seconds": 900}), 900)
        self.assertEqual(timeout_for(SimpleNamespace(timeout_seconds=60),
                                     {"timeout_seconds": 900}), 60)
        for invalid in (0, -1, True, 1.5):
            with self.subTest(invalid=invalid), self.assertRaises(TestFailure):
                timeout_for(SimpleNamespace(timeout_seconds=invalid), {})
        metadata = metadata_for("fulgora-starter-current")
        self.assertEqual(timeout_for(default, metadata), 180)

    def test_distributable_mod_excludes_repository_only_content(self) -> None:
        self.assertEqual(list(MOD_UNDER_TEST.glob("*.md")), [])
        self.assertFalse((MOD_UNDER_TEST / "scenarios").exists())
        self.assertFalse((MOD_UNDER_TEST / "progression").exists())

    def test_prepare_mods_loads_test_support_after_nullius_star(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            dependencies = root / "dependencies"
            dependencies.mkdir()
            for name in DEPENDENCY_MODS:
                (dependencies / f"{name}_1.0.0.zip").touch()

            run_mods = root / "mods"
            prepare_mods(run_mods, dependencies)

            staged_mod = run_mods / "nullius-star"
            self.assertTrue(staged_mod.is_dir())
            self.assertFalse(staged_mod.is_symlink())
            self.assertEqual(
                (staged_mod / "info.json").resolve(),
                (MOD_UNDER_TEST / "info.json").resolve(),
            )
            self.assertEqual((staged_mod / "scenarios").resolve(), SCENARIOS.resolve())
            support_link = run_mods / "factorio-test-support"
            self.assertFalse(support_link.is_symlink())
            metadata = json.loads((support_link / "info.json").read_text())
            self.assertEqual(metadata["factorio_version"], "2.1")
            self.assertEqual((support_link / "data.lua").resolve(), (TEST_SUPPORT_MOD / "data.lua").resolve())
            mod_list = json.loads((run_mods / "mod-list.json").read_text())
            enabled = [entry["name"] for entry in mod_list["mods"] if entry["enabled"]]
            self.assertNotIn("quality", enabled)
            self.assertIn({"name": "quality", "enabled": False}, mod_list["mods"])
            self.assertEqual(enabled[-2:], ["nullius-star", "factorio-test-support"])

    def test_prepare_mods_accepts_release_archive(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            dependencies = root / "dependencies"
            dependencies.mkdir()
            for name in DEPENDENCY_MODS:
                (dependencies / f"{name}_1.0.0.zip").touch()
            release = root / "nullius-star_1.2.3.zip"
            with zipfile.ZipFile(release, "w") as archive:
                archive.writestr("nullius-star/info.json", json.dumps({"factorio_version": "2.1", "version": "1.2.3"}))
                archive.writestr("nullius-star/data.lua", "")

            run_mods = root / "mods"
            prepare_mods(run_mods, dependencies, release)

            metadata = json.loads((run_mods / "factorio-test-support/info.json").read_text())
            self.assertEqual(metadata["factorio_version"], "2.1")
            self.assertEqual(metadata["dependencies"], ["nullius-star = 1.2.3"])

            self.assertEqual((run_mods / "nullius-star" / "data.lua").read_text(), "")
            self.assertEqual(
                (run_mods / "nullius-star" / "scenarios").resolve(),
                SCENARIOS.resolve(),
            )

    def test_archive_rejects_entries_outside_mod_root(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            release = Path(temporary) / "invalid.zip"
            with zipfile.ZipFile(release, "w") as writer:
                writer.writestr("nullius-star/info.json", "{}")
                writer.writestr("../escape", "")
            with zipfile.ZipFile(release) as archive:
                with self.assertRaisesRegex(TestFailure, "outside nullius-star"):
                    safe_archive_members(archive, "nullius-star")

    def test_format_duration(self) -> None:
        self.assertEqual(format_duration(3.25), "3.2s")
        self.assertEqual(format_duration(60), "1m 0.0s")
        self.assertEqual(format_duration(3661.25), "1h 1m 1.2s")

    def test_result_json_is_written_for_progress_mode(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            destination = Path(temporary) / "nested" / "result.json"
            write_result_json(destination, {"status": "pass", "passed": 2})
            self.assertEqual(
                json.loads(destination.read_text()),
                {"status": "pass", "passed": 2},
            )

    def test_preflight_failure_round_trips_as_a_suite_without_cases(self):
        runner = Path(__file__).resolve().parents[1] / "tools/run_factorio_tests.py"
        with tempfile.TemporaryDirectory() as directory:
            result = Path(directory) / "preflight.json"
            first = subprocess.run([sys.executable, runner, "absent-scenario", "--result-json", result],
                                   text=True, capture_output=True)
            self.assertEqual(first.returncode, 1)
            suite = json.loads(result.read_text())
            self.assertEqual((suite["results"], suite["passed"], suite["failed"]), ([], 0, 0))
            self.assertIn("scenario not found", suite["error"])
            self.assertGreaterEqual(suite["wall_time_seconds"], 0)
            for flags in ([], ["--json"]):
                replay = subprocess.run([sys.executable, runner, "--read-result", result, *flags],
                                        text=True, capture_output=True)
                self.assertEqual(replay.returncode, 1)
                self.assertIn("scenario not found", replay.stderr + replay.stdout)
                self.assertNotIn("Traceback", replay.stderr)

    def test_subprocess_timeout_keeps_its_log(self):
        from tools.run_factorio_tests import run_factorio
        with tempfile.TemporaryDirectory() as directory:
            log = Path(directory) / "compile.log"
            with self.assertRaises(subprocess.TimeoutExpired):
                run_factorio([sys.executable, "-uc", "import time; print('started'); time.sleep(20)"], log, 1)
            self.assertEqual(log.read_text(), "started\n")

    def test_completion_line_includes_duration(self) -> None:
        output = StringIO()
        with redirect_stdout(output):
            print_case_result(
                2,
                3,
                "example",
                {
                    "status": "pass",
                    "assertions": 7,
                    "tick": 42,
                    "factorio_version": "2.0.77",
                    "duration_seconds": 65.5,
                },
            )
        self.assertEqual(
            output.getvalue(),
            "[2/3] PASS example - 7 assertions, completed tick 42, "
            "Factorio 2.0.77, 1m 5.5s\n",
        )

    def test_until_tick_accepts_repository_maximum(self) -> None:
        self.assertEqual(MAX_UNTIL_TICK, 32000)
        self.assertEqual(validate_until_tick(MAX_UNTIL_TICK, "test"), MAX_UNTIL_TICK)

    def test_until_tick_rejects_value_above_repository_maximum(self) -> None:
        with self.assertRaisesRegex(
            TestFailure,
            rf"{MAX_UNTIL_TICK + 1} exceeds repository maximum {MAX_UNTIL_TICK}",
        ):
            validate_until_tick(MAX_UNTIL_TICK + 1, "test")


if __name__ == "__main__":
    unittest.main()
