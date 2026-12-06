#!/usr/bin/env python3
"""Run Nullius Star scenarios in an isolated Factorio write directory."""

from __future__ import annotations

import argparse
import ctypes
from concurrent.futures import FIRST_COMPLETED, Future, ThreadPoolExecutor, wait
import json
import os
from pathlib import Path
import shutil
import signal
import socket
import subprocess
import sys
import time
import zipfile
if __package__:
    from . import run_directories
else:
    import run_directories


REPOSITORY = Path(__file__).resolve().parents[1]
MOD_UNDER_TEST = REPOSITORY / "nullius-star"
SCENARIOS = REPOSITORY / "tests" / "scenarios"
TEST_SUPPORT_MOD = REPOSITORY / "tests" / "factorio-test-support"
BUILTIN_MODS = ("base", "elevated-rails", "space-age")
DEPENDENCY_MODS = (
    "alien-biomes",
    "alien-biomes-graphics",
    "angelspetrochemgraphics",
    "angelsrefininggraphics",
    "angelssmeltinggraphics",
    "boblibrary",
    "boblogistics",
    "configurable-valves",
)
MAX_UNTIL_TICK = 32_000


class TestFailure(RuntimeError):
    __test__ = False


def validate_until_tick(value: object, source: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int) or value < 1:
        raise TestFailure(f"scenario until_tick must be a positive integer: {source}")
    if value > MAX_UNTIL_TICK:
        raise TestFailure(
            f"scenario until_tick {value} exceeds repository maximum "
            f"{MAX_UNTIL_TICK}: {source}"
        )
    return value


def default_factorio() -> Path:
    configured = os.environ.get("FACTORIO_BIN")
    if configured:
        return Path(configured)
    return Path.home() / "factorio-2.1.19" / "bin" / "x64" / "factorio"


def default_dependency_mods() -> Path:
    configured = os.environ.get("FACTORIO_MOD_DIRECTORY")
    if configured:
        return Path(configured)
    return Path.home() / "factorio-2.1.19" / "mods"


def find_archive(mod_directory: Path, mod_name: str) -> Path:
    matches = sorted(mod_directory.glob(f"{mod_name}_*.zip"))
    if len(matches) != 1:
        rendered = ", ".join(str(path) for path in matches) or "none"
        raise TestFailure(
            f"expected exactly one archive for {mod_name!r} in "
            f"{mod_directory}, found: {rendered}"
        )
    return matches[0].resolve()


def safe_archive_members(archive: zipfile.ZipFile, root_name: str) -> list[str]:
    prefix = f"{root_name}/"
    members: list[str] = []
    for member in archive.namelist():
        path = Path(member)
        if (
            path.is_absolute()
            or ".." in path.parts
            or (member != root_name and not member.startswith(prefix))
        ):
            raise TestFailure(f"mod archive entry is outside {root_name}/: {member!r}")
        members.append(member)
    if f"{root_name}/info.json" not in members:
        raise TestFailure(f"mod archive has no {root_name}/info.json")
    return members


def stage_mod_under_test(run_mods: Path, mod_under_test: Path = MOD_UNDER_TEST) -> None:
    if not SCENARIOS.is_dir():
        raise TestFailure(f"scenario directory not found: {SCENARIOS}")
    if (MOD_UNDER_TEST / "scenarios").exists():
        raise TestFailure(
            "test scenarios must remain outside the distributable nullius-star mod"
        )

    staged_mod = run_mods / "nullius-star"
    if mod_under_test.is_dir():
        staged_mod.mkdir()
        for source in sorted(mod_under_test.iterdir()):
            (staged_mod / source.name).symlink_to(
                source.resolve(), target_is_directory=source.is_dir()
            )
    elif mod_under_test.is_file() and mod_under_test.suffix == ".zip":
        with zipfile.ZipFile(mod_under_test) as archive:
            safe_archive_members(archive, "nullius-star")
            archive.extractall(run_mods)
    else:
        raise TestFailure(
            f"mod under test must be a directory or ZIP archive: {mod_under_test}"
        )
    (staged_mod / "scenarios").symlink_to(SCENARIOS.resolve(), target_is_directory=True)


