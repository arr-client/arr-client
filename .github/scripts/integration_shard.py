"""Runs one shard of the app's integration tests on the connected device.

Usage: integration_shard.py INDEX TOTAL, with INDEX from 0. Every shard divides the same files the
same way: the heaviest first, each to the shard with the least weight so far. The weights are the
seconds a file took in CI, kept in integration_weights.json (check_repo.py asks for a new file to be
added there); a file without a weight still runs, with DEFAULT_WEIGHT. So the shards together run
every file once. A shard with nothing to run fails, as does one in which any file fails or is not run
for want of time. A file that hangs is killed after a time that its weight gives, within the shard's
deadline, and counts as failed.
Each file is run by integration_host.py, which does for a test what it cannot do from inside the
app. With several devices connected, ANDROID_SERIAL names the one to use.
"""
import json
import os
import pathlib
import sys
import time

import integration_host

APP = pathlib.Path(__file__).resolve().parents[2] / "apps/arr_client"
WEIGHTS = pathlib.Path(__file__).with_name("integration_weights.json")
DEFAULT_WEIGHT = 300
# A file that takes longer than TIMEOUT_FACTOR times its weight, but at least MIN_TIMEOUT seconds, is
# hung: it is killed and fails. No file gets more than the time left to the shard's deadline, which
# comes before the job's own time limit, so that a hang is reported, not cancelled without a word.
# The deadline is the epoch second in INTEGRATION_DEADLINE (the workflow sets it from the start of
# the job); without it, DEFAULT_BUDGET seconds from the start of the script. A file is not started
# with less than MIN_RUN seconds left: it is reported as not run, which fails the shard.
TIMEOUT_FACTOR = 2
MIN_TIMEOUT = 180
MIN_RUN = 60
DEFAULT_BUDGET = 1200


def timeout(weights, file):
    return max(MIN_TIMEOUT, TIMEOUT_FACTOR * weights.get(file, DEFAULT_WEIGHT))


def deadline_of(env, now):
    return float(env["INTEGRATION_DEADLINE"]) if env.get("INTEGRATION_DEADLINE") else now + DEFAULT_BUDGET


def load_weights():
    return json.loads(WEIGHTS.read_text(encoding="utf-8"))


def shard_files(app, index, total, weights):
    if not 0 <= index < total:
        raise ValueError(f"there is no shard {index} of {total}")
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


def main(args, app=APP, weights=None, deadline=None, clock=time.time):
    index, total = map(int, args)
    if deadline is None:
        deadline = deadline_of(os.environ, clock())
    if weights is None:
        weights = load_weights()
    files = shard_files(app, index, total, weights)
    if not files:
        print(f"Shard {index} of {total} has no test file: use no more shards than there are files.")
        return 1
    print(f"Shard {index} of {total} runs: {' '.join(files)}", flush=True)
    # One file per run: in a single run the files after the first fail to start the Dart
    # Development Service.
    # A file that fails or hangs does not keep the others from running: each runs once, and the
    # shard fails if any did.
    failed = []
    not_run = []
    for file in files:
        left = deadline - clock()
        if left < MIN_RUN:
            not_run.append(file)
            print(f"Not run: {file}, for only {max(left, 0):.0f} s are left before the shard's deadline.", flush=True)
        elif integration_host.run(
            integration_host.test_command(file), cwd=app, timeout=min(timeout(weights, file), left)
        ):
            failed.append(file)
            print(f"Failed: {file}", flush=True)
    if failed or not_run:
        print(
            f"Shard {index} of {total} failed. Failed: {' '.join(failed) or 'none'}. "
            f"Not run: {' '.join(not_run) or 'none'}."
        )
    return int(bool(failed or not_run))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
