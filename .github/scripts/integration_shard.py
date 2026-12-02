"""Runs one shard of the app's integration tests on the connected device.

Usage: integration_shard.py INDEX TOTAL, with INDEX from 0. Every shard divides the same files the
same way: the heaviest first, each to the shard with the least weight so far. The weights are the
seconds a file took in CI, kept in integration_weights.json (check_repo.py asks for a new file to be
added there); a file without a weight still runs, with DEFAULT_WEIGHT. So the shards together run
every file once. A shard with nothing to run fails, as does one that does not run all it has.
Each file is run by integration_host.py, which does for a test what it cannot do from inside the
app. With several devices connected, ANDROID_SERIAL names the one to use.
"""
import json
import pathlib
import sys

import integration_host

APP = pathlib.Path(__file__).resolve().parents[2] / "apps/arr_client"
WEIGHTS = pathlib.Path(__file__).with_name("integration_weights.json")
DEFAULT_WEIGHT = 300


def shard_files(app, index, total, weights=None):
    if not 0 <= index < total:
        raise ValueError(f"there is no shard {index} of {total}")
    if weights is None:
        weights = json.loads(WEIGHTS.read_text(encoding="utf-8"))
    for file, weight in weights.items():
        if isinstance(weight, bool) or not isinstance(weight, (int, float)) or not weight > 0:
            raise ValueError(f"{WEIGHTS.name}: the weight of {file} must be a positive number, not {weight!r}")
    files = sorted(p.relative_to(app).as_posix() for p in app.glob("integration_test/**/*_test.dart"))
    loads = [0] * total
    shards = [[] for _ in range(total)]
    for file in sorted(files, key=lambda f: (-weights.get(f, DEFAULT_WEIGHT), f)):
        lightest = loads.index(min(loads))
        loads[lightest] += weights.get(file, DEFAULT_WEIGHT)
        shards[lightest].append(file)
    return sorted(shards[index])


def main(args, app=APP, weights=None):
    index, total = map(int, args)
    files = shard_files(app, index, total, weights)
    if not files:
        print(f"Shard {index} of {total} has no test file: use no more shards than there are files.")
        return 1
    print(f"Shard {index} of {total} runs: {' '.join(files)}", flush=True)
    # One file per run: in a single run the files after the first fail to start the Dart
    # Development Service.
    for position, file in enumerate(files):
        if integration_host.run(integration_host.test_command(file), cwd=app):
            print(f"Failed: {file}. Not run: {' '.join(files[position + 1:]) or 'none'}")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
