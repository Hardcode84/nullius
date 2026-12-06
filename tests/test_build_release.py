import contextlib
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time
import tempfile
from types import SimpleNamespace
import unittest
import zipfile
from unittest.mock import patch

import tools.build_release as build_release

from tools.build_release import (REPOSITORY, build_archive, historical_engine, read_metadata,
                                 run_progression_contracts,
                                 run_bootstrap_checks, prepare_release_mods,
                                 TestFailure)


def engine_archive(root: Path, name: str, binary: bool) -> Path:
    staging = root / ("staging-" + name)
    (staging / "factorio" / "bin" / "x64").mkdir(parents=True)
    if binary:
        (staging / "factorio" / "bin" / "x64" / "factorio").write_text("engine")
    archive = root / (name + ".tar.xz")
    subprocess.run(["tar", "-cJf", str(archive), "-C", str(staging), "factorio"], check=True)
    return archive


class ValidationWorkersTests(unittest.TestCase):
    def test_release_reserves_check_capacity_and_keeps_the_requested_scheduling_mode(self):
        with patch.object(build_release, "auto_worker_budget", return_value=48):
            self.assertEqual(build_release.validation_workers("auto"), (48, 4, ["--worker-slots", "44"]))
        self.assertEqual(build_release.validation_workers(48), (48, 4, ["-n", "44"]))
        self.assertEqual(build_release.validation_workers(1), (1, 1, ["-n", "1"]))


