#!/usr/bin/env python3
"""Check all release progression contracts against one resolved prototype dump."""
import argparse
import contextlib
import io
import json
from pathlib import Path
import shutil
import signal
import sys

import analyze_factorio_prereqs as prereqs
from run_factorio_tests import REPOSITORY, TestFailure

PROGRESSION_CONTRACTS = REPOSITORY / "tests/progression"


class ContractTimeout(Exception):
    pass


def check_contracts(data, contracts, timeout):
    if not contracts:
        raise TestFailure("no progression contracts found")

    def expired(signum, frame):
        raise ContractTimeout

    previous_handler = signal.signal(signal.SIGALRM, expired)
    failures = []
    try:
        for contract in contracts:
            output = io.StringIO()
            try:
                signal.alarm(timeout)
                with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
                    status = prereqs.main([f"@{contract}", "--json"], resolved_data=data)
            except ContractTimeout:
                failures.append(f"{contract.name}: exceeded {timeout} seconds")
            else:
                if status:
                    failures.append(f"{contract.name}:\n{output.getvalue()}")
            finally:
                signal.alarm(0)
    finally:
        signal.signal(signal.SIGALRM, previous_handler)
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
    data, directory = prereqs.dump_resolved_data(args)
    try:
        names = json.loads((PROGRESSION_CONTRACTS / "release.json").read_text())["contracts"]
        count = check_contracts(data, [PROGRESSION_CONTRACTS / name for name in names], options.timeout_seconds)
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