def supported_factorio_version(version: str) -> str:
    if version not in {"2.0", "2.1"}:
        raise TestFailure(f"unsupported Factorio version: {version!r}; expected 2.0 or 2.1")
    return version


def prepare_mods(
    run_mods: Path,
    dependency_mods: Path,
    mod_under_test: Path = MOD_UNDER_TEST,
    factorio_version: str | None = None,
    test_support: bool = True,
) -> None:
    if factorio_version is not None and not mod_under_test.is_dir():
        raise TestFailure("Only source directories can be retargeted; test release ZIPs unchanged")
    run_mods.mkdir(parents=True)
    enabled = [*BUILTIN_MODS]
    for mod_name in DEPENDENCY_MODS:
        archive = find_archive(dependency_mods, mod_name)
        (run_mods / archive.name).symlink_to(archive)
        enabled.append(mod_name)

    stage_mod_under_test(run_mods, mod_under_test)
    if factorio_version is not None:
        if __package__:
            from .factorio_package import retarget_manifest
        else:
            from factorio_package import retarget_manifest
        retarget_manifest(run_mods / "nullius-star/info.json", factorio_version)
    enabled.append("nullius-star")
    subject = json.loads((run_mods / "nullius-star" / "info.json").read_text())
    version = supported_factorio_version(subject["factorio_version"])
    if test_support:
        stage_test_support(run_mods, subject, version)
        enabled.append("factorio-test-support")
    mod_list = {"mods": [{"name": name, "enabled": True} for name in enabled]}
    mod_list["mods"].append({"name": "quality", "enabled": False})
    (run_mods / "mod-list.json").write_text(
        json.dumps(mod_list, indent=2) + "\n", encoding="utf-8"
    )


def stage_test_support(run_mods: Path, subject: dict, version: str) -> None:
    support = run_mods / "factorio-test-support"
    support.mkdir()
    for source in TEST_SUPPORT_MOD.iterdir():
        if source.name != "info.json":
            (support / source.name).symlink_to(source.resolve(), target_is_directory=source.is_dir())
    metadata = json.loads((TEST_SUPPORT_MOD / "info.json").read_text())
    metadata["factorio_version"] = version
    metadata["dependencies"] = [f"nullius-star = {subject['version']}"]
    (support / "info.json").write_text(json.dumps(metadata, indent=2) + "\n")


def prepare_config(run_directory: Path, factorio: Path) -> Path:
    data_directory = factorio.resolve().parents[2] / "data"
    if not (data_directory / "core" / "info.json").is_file():
        raise TestFailure(f"Factorio data directory not found: {data_directory}")

    config = run_directory / "config.ini"
    config.write_text(
        "; version=13\n"
        "[path]\n"
        f"read-data={data_directory}\n"
        f"write-data={run_directory}\n\n"
        "[general]\n"
        "locale=en\n",
        encoding="utf-8",
    )
    return config


_LIBC = ctypes.CDLL(None, use_errno=True)
_PR_SET_PDEATHSIG = 1


def die_with_parent(parent: int = os.getpid()) -> None:
    """Child hook: get SIGKILL when the spawning thread dies.

    A runner killed by SIGTERM or SIGKILL runs no cleanup, so Factorio, Xvfb,
    and nested runners would otherwise outlive it. Exit if the parent died
    before the hook ran.
    """
    if _LIBC.prctl(_PR_SET_PDEATHSIG, signal.SIGKILL) != 0 or os.getppid() != parent:
        os._exit(1)


def free_udp_port() -> int:
    """Return a free loopback UDP port for a Factorio server.

    Factorio ignores port 0 in --bind and falls back to its default port, so
    concurrent servers need an explicit port each. A bind conflict between
    selection and use is a reported server failure.
    """
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as port_socket:
        port_socket.bind(("127.0.0.1", 0))
        return port_socket.getsockname()[1]