class GraphicalReleaseTests(unittest.TestCase):
    def test_candidate_runs_all_scenarios_and_native_simulations(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            candidate = root / "extracted"
            args = SimpleNamespace(factorio=Path(sys.executable), dependency_mod_directory=root,
                                   timeout_seconds=30, workers=1, upgrade_factorio=None,
                                   upgrade_dependency_mod_directory=None, upgrade_factorio_2_1=None)

            baseline = root / "baseline.json"
            with (patch.object(build_release, "validate_factorio_archive"),
                  patch.object(build_release, "dump_release_data", return_value=baseline) as dump,
                  patch.object(build_release, "extract_release", return_value=candidate),
                  patch.object(build_release, "run_jobs", side_effect=TestFailure("stop before execution")) as jobs):
                with self.assertRaisesRegex(TestFailure, "stop before execution"):
                    build_release.run_validation(args, root / "candidate.zip")

            phases = jobs.call_args.args[0]
            scenarios = phases["Factorio scenario suite"].args[0]
            simulations = phases["release checks"].args[0]["menu and tip simulations"].args[0]
            self.assertEqual(Path(simulations[1]).name, "check_factorio_simulations.py")
            self.assertEqual(scenarios[scenarios.index("--suite") + 1], "all")
            # The baseline is the newest release with an upgrade fixture.
            released = max((path.name for path in (REPOSITORY / "tests/upgrades").iterdir()),
                           key=lambda version: tuple(map(int, version.split("."))))
            self.assertEqual(dump.call_args.args[2], released)
            changes = phases["release checks"].args[0]["research changes"].args[0]
            self.assertEqual(Path(changes[changes.index("--baseline-data-raw") + 1]), baseline)
            for command in (scenarios, simulations):
                self.assertEqual(Path(command[command.index("--mod-under-test") + 1]), candidate)


class HistoricalEngineTests(unittest.TestCase):
    def test_archive_unpacks_once_into_the_cache(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            archive = engine_archive(root, "factorio-space-age_linux_2.1.19", True)
            binary = historical_engine(archive, root / "cache")
            self.assertEqual(binary, root / "cache/factorio-space-age_linux_2.1.19/factorio/bin/x64/factorio")
            self.assertEqual(binary.read_text(), "engine")
            archive.unlink()
            self.assertEqual(historical_engine(archive, root / "cache"), binary)
            self.assertEqual(sorted(path.name for path in (root / "cache").iterdir()),
                             ["factorio-space-age_linux_2.1.19"])

    def test_binary_is_used_as_given(self):
        with tempfile.TemporaryDirectory() as temporary:
            binary = Path(temporary) / "factorio"
            binary.write_text("engine")
            self.assertEqual(historical_engine(binary, Path(temporary) / "cache"), binary.resolve())
            self.assertFalse((Path(temporary) / "cache").exists())

    def test_archive_without_engine_leaves_no_cache_entry(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            archive = engine_archive(root, "broken", False)
            with self.assertRaises(TestFailure):
                historical_engine(archive, root / "cache")
            self.assertEqual(list((root / "cache").iterdir()), [])


class ReleaseBuilderTests(unittest.TestCase):
    def test_release_disables_quality_but_historical_fixtures_enable_it(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            archive = root / "nullius-star_0.0.6.zip"
            archive.touch()
            with patch("tools.build_release.DEPENDENCY_MODS", []):
                for historical in (False, True):
                    mods = root / str(historical)
                    prepare_release_mods(mods, root, archive, historical_quality=historical)
                    entries = json.loads((mods / "mod-list.json").read_text())["mods"]
                    self.assertEqual([row for row in entries if row["name"] == "quality"],
                                     [{"name": "quality", "enabled": historical}])

    def test_progression_checks_one_packaged_dump(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "release.json").write_text(json.dumps({"contracts": ["first.args", "second.args"]}))
            with patch("tools.build_release.PROGRESSION_CONTRACTS", root), \
                 patch("tools.build_release.run_checked") as run:
                self.assertEqual(run_progression_contracts(root / "dump.json", 10), 2)
                command, label, timeout = run.call_args.args
                self.assertIn("run_progression_contracts.py", command[1])
                self.assertEqual(command[2:], ["--data-raw", str(root / "dump.json"), "--timeout-seconds", "10"])
                self.assertGreaterEqual(timeout, 20)
                run.assert_called_once()
                run.side_effect = TestFailure("blocked endpoint")
                with self.assertRaisesRegex(TestFailure, "blocked endpoint"):
                    run_progression_contracts(root / "dump.json", 10)

    def test_batch_isolates_each_contract_overlay(self):
        # Spawned workers import the batch module from the caller's path, as the script's own
        # directory provides it when run from the command line.
        with patch.object(sys, "path", [str(build_release.REPOSITORY / "tools"), *sys.path]), \
                tempfile.TemporaryDirectory() as temporary:
            import run_progression_contracts as batch
            root = Path(temporary)
            contracts = []
            for name in ("first", "second"):
                overlay = root / (name + ".json")
                overlay.write_text(json.dumps({"technology": {"new-tech": {"name": "new-tech"}}}))
                contract = root / (name + ".args")
                contract.write_text(f"--prototype-overlay\n{overlay}\n--describe-technology\nnew-tech\n")
                contracts.append(contract)
            data_raw = root / "dump.json"
            data_raw.write_text(json.dumps({"technology": {}}))
            self.assertEqual(batch.check_contracts(data_raw, contracts, 5), 2)
            # A worker keeps its prototypes for the next contract it checks.
            with patch.dict(batch.worker_data):
                batch.load_prototypes(data_raw)
                self.assertIsNone(batch.check_contract(contracts[0], 5))
                self.assertEqual(batch.worker_data["prototypes"], {"technology": {}})

    def test_contract_deadline_reports_the_contract(self):
        with patch.object(sys, "path", [str(build_release.REPOSITORY / "tools"), *sys.path]):
            import run_progression_contracts as batch
        def analyze(args, *, resolved_data):
            time.sleep(20)
            return 0
        with patch.object(batch.prereqs, "main", side_effect=analyze), \
                patch.dict(batch.worker_data, {"prototypes": {}}):
            self.assertEqual(batch.check_contract(Path("slow"), 1), "slow: exceeded 1 seconds")

    def test_published_version_is_refused_before_validation(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            for published in ("nullius-star_0.0.8.zip", "nullius-star_0.0.8.json"):
                with self.subTest(published=published):
                    (output / published).write_text("released")
                    args = SimpleNamespace(dry_run=False, output_directory=output, factorio_version="2.1",
                                           factorio=Path("factorio"), timeout_seconds=30)
                    with (patch.object(build_release, "parse_arguments", return_value=args),
                          patch.object(build_release, "require_clean_checkout", return_value="commit"),
                          patch.object(build_release, "read_metadata",
                                       return_value={"version": "0.0.8", "dependencies": []}),
                          patch.object(build_release, "require_unreleased"),
                          patch("tools.factorio_package.engine_series", return_value="2.1"),
                          patch.object(build_release, "run_checked"),
                          patch.object(build_release, "build_archive") as build,
                          patch.object(build_release, "run_validation") as validate,
                          open(output / "log", "w") as log, patch("sys.stdout", log)):
                        self.assertEqual(build_release.main(), 1)
                    build.assert_not_called()
                    validate.assert_not_called()
                    self.assertIn("already published", (output / "log").read_text())
                    self.assertEqual((output / published).read_text(), "released")
                    (output / published).unlink()

    def test_publish_never_replaces_a_published_file(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            for published in ("release.zip", "release.json"):
                with self.subTest(published=published), tempfile.TemporaryDirectory(dir=output) as temp:
                    stage = Path(temp)
                    candidate, marker = stage / "release.zip", stage / "release.json"
                    candidate.write_text("candidate")
                    marker.write_text("candidate manifest")
                    (output / published).write_text("released")
                    with self.assertRaisesRegex(TestFailure, "already published"):
                        build_release.publish_release(candidate, marker, output)
                    self.assertEqual((output / published).read_text(), "released")
                    self.assertEqual(sorted(path.name for path in output.iterdir() if path.is_file()), [published])
                    (output / published).unlink()
            with tempfile.TemporaryDirectory(dir=output) as temp:
                stage = Path(temp)
                candidate, marker = stage / "release.zip", stage / "release.json"
                candidate.write_text("candidate")
                marker.write_text("candidate manifest")
                build_release.publish_release(candidate, marker, output)
                self.assertEqual((output / "release.zip").read_text(), "candidate")
                self.assertEqual((output / "release.json").read_text(), "candidate manifest")

    def test_a_tagged_version_builds_only_its_commit(self):
        tagged = build_release.checked_output(["git", "rev-parse", "v0.0.7^{commit}"]).strip()
        build_release.require_unreleased("0.0.7", tagged)
        build_release.require_unreleased("65535.0.0", "any commit")
        with self.assertRaisesRegex(TestFailure, "v0.0.7 is already released at " + tagged):
            build_release.require_unreleased("0.0.7", "0" * 40)

    def test_bootstrap_rejects_blocked_research_and_uses_packaged_dump(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "release.json").write_text(json.dumps({"bootstrap": [
                {"name": "planet", "planner": "plan.json", "config": "bootstrap.json"}]}))
            (root / "planet-bootstrap.json").write_text(json.dumps({
                "blocked_targets": [], "unreached_research": ["physics"]}))
            with patch("tools.build_release.PROGRESSION_CONTRACTS", root), \
                 patch("tools.build_release.run_checked") as run:
                with self.assertRaisesRegex(TestFailure, "blocked targets or research"):
                    run_bootstrap_checks(root / "packaged.json", 10, root)
                self.assertEqual(run.call_count, 2)
                for call in run.call_args_list:
                    command = call.args[0]
                    self.assertEqual(command[command.index("--data-raw") + 1], str(root / "packaged.json"))

    def test_release_metadata_requires_2_1(self):
        with tempfile.TemporaryDirectory() as temporary:
            mod = Path(temporary)
            (mod / "changelog.txt").write_text("Version: 1.0.0\n")
            metadata = {"name": "nullius-star", "version": "1.0.0", "dependencies": ["! nullius"]}
            with patch("tools.build_release.MOD_DIRECTORY", mod):
                for version in ("2.0", "2.1", "2.2"):
                    metadata["factorio_version"] = version
                    (mod / "info.json").write_text(json.dumps(metadata))
                    if version != "2.1":
                        with self.assertRaisesRegex(TestFailure, "factorio_version"):
                            read_metadata()
                    else:
                        self.assertEqual(read_metadata()["factorio_version"], version)

    def test_archive_contains_only_distributable_root(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            archive_path = build_archive(Path(temporary), read_metadata())
            with zipfile.ZipFile(archive_path) as archive:
                names = archive.namelist()
            self.assertIn("nullius-star/info.json", names)
            self.assertTrue(names)
            self.assertTrue(all(name.startswith("nullius-star/") for name in names))
            self.assertFalse(any(name.startswith("tests/") for name in names))
            self.assertFalse(any(name.startswith("tools/") for name in names))
            self.assertEqual({name for name in names if "/migrations/" in name}, {
                "nullius-star/migrations/alkali-processing.json",
                "nullius-star/migrations/antiproton-capture.lua",
                "nullius-star/migrations/beacon-fields.lua",
                "nullius-star/migrations/nuclear-reactor.lua",
                "nullius-star/migrations/planet-research.lua",
                "nullius-star/migrations/radio-astronomy.lua",
                "nullius-star/migrations/upstream-progression.json",
                "nullius-star/migrations/upstream-progression.lua",
                "nullius-star/migrations/uranium-enrichment.lua",
            })
            self.assertNotIn("nullius-star/scripts/migrate.lua", names)
            self.assertNotIn("nullius-star/legacyMirror.lua", names)
            self.assertNotIn("nullius-star/legacyValves.lua", names)

    def test_dry_run_builds_in_a_removed_directory(self) -> None:
        with contextlib.ExitStack() as stack:
            directory = build_release.output_directory(
                SimpleNamespace(dry_run=True, output_directory=None), stack)
            self.assertTrue(directory.is_dir())
            self.assertNotEqual(directory, build_release.REPOSITORY / "release")
        self.assertFalse(directory.exists())
        with contextlib.ExitStack() as stack:
            self.assertEqual(build_release.output_directory(
                SimpleNamespace(dry_run=False, output_directory=None), stack),
                (build_release.REPOSITORY / "release").resolve())

    def test_archive_is_reproducible(self) -> None:
        with (
            tempfile.TemporaryDirectory() as first,
            tempfile.TemporaryDirectory() as second,
        ):
            first_archive = build_archive(Path(first), read_metadata())
            second_archive = build_archive(Path(second), read_metadata())
            self.assertEqual(
                hashlib.sha256(first_archive.read_bytes()).digest(),
                hashlib.sha256(second_archive.read_bytes()).digest(),
            )


if __name__ == "__main__":
    unittest.main()
