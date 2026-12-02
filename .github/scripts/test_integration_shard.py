import contextlib
import io
import json
import os
import pathlib
import tempfile
import unittest
from unittest import mock

import integration_shard


class IntegrationShardTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.app = pathlib.Path(directory.name)
        self.tests = [f"integration_test/{name}_test.dart" for name in "abcde"]
        self.tests.append("integration_test/more/f_test.dart")
        for file in [*self.tests, "integration_test/support/harness.dart", "test/g_test.dart"]:
            (self.app / file).parent.mkdir(parents=True, exist_ok=True)
            (self.app / file).touch()

    def run_shard(self, index, total, failing=(), env=None, weights=None):
        """The exit status of a shard, and the files it ran."""
        ran = []
        self.commands = []

        def flutter(command, **_):
            self.commands.append(command)
            ran.append(command[-1])
            return int(command[-1] in failing)

        with (
            mock.patch("integration_host.run", flutter),
            mock.patch.dict(os.environ, env or {}, clear=True),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            status = integration_shard.main([str(index), str(total)], self.app, weights)
        return status, ran

    def test_the_shards_run_every_file_exactly_once_and_evenly(self):
        for total in range(1, len(self.tests) + 1):
            runs = [self.run_shard(index, total) for index in range(total)]
            self.assertEqual([status for status, _ in runs], [0] * total)
            self.assertEqual(sorted(f for _, ran in runs for f in ran), sorted(self.tests))
            sizes = [len(ran) for _, ran in runs]
            self.assertLessEqual(max(sizes) - min(sizes), 1)

    def test_the_weights_even_out_the_time(self):
        weights = {self.tests[0]: 100, **{f: 10 for f in self.tests[1:]}}
        runs = [self.run_shard(index, 2, weights=weights)[1] for index in range(2)]
        self.assertIn([self.tests[0]], runs)
        self.assertEqual(sorted(f for ran in runs for f in ran), sorted(self.tests))

    def test_a_file_without_a_weight_still_runs_once(self):
        weights = {f: 50 for f in self.tests[1:]}
        for total in range(1, len(self.tests) + 1):
            runs = [self.run_shard(index, total, weights=weights)[1] for index in range(total)]
            self.assertEqual(sorted(f for ran in runs for f in ran), sorted(self.tests))

    def test_a_weight_that_is_not_a_positive_number_is_refused(self):
        for bad in ["60", None, 0, -5, True, [1]]:
            with self.assertRaisesRegex(ValueError, "must be a positive number"):
                self.run_shard(0, 2, weights={self.tests[0]: bad})

    def test_the_checked_in_weights_name_the_files_there_are(self):
        app = integration_shard.APP
        names = {p.relative_to(app).as_posix() for p in app.glob("integration_test/**/*_test.dart")}
        weights = json.loads(integration_shard.WEIGHTS.read_text(encoding="utf-8"))
        self.assertEqual(set(weights), names)

    def test_a_shard_without_a_file_fails(self):
        total = len(self.tests) + 1
        self.assertEqual(self.run_shard(total - 1, total), (1, []))

    def test_a_failed_file_fails_the_shard(self):
        for failing in self.tests:
            status, ran = self.run_shard(0, 1, failing=[failing])
            self.assertEqual(status, 1)
            # The files after the failed one still run, each once.
            self.assertEqual(sorted(ran), sorted(self.tests))

    def test_a_file_runs_with_a_timeout_that_its_weight_gives(self):
        weights = {self.tests[0]: 1000, self.tests[1]: 10}
        timeouts = {}

        def flutter(command, **kwargs):
            timeouts[command[-1]] = kwargs["timeout"]
            return 0

        with mock.patch("integration_host.run", flutter), contextlib.redirect_stdout(io.StringIO()):
            integration_shard.main(["0", "1"], self.app, weights)
        self.assertEqual(timeouts[self.tests[0]], 4000)
        self.assertEqual(timeouts[self.tests[1]], 300)
        self.assertEqual(timeouts[self.tests[2]], 4 * integration_shard.DEFAULT_WEIGHT)

    def test_android_serial_names_the_device(self):
        flutter = ["flutter", "test", "--reporter", "expanded"]
        self.run_shard(0, len(self.tests))
        self.assertEqual(self.commands[0][:-1], flutter)
        self.run_shard(0, len(self.tests), env={"ANDROID_SERIAL": "emulator-5554"})
        self.assertEqual(self.commands[0][:-1], [*flutter, "-d", "emulator-5554"])

    def test_a_shard_outside_the_total_is_refused(self):
        for index, total in [(3, 3), (-1, 3), (0, 0)]:
            with self.assertRaises(ValueError):
                self.run_shard(index, total)


if __name__ == "__main__":
    unittest.main()