def run_factorio(
    command: list[str], log_path: Path, timeout_seconds: int
) -> subprocess.CompletedProcess[str]:
    with log_path.open("wb") as log:
        return subprocess.run(
            command, preexec_fn=die_with_parent, cwd=REPOSITORY,
            stdout=log, stderr=subprocess.STDOUT, timeout=timeout_seconds, check=False,
        )


def tail(path: Path, lines: int = 40) -> str:
    with path.open("rb") as stream:
        end = stream.seek(0, os.SEEK_END)
        stream.seek(max(0, end - 65536))
        return "\n".join(stream.read().decode("utf-8", errors="replace").splitlines()[-lines:])


def discover_cases() -> list[str]:
    scenarios = SCENARIOS
    return sorted(
        path.name
        for path in scenarios.iterdir()
        if path.is_dir() and (path / "control.lua").is_file()
    )


def in_suite(metadata: dict, suite: str) -> bool:
    group = "optional" if metadata.get("multiplayer") else "headless"
    return suite in (group, "all")


def metadata_for(case: str) -> dict:
    scenario = SCENARIOS / case
    if not scenario.is_dir() or not (scenario / "control.lua").is_file():
        raise TestFailure(f"scenario not found: {scenario}")
    metadata_path = scenario / "test.json"
    if not metadata_path.is_file():
        raise TestFailure(f"scenario metadata not found: {metadata_path}")
    try:
        metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        raise TestFailure(
            f"invalid scenario metadata {metadata_path}: {error}"
        ) from error
    if (not isinstance(metadata, dict) or
            not {"schema", "until_tick"} <= set(metadata) or
            set(metadata) - {"schema", "until_tick", "multiplayer", "timeout_seconds"}):
        raise TestFailure(
            f"scenario metadata must contain schema, until_tick, and optional multiplayer/timeout_seconds: "
            f"{metadata_path}"
        )
    if "multiplayer" in metadata and metadata["multiplayer"] is not True:
        raise TestFailure(f"multiplayer metadata must be true: {metadata_path}")
    if metadata["schema"] != 1:
        raise TestFailure(
            f"unsupported scenario metadata schema in {metadata_path}: "
            f"{metadata['schema']!r}"
        )
    validate_until_tick(metadata["until_tick"], str(metadata_path))
    if "timeout_seconds" in metadata:
        validate_timeout_seconds(metadata["timeout_seconds"])
    return metadata


def validate_timeout_seconds(value: object) -> int:
    if type(value) is not int or value <= 0:
        raise TestFailure("timeout_seconds must be a positive integer")
    return value


def timeout_for(args: argparse.Namespace, metadata: dict) -> int:
    if args.timeout_seconds is not None:
        return validate_timeout_seconds(args.timeout_seconds)
    return metadata.get("timeout_seconds", 300)


def deadline_for(args: argparse.Namespace, metadata: dict) -> int:
    until_tick = metadata["until_tick"]
    if args.until_tick is not None:
        return validate_until_tick(args.until_tick, "--until-tick")
    return until_tick


