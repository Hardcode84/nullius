#!/usr/bin/env python3
"""Exercise the five Vulcanus entity recipes on the current or historical mod."""
import argparse
import json
from pathlib import Path
import subprocess
from types import SimpleNamespace
import zipfile

from build_release import prepare_release_mods
from run_factorio_tests import (
    MOD_UNDER_TEST, REPOSITORY, SCENARIOS, TEST_SUPPORT_MOD, TestFailure,
    default_dependency_mods, execute, metadata_for, prepare_config, run_factorio,
    supported_factorio_version, tail,
)
import run_directories

CASE = "vulcanus-entity-recipes"


def run(factorio):
    installation = factorio.resolve().parents[2]
    version = json.loads((installation / "data/base/info.json").read_text())["version"]
    series = supported_factorio_version(".".join(version.split(".")[:2]))
    work = run_directories.create("vulcanus-recipe-compat-")
    if series == "2.1":
        args = SimpleNamespace(factorio=factorio, dependency_mod_directory=default_dependency_mods(),
                               mod_under_test=MOD_UNDER_TEST, until_tick=None, timeout_seconds=180)
        result = execute(args, CASE, work)
    else:
        archive = work / "nullius-star_0.0.3.zip"
        subprocess.run(["git", "archive", "--format=zip", "-o", str(archive), "v0.0.3", "nullius-star"],
                       cwd=REPOSITORY, check=True)
        mods = work / "mods"
        prepare_release_mods(mods, installation / "mods", archive, historical_quality=True)
        (mods / archive.name).unlink()
        with zipfile.ZipFile(archive) as source:
            source.extractall(mods)
        mod = mods / "nullius-star"
        (mod / "scenarios").symlink_to(SCENARIOS, target_is_directory=True)
        (mod / "factorio-version.lua").symlink_to(MOD_UNDER_TEST / "factorio-version.lua")
        with (mod / "data-final-fixes.lua").open("a") as final:
            for fixture in ("void-products", CASE):
                (mod / (fixture + ".lua")).symlink_to(TEST_SUPPORT_MOD / (fixture + ".lua"))
                final.write(f'\nrequire("{fixture}")\n')
        common = [str(factorio), "--config", str(prepare_config(work, factorio)),
                  "--mod-directory", str(mods), "--disable-audio"]
        save = work / "saves/nullius-star" / (CASE + ".zip")
        for label, options in (("compile", ["--scenario2map", "nullius-star/" + CASE]),
                               ("run", ["--load-game", str(save), "--until-tick", str(metadata_for(CASE)["until_tick"])])):
            log = work / (label + ".log")
            if run_factorio(common + options, log, 180).returncode:
                raise TestFailure(f"{label} failed; artifacts: {work}\n{tail(log)}")
        result = json.loads((work / "script-output/factorio-tests" / (CASE + ".json")).read_text())
    if result["status"] != "pass" or result["recipes"] != 5:
        raise TestFailure(f"Vulcanus recipe contract failed: {result}")
    return {"artifacts": str(work), **result}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factorio", type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(run(args.factorio.expanduser().resolve()), indent=2))
