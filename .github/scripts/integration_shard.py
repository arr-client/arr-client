"""Runs one shard of the app's integration tests on the connected device.

Usage: integration_shard.py INDEX TOTAL, with INDEX from 0. Every shard divides the same files the
same way: the heaviest first, each to the shard with the least weight so far. The weights are the
seconds a file took in CI, kept in integration_weights.json (check_repo.py asks for a new file to be
added there); a file without a weight still runs, with DEFAULT_WEIGHT. So the shards together run
every file once. A shard with nothing to run fails, as does one in which any file fails or is not run
for want of time. A file that hangs is killed after a time that its weight gives, within the shard's
deadline, and counts as failed.
A file that fails for the infrastructure (the emulator or adb, not the test: see
integration_host.classify) is run once more, after the device is reset, if enough time is left; each
such retry is printed, annotated, and listed in the job summary. A file that fails for what the test
checks is never run again.
Each file is run by integration_host.py, which does for a test what it cannot do from inside the
app. With several devices connected, ANDROID_SERIAL names the one to use.
"""
import json
import os
import pathlib
import subprocess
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
# A reset of the device (up to integration_host.RESET_SECONDS) is not started with less time left
# than it can take and a run of a file after it: a retry, or a file after one that left the device stuck.
MIN_RETRY = integration_host.RESET_SECONDS + MIN_RUN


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


def reset(device, why):
    """Resets the device; whether it came back."""
    print(f"Resetting the device {why}", flush=True)
    try:
        (device or integration_host.Device()).reset()
    except (integration_host.HostError, subprocess.TimeoutExpired) as error:
        print(f"The device could not be reset: {error}", flush=True)
        return False
    return True


POSSIBLE_BUG = "possible flaky app or test bug"


def label(reason, result):
    """How a retry is named in the log and the summary. A file that failed for want of a screen that
    the app should have shown is not called an infrastructure failure: if it passes on the retry (on
    a device with the app removed, and so without its permissions), the app or the test may be
    state dependent, and the pass is reported as such, with the text of the first failure."""
    if integration_host.kind_of(reason) == "ui":
        return f"Retried, {result}: {POSSIBLE_BUG}" if result == "passed" else f"Retried, {result}: the app or the test"
    return f"Retried for the infrastructure, {result}"


def write_summary(index, total, retried, failed, not_run, env):
    """The retries in the job's summary page, where a pass that needed one can be seen."""
    path = env.get("GITHUB_STEP_SUMMARY")
    if not path or not (retried or failed or not_run):
        return
    lines = [f"### Integration shard {index} of {total}", ""]
    lines += [f"- {label(reason, result)}: `{file}`. First failure: {reason}" for file, reason, result in retried]
    lines += [f"- Failed: `{file}`" for file in failed] + [f"- Not run: `{file}`" for file in not_run]
    try:
        with open(path, "a", encoding="utf-8") as summary:
            summary.write("\n".join(lines) + "\n")
    except OSError as error:
        print(f"Could not write the job summary: {error}", flush=True)


def main(args, app=APP, weights=None, deadline=None, clock=time.time, device=None, env=os.environ):
    index, total = map(int, args)
    if deadline is None:
        deadline = deadline_of(env, clock())
    if weights is None:
        weights = load_weights()
    files = shard_files(app, index, total, weights)
    if not files:
        print(f"Shard {index} of {total} has no test file: use no more shards than there are files.")
        return 1
    print(f"Shard {index} of {total} runs: {' '.join(files)}", flush=True)
    # One file per run: in a single run the files after the first fail to start the Dart
    # Development Service.
    # A file that fails or hangs does not keep the others from running: each runs once (twice, if the
    # first run failed for the infrastructure or for a screen that did not show), and the shard fails
    # if any did.
    failed = []
    not_run = []
    retried = []
    dirty = False

    def run(file):
        left = deadline - clock()
        return integration_host.run_file(
            integration_host.test_command(file), cwd=app, timeout=min(timeout(weights, file), left)
        )

    for file in files:
        if dirty:
            # The file before left the device stuck: a reset first, which can take RESET_SECONDS and
            # must end, with MIN_RUN seconds for the file, before the deadline. Else the device is
            # left as it is, and a file that would only hang on it is not run.
            left = deadline - clock()
            if left < MIN_RETRY:
                not_run.append(file)
                print(
                    f"Not run: {file}, for only {max(left, 0):.0f} s are left before the shard's deadline, "
                    "too little for the reset of the device that the file before it left stuck.",
                    flush=True,
                )
                continue
            reset(device, f"before {file}, for the file before it failed without a result")
            dirty = False
        left = deadline - clock()
        if left < MIN_RUN:
            not_run.append(file)
            print(f"Not run: {file}, for only {max(left, 0):.0f} s are left before the shard's deadline.", flush=True)
            continue
        status, reason = run(file)
        if status and reason:
            left = deadline - clock()
            if left < MIN_RETRY:
                print(f"Not retried: {file}, for only {max(left, 0):.0f} s are left.", flush=True)
            elif reset(device, f"to retry {file}: {reason}"):
                if deadline - clock() < MIN_RUN:
                    print(f"Not retried: {file}, for only {max(deadline - clock(), 0):.0f} s are left after the reset.", flush=True)
                else:
                    print(f"::warning::Retrying {file} once ({integration_host.kind_of(reason)}): {reason}", flush=True)
                    first = reason
                    status, reason = run(file)
                    retried.append((file, first, "passed" if not status else "failed again"))
                    reason = reason or first
        if status:
            failed.append(file)
            print(f"Failed: {file}", flush=True)
            # The next file must not start on a device that this one left stuck.
            dirty = bool(reason)
    for file, reason, result in retried:
        print(f"{label(reason, result)}: {file}. First failure: {reason}", flush=True)
        if result == "passed" and integration_host.kind_of(reason) == "ui":
            print(f"::warning::{file} passed only on a retry after a failure of the app's or the test's own screens: {POSSIBLE_BUG}. First failure: {reason}", flush=True)
    write_summary(index, total, retried, failed, not_run, env)
    if failed or not_run:
        print(
            f"Shard {index} of {total} failed. Failed: {' '.join(failed) or 'none'}. "
            f"Not run: {' '.join(not_run) or 'none'}."
        )
    return int(bool(failed or not_run))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