def execute(
    args: argparse.Namespace, case: str, run_directory: Path
) -> dict[str, object]:
    factorio = args.factorio.expanduser().resolve()
    dependency_mods = args.dependency_mod_directory.expanduser().resolve()
    scenario = SCENARIOS / case
    if not factorio.is_file():
        raise TestFailure(f"Factorio executable not found: {factorio}")
    if not scenario.is_dir():
        raise TestFailure(f"scenario not found: {scenario}")
    if not dependency_mods.is_dir():
        raise TestFailure(f"dependency mod directory not found: {dependency_mods}")

    run_directory.mkdir(parents=True, exist_ok=True)
    for directory in ("saves", "script-output", "temp"):
        (run_directory / directory).mkdir()
    config = prepare_config(run_directory, factorio)
    run_mods = run_directory / "mods"
    subject = args.mod_under_test.expanduser().resolve()
    if __package__:
        from .factorio_package import workspace_target
    else:
        from factorio_package import workspace_target
    target = workspace_target(factorio, subject)
    prepare_mods(run_mods, dependency_mods, subject, target)

    metadata = metadata_for(case)
    until_tick = deadline_for(args, metadata)
    timeout_seconds = timeout_for(args, metadata)
    if str(REPOSITORY) not in sys.path:
        sys.path.insert(0, str(REPOSITORY))
    from tools.factorio_multiplayer import prepare_support_overlay
    prepare_support_overlay(run_directory, scenario, until_tick, metadata.get("multiplayer", False))

    common = [
        str(factorio),
        "--config",
        str(config),
        "--mod-directory",
        str(run_mods),
        "--disable-audio",
    ]
    compile_log = run_directory / "compile.log"
    compiled = run_factorio(
        [*common, "--scenario2map", f"nullius-star/{case}"],
        compile_log,
        timeout_seconds,
    )
    if compiled.returncode != 0:
        raise TestFailure(
            f"scenario compilation exited {compiled.returncode}\n{tail(compile_log)}"
        )

    save = run_directory / "saves" / "nullius-star" / f"{case}.zip"
    if not save.is_file():
        raise TestFailure(f"scenario compilation did not create {save}")

    run_log = run_directory / "run.log"
    if metadata.get("multiplayer"):
        from tools.factorio_multiplayer import execute_multiplayer
        import copy
        multiplayer_args = copy.copy(args)
        multiplayer_args.multiplayer_until_tick = until_tick
        multiplayer_args.timeout_seconds = timeout_seconds
        execute_multiplayer(multiplayer_args, common, save, run_directory)
        executed = subprocess.CompletedProcess(common, 0)
    else:
        executed = run_factorio(
            [*common, "--load-game", str(save), "--until-tick", str(until_tick)],
            run_log,
            timeout_seconds,
        )

    result_path = run_directory / "script-output" / "factorio-tests" / f"{case}.json"
    if not result_path.is_file():
        raise TestFailure(
            f"scenario did not write required result {result_path}\n{tail(run_log)}"
        )
    try:
        result = json.loads(result_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        raise TestFailure(f"invalid result JSON at {result_path}: {error}") from error

    if executed.returncode != 0:
        raise TestFailure(
            f"scenario exited {executed.returncode}; result={result!r}\n{tail(run_log)}"
        )
    if result.get("case") != case:
        raise TestFailure(f"result names unexpected case: {result!r}")
    if result.get("status") != "pass":
        raise TestFailure(f"scenario reported failure: {result!r}")
    if result.get("failure_count") != 0:
        raise TestFailure(f"passing result contains failures: {result!r}")
    return result


def parse_arguments() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Run Nullius Star Factorio scenario tests."
    )
    parser.add_argument(
        "cases",
        nargs="*",
        metavar="CASE",
        help="run the named scenarios, including any that require a graphical client",
    )
    parser.add_argument("--suite", choices=("headless", "optional", "all"),
                        help="run a group of scenarios (default: headless; optional: graphical client)")
    parser.add_argument("--read-result", type=Path,
                        help="show failures and counts from a saved suite result without running tests")
    parser.add_argument("--factorio", type=Path, default=default_factorio())
    parser.add_argument(
        "--mod-under-test",
        type=Path,
        default=MOD_UNDER_TEST,
        help="distributable mod directory or release ZIP",
    )
    parser.add_argument(
        "--dependency-mod-directory", type=Path, default=default_dependency_mods()
    )
    parser.add_argument(
        "--until-tick",
        type=int,
        help=f"override the scenario deadline, capped at {MAX_UNTIL_TICK} ticks",
    )
    parser.add_argument("--timeout-seconds", type=int,
                        help="override the scenario wall-clock limit (default 300 seconds)")
    parser.add_argument("--keep-run-directory", action="store_true")
    scheduling = parser.add_mutually_exclusive_group()
    scheduling.add_argument(
        "-n",
        "--workers",
        type=parse_worker_count,
        default=1,
        metavar="WORKERS",
        help="run tests in parallel; use a positive integer or 'auto' "
             f"(up to {MAX_AUTO_WORKERS} worker slots, {MULTIPLAYER_SLOTS} per multiplayer case)",
    )
    scheduling.add_argument(
        "--worker-slots", type=positive_worker_count, metavar="SLOTS",
        help="use automatic scheduling within a caller-supplied slot budget",
    )
    parser.add_argument(
        "--json",
        dest="json_output",
        action="store_true",
        help="emit one machine-readable suite result instead of progress output",
    )
    parser.add_argument(
        "--result-json",
        type=Path,
        help="write the machine-readable suite result while retaining progress output",
    )
    args = parser.parse_args()
    if args.cases and args.suite:
        parser.error("choose either named scenarios or --suite")
    return args


