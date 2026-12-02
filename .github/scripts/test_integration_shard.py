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

    def run_timed(self, weights, deadline, took, total=1):
        """The status, the output, and the timeout of each file run by shard 0, on a clock that a
        file moves on by took[file] seconds (a hang takes all its timeout)."""
        now = [0.0]
        timeouts = {}

        def flutter(command, **kwargs):
            file = command[-1]
            timeouts[file] = kwargs["timeout"]
            seconds = took.get(file, 10)
            if seconds is None:  # hangs
                now[0] += kwargs["timeout"]
                return 1
            now[0] += seconds
            return 0

        out = io.StringIO()
        with mock.patch("integration_host.run", flutter), contextlib.redirect_stdout(out):
            status = integration_shard.main(["0", str(total)], self.app, weights, deadline, lambda: now[0])
        return status, out.getvalue(), timeouts

    def test_a_file_runs_with_a_timeout_that_its_weight_gives(self):
        weights = {self.tests[0]: 1000, self.tests[1]: 10}
        status, _, timeouts = self.run_timed(weights, 100000, {})
        self.assertEqual(status, 0)
        self.assertEqual(timeouts[self.tests[0]], 2000)
        self.assertEqual(timeouts[self.tests[1]], integration_shard.MIN_TIMEOUT)
        self.assertEqual(timeouts[self.tests[2]], 2 * integration_shard.DEFAULT_WEIGHT)

    def test_a_hung_heavy_file_is_cut_off_by_the_deadline_not_by_its_own_timeout(self):
        weights = {f: 1000 for f in self.tests}
        status, out, timeouts = self.run_timed(weights, 500, {self.tests[0]: None})
        self.assertEqual(timeouts[self.tests[0]], 500)
        self.assertEqual(status, 1)
        self.assertIn(f"Failed: {self.tests[0]}", out)

    def test_several_hangs_never_pass_the_deadline_and_the_rest_are_reported_not_run(self):
        weights = {f: 100 for f in self.tests}
        took = {f: None for f in self.tests}
        status, out, timeouts = self.run_timed(weights, 700, took)
        # 200 s each: 200, 400, 600, then 100 s are left, then 0.
        self.assertEqual([timeouts[f] for f in self.tests[:4]], [200, 200, 200, 100])
        self.assertEqual(status, 1)
        for file in self.tests[4:]:
            self.assertNotIn(file, timeouts)
            self.assertRegex(out, f"Not run: {file}")
        self.assertIn(f"Not run: {' '.join(self.tests[4:])}.", out)

    def test_a_deadline_reached_with_files_left_fails_the_shard_naming_them(self):
        status, out, timeouts = self.run_timed({}, 100, {self.tests[0]: 50})
        self.assertEqual(list(timeouts), [self.tests[0]])
        self.assertEqual(status, 1)
        self.assertIn(f"Not run: {' '.join(self.tests[1:])}.", out)

    def test_the_deadline_comes_from_the_environment(self):
        self.assertEqual(integration_shard.deadline_of({"INTEGRATION_DEADLINE": "1234.5"}, 0), 1234.5)
        self.assertEqual(integration_shard.deadline_of({}, 100), 100 + integration_shard.DEFAULT_BUDGET)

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
