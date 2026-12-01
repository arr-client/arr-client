"""Runs one shard of the app's integration tests on the connected device.

Usage: integration_shard.py INDEX TOTAL, with INDEX from 0. Every shard sorts the same files and
takes each TOTAL-th one, so that the shards together run every file once and a new file needs no
list to be added to. A shard with nothing to run fails, as does one that does not run all it has.
Each file is run by integration_host.py, which does for a test what it cannot do from inside the
app. With several devices connected, ANDROID_SERIAL names the one to use.
"""
import pathlib
import sys

import integration_host

APP = pathlib.Path(__file__).resolve().parents[2] / "apps/arr_client"


def shard_files(app, index, total):
    if not 0 <= index < total:
        raise ValueError(f"there is no shard {index} of {total}")
    files = sorted(p.relative_to(app).as_posix() for p in app.glob("integration_test/**/*_test.dart"))
    return files[index::total]


def main(args, app=APP):
    index, total = map(int, args)
    files = shard_files(app, index, total)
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