def format_failure(error: str) -> str:
    return error.replace("\n", "\n    ")


def format_duration(seconds: float) -> str:
    if seconds < 60:
        return f"{seconds:.1f}s"
    minutes, remainder = divmod(seconds, 60)
    if minutes < 60:
        return f"{int(minutes)}m {remainder:.1f}s"
    hours, minutes = divmod(minutes, 60)
    return f"{int(hours)}h {int(minutes)}m {remainder:.1f}s"


# Each Factorio process fans out across dozens of threads while it loads, so
# one worker per core oversubscribes the machine: on 192 cores the suite ran
# slower with 192 workers than with 12. 48 workers is the chosen default cap.
MAX_AUTO_WORKERS = 48
# On eight cores, running two graphical scenarios together took the grid meter
# from 96 to 147 seconds. Reserve that capacity through client joins and reloads.
MULTIPLAYER_SLOTS = 8


def auto_worker_budget() -> int:
    if hasattr(os, "sched_getaffinity"):
        return min(len(os.sched_getaffinity(0)), MAX_AUTO_WORKERS)
    return min(os.cpu_count() or 1, MAX_AUTO_WORKERS)


def positive_worker_count(value: str) -> int:
    try:
        workers = int(value)
    except ValueError as error:
        raise argparse.ArgumentTypeError(
            "worker count must be a positive integer"
        ) from error
    if workers < 1:
        raise argparse.ArgumentTypeError(
            "worker count must be a positive integer"
        )
    return workers


def parse_worker_count(value: str) -> int | str:
    return value if value == "auto" else positive_worker_count(value)


def write_result_json(path: Path | None, result: dict[str, object]) -> None:
    if path is None:
        return
    destination = path.expanduser().resolve()
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(
        json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8"
    )


def run_case(args: argparse.Namespace, case: str) -> dict[str, object]:
    started = time.perf_counter()
    safe_case = "".join(
        character if character.isalnum() or character in "-_" else "-"
        for character in case
    )
    run_directory = run_directories.create(f"factorio-test-{safe_case or 'case'}-")
    success = False
    try:
        result = execute(args, case, run_directory)
        success = True
        result_record = dict(result)
        result_record["duration_seconds"] = time.perf_counter() - started
        if args.keep_run_directory:
            result_record["run_directory"] = str(run_directory)
        return result_record
    except (TestFailure, subprocess.TimeoutExpired, OSError) as error:
        return {
            "case": case,
            "status": "fail",
            "error": str(error),
            "duration_seconds": time.perf_counter() - started,
            "run_directory": str(run_directory),
        }
    finally:
        if success and not args.keep_run_directory:
            shutil.rmtree(run_directory)


def print_case_result(
    index: int, total: int, case: str, result: dict[str, object]
) -> None:
    prefix = f"[{index}/{total}]"
    duration = format_duration(float(result["duration_seconds"]))
    if result.get("status") == "pass":
        assertions = result.get("assertions", "?")
        tick = result.get("tick", "?")
        version = result.get("factorio_version")
        context = f"{assertions} assertions, completed tick {tick}"
        if version is not None:
            context += f", Factorio {version}"
        print(f"{prefix} PASS {case} - {context}, {duration}")
        if "run_directory" in result:
            print(f"      artifacts: {result['run_directory']}")
        return

    print(f"{prefix} FAIL {case} - {duration}")
    print(f"      {format_failure(str(result['error']))}")
    print(f"      artifacts: {result['run_directory']}")


