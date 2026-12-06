#!/usr/bin/env python3
"""Check all release progression contracts against one resolved prototype dump."""
import argparse
from concurrent.futures import ProcessPoolExecutor
import contextlib
import io
import itertools
import json
import multiprocessing
from pathlib import Path
import shutil
import signal
import sys

import analyze_factorio_prereqs as prereqs
from run_factorio_tests import REPOSITORY, TestFailure, auto_worker_budget

PROGRESSION_CONTRACTS = REPOSITORY / "tests/progression"


class ContractTimeout(Exception):
    pass


def expired(signum, frame):
    raise ContractTimeout


# Resolved prototypes of a worker process.
worker_data = {}


def load_prototypes(data_raw):
    worker_data["prototypes"] = json.loads(data_raw.read_text(encoding="utf-8"))


def check_contract(contract, timeout):
    """Return the failure report of one contract, or None when it passes."""
    output = io.StringIO()
    previous_handler = signal.signal(signal.SIGALRM, expired)
    try:
        signal.alarm(timeout)
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
            status = prereqs.main([f"@{contract}", "--json"], resolved_data=worker_data["prototypes"])
    except ContractTimeout:
        return f"{contract.name}: exceeded {timeout} seconds"
    finally:
        signal.alarm(0)
        signal.signal(signal.SIGALRM, previous_handler)
    return f"{contract.name}:\n{output.getvalue()}" if status else None


def check_contracts(data_raw, contracts, timeout):
    """Check contracts in parallel worker processes and report failures in contract order.

    Contracts are independent CPU-bound analyses of read-only prototypes. Each spawned
    worker parses the dump once; forking the caller could copy a lock another thread holds.
    """
    if not contracts:
        raise TestFailure("no progression contracts found")
    workers = min(auto_worker_budget(), len(contracts))
    with ProcessPoolExecutor(workers, mp_context=multiprocessing.get_context("spawn"),
                             initializer=load_prototypes, initargs=(data_raw,)) as pool:
        failures = [failure for failure in pool.map(check_contract, contracts, itertools.repeat(timeout))
                    if failure]
    if failures:
        raise TestFailure("\n\n".join(failures))
    return len(contracts)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-raw", type=Path, help="use the packaged release's prototype dump")
    parser.add_argument("--timeout-seconds", type=int, default=300, help="time limit per contract")
    options = parser.parse_args()
    if options.timeout_seconds <= 0:
        parser.error("--timeout-seconds must be positive")
    args = prereqs.parse_arguments([])
    args.data_raw = options.data_raw
    _, directory = prereqs.dump_resolved_data(args)
    data_raw = options.data_raw if directory is None else directory / "script-output/data-raw-dump.json"
    try:
        names = json.loads((PROGRESSION_CONTRACTS / "release.json").read_text())["contracts"]
        count = check_contracts(data_raw, [PROGRESSION_CONTRACTS / name for name in names], options.timeout_seconds)
    except TestFailure as error:
        print(error, file=sys.stderr)
        return 1
    finally:
        if directory is not None:
            shutil.rmtree(directory)
    print(f"{count} progression contracts passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