def main() -> int:
    suite_started = time.perf_counter()
    args = parse_arguments()
    if args.read_result:
        suite = json.loads(args.read_result.read_text())
        if args.json_output:
            print(json.dumps(suite, indent=2))
        elif "error" in suite:
            print(f"ERROR: {suite['error']}", file=sys.stderr)
        else:
            for index, result in enumerate(suite["results"], 1):
                if result["status"] != "pass":
                    print_case_result(index, len(suite["results"]), result["case"], result)
            print(f"Result: {suite['passed']} passed, {suite['failed']} failed")
        return 0 if suite["status"] == "pass" else 1
    try:
        suite_name = args.suite or "headless"
        cases = []
        automatic = args.workers == "auto" or args.worker_slots is not None
        budget = args.worker_slots or (auto_worker_budget() if automatic else args.workers)
        deadlines = []
        costs = []
        for case in args.cases or discover_cases():
            metadata = metadata_for(case)
            if not args.cases and not in_suite(metadata, suite_name):
                continue
            cases.append(case)
            deadlines.append(deadline_for(args, metadata))
            multiplayer = automatic and metadata.get("multiplayer")
            costs.append(min(MULTIPLAYER_SLOTS, budget) if multiplayer else 1)
        if not cases:
            raise TestFailure(f"no scenario tests discovered for suite {suite_name}")
    except (TestFailure, OSError) as error:
        failure = {"status": "fail", "error": str(error), "results": [], "passed": 0, "failed": 0,
                   "wall_time_seconds": time.perf_counter() - suite_started}
        write_result_json(args.result_json, failure)
        if args.json_output:
            print(json.dumps(failure))
        else:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1

    total = len(cases)
    worker_count = min(budget, total)
    results: list[dict[str, object] | None] = [None] * total
    if not args.json_output:
        noun = "test" if total == 1 else "tests"
        if automatic:
            workers = f" with {budget} automatic worker slots"
        else:
            workers = f" with {worker_count} workers" if worker_count > 1 else ""
        print(f"Running {total} Factorio scenario {noun}{workers}\n")

    available = budget
    # Multiplayer cases start first and single cases fill the remaining slots.
    # A finished multiplayer case frees its whole reservation, which the next
    # waiting multiplayer case takes first, so the filling cannot starve them.
    pending = sorted(range(total), key=lambda index: -costs[index])
    futures: dict[Future[dict[str, object]], int] = {}
    with ThreadPoolExecutor(max_workers=worker_count) as executor:
        while pending or futures:
            waiting = []
            for index in pending:
                if costs[index] > available:
                    waiting.append(index)
                    continue
                case = cases[index]
                if not args.json_output:
                    print(
                        f"[{index + 1}/{total}] RUN  {case} "
                        f"(deadline tick {deadlines[index]})",
                        flush=True,
                    )
                futures[executor.submit(run_case, args, case)] = index
                available -= costs[index]
            pending = waiting

            completed, _ = wait(futures, return_when=FIRST_COMPLETED)
            for future in completed:
                index = futures.pop(future)
                available += costs[index]
                result = future.result()
                results[index] = result
                if not args.json_output:
                    print_case_result(index + 1, total, cases[index], result)

    completed_results = [result for result in results if result is not None]
    passed = sum(result.get("status") == "pass" for result in completed_results)
    failed = total - passed
    suite = {
        "suite": "named" if args.cases else suite_name,
        "status": "pass" if failed == 0 else "fail",
        "passed": passed,
        "failed": failed,
        "wall_time_seconds": time.perf_counter() - suite_started,
        "results": completed_results,
    }
    if args.json_output:
        print(json.dumps(suite, indent=2, sort_keys=True))
    else:
        print(
            f"\nResult: {passed} passed, {failed} failed in "
            f"{format_duration(float(suite['wall_time_seconds']))}"
        )
    write_result_json(args.result_json, suite)
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.modules["tools.run_factorio_tests"] = sys.modules[__name__]
    raise SystemExit(main())
