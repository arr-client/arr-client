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
            return int(command[-1] in failing), None

        with (
            mock.patch("integration_host.run_file", flutter),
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
                return 1, None
            now[0] += seconds
            return 0, None

        out = io.StringIO()
        with mock.patch("integration_host.run_file", flutter), contextlib.redirect_stdout(out):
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

    def run_scripted(self, script, deadline=100000, env=None):
        """Runs shard 0 of 1 where the nth run of a file gives script[file][n] as (status, reason).
        The status, the output, the files run in order, and the resets."""
        runs = []
        resets = []
        calls = {}

        class Device:
            def reset(self):
                resets.append(len(runs))

        def flutter(command, **_):
            file = command[-1]
            runs.append(file)
            n = calls[file] = calls.get(file, -1) + 1
            return script.get(file, [(0, None)])[n]

        out = io.StringIO()
        with mock.patch("integration_host.run_file", flutter), contextlib.redirect_stdout(out):
            status = integration_shard.main(
                ["0", "1"], self.app, {}, deadline, lambda: 0.0, Device(), env if env is not None else {}
            )
        return status, out.getvalue(), runs, resets

    def test_a_file_that_failed_for_the_infrastructure_is_run_once_more_and_the_retry_is_shown(self):
        a = self.tests[0]
        status, out, runs, resets = self.run_scripted({a: [(1, "the device is offline"), (0, None)]})
        self.assertEqual(status, 0)
        self.assertEqual(runs.count(a), 2)
        self.assertEqual(sorted(set(runs)), sorted(self.tests))
        self.assertEqual(resets, [1])
        self.assertIn(f"::warning::Retrying {a} once (infrastructure): the device is offline", out)
        self.assertIn(f"Retried for the infrastructure, passed: {a}. First failure: the device is offline", out)
        self.assertNotIn("Failed:", out)

    def test_a_file_that_fails_again_after_the_retry_fails_the_shard_by_name_and_is_not_run_a_third_time(self):
        a = self.tests[0]
        status, out, runs, _ = self.run_scripted({a: [(1, "no device"), (1, "no device")]})
        self.assertEqual(status, 1)
        self.assertEqual(runs.count(a), 2)
        self.assertIn(f"Retried for the infrastructure, failed again: {a}", out)
        self.assertIn(f"Failed: {a}", out)
        self.assertIn(f"Failed: {a}. Not run: none.", out)

    def test_a_real_failure_is_never_run_again(self):
        a = self.tests[0]
        status, out, runs, resets = self.run_scripted({a: [(1, None), (0, None)]})
        self.assertEqual(status, 1)
        self.assertEqual(runs.count(a), 1)
        self.assertEqual(resets, [])
        self.assertIn(f"Failed: {a}", out)
        self.assertNotIn("Retried", out)

    def test_a_retry_that_fails_for_a_real_reason_fails_the_shard(self):
        a = self.tests[0]
        status, out, runs, _ = self.run_scripted({a: [(1, "no device"), (1, None)]})
        self.assertEqual(status, 1)
        self.assertEqual(runs.count(a), 2)
        self.assertIn(f"Failed: {a}", out)

    def test_nothing_is_retried_without_the_time_for_it(self):
        a = self.tests[0]
        status, out, runs, _ = self.run_scripted(
            {a: [(1, "no device"), (0, None)]}, deadline=integration_shard.MIN_RETRY - 1
        )
        self.assertEqual(status, 1)
        self.assertEqual(runs.count(a), 1)
        self.assertNotIn("to retry", out)
        self.assertIn(f"Not retried: {a}", out)

    def test_a_device_left_stuck_is_reset_before_the_next_file(self):
        a, b = self.tests[0], self.tests[1]
        status, out, runs, resets = self.run_scripted({a: [(1, "no device"), (1, "no device")]})
        self.assertEqual(status, 1)
        # Once for the retry, once before the next file; none before the files after that.
        self.assertEqual(resets, [1, 2])
        self.assertEqual(runs[:3], [a, a, b])

    def test_a_device_that_cannot_be_reset_means_no_retry(self):
        a = self.tests[0]
        flutter_runs = []

        class Broken:
            def reset(self):
                raise integration_shard.integration_host.HostError("gone")

        def flutter(command, **_):
            flutter_runs.append(command[-1])
            return (1, "no device") if command[-1] == a else (0, None)

        out = io.StringIO()
        with mock.patch("integration_host.run_file", flutter), contextlib.redirect_stdout(out):
            status = integration_shard.main(["0", "1"], self.app, {}, 100000, lambda: 0.0, Broken(), {})
        self.assertEqual(status, 1)
        self.assertEqual(flutter_runs.count(a), 1)
        self.assertIn("The device could not be reset: gone", out.getvalue())

    def test_retries_are_listed_in_the_job_summary(self):
        a = self.tests[0]
        with tempfile.TemporaryDirectory() as directory:
            summary = pathlib.Path(directory) / "summary.md"
            status, _, _, _ = self.run_scripted(
                {a: [(1, "the device is offline"), (0, None)]}, env={"GITHUB_STEP_SUMMARY": str(summary)}
            )
            text = summary.read_text(encoding="utf-8")
        self.assertEqual(status, 0)
        self.assertIn(f"Retried for the infrastructure, passed: `{a}`. First failure: the device is offline", text)

    def test_a_pass_after_a_retry_for_a_screen_that_did_not_show_is_reported_as_a_possible_bug(self):
        a = self.tests[0]
        reason = integration_shard.integration_host.Reason("host action refuse-permission failed: waited 30 s", "ui")
        with tempfile.TemporaryDirectory() as directory:
            summary = pathlib.Path(directory) / "summary.md"
            status, out, runs, _ = self.run_scripted(
                {a: [(1, reason), (0, None)]}, env={"GITHUB_STEP_SUMMARY": str(summary)}
            )
            text = summary.read_text(encoding="utf-8")
        self.assertEqual(status, 0)
        self.assertEqual(runs.count(a), 2)
        self.assertNotIn("infrastructure", out.replace("(infrastructure)", "").replace("for the infrastructure", ""))
        self.assertIn(f"::warning::{a} passed only on a retry", out)
        self.assertIn("possible flaky app or test bug", out)
        self.assertIn("First failure: host action refuse-permission failed: waited 30 s", out)
        self.assertIn(f"Retried, passed: possible flaky app or test bug: `{a}`. First failure: host action", text)

    def test_a_screen_that_did_not_show_twice_fails(self):
        a = self.tests[0]
        reason = integration_shard.integration_host.Reason("waited", "ui")
        status, out, runs, _ = self.run_scripted({a: [(1, reason), (1, reason)]})
        self.assertEqual(status, 1)
        self.assertEqual(runs.count(a), 2)
        self.assertIn(f"Failed: {a}", out)

    def run_stuck(self, deadline):
        """Shard 0 of 1 in which the first file fails for the infrastructure at 10 s and every reset
        takes the longest that it can. The status, the output, the runs, the resets, and the clock."""
        a = self.tests[0]
        now = [0.0]
        runs = []
        resets = []

        class Slowest:
            def reset(self):
                resets.append(now[0])
                now[0] += integration_shard.integration_host.RESET_SECONDS

        def flutter(command, **kwargs):
            runs.append((command[-1], kwargs["timeout"]))
            now[0] += 10
            return (1, "no device") if command[-1] == a else (0, None)

        out = io.StringIO()
        weights = {f: 20 for f in self.tests}
        with mock.patch("integration_host.run_file", flutter), contextlib.redirect_stdout(out):
            status = integration_shard.main(["0", "1"], self.app, weights, deadline, lambda: now[0], Slowest(), {})
        return status, out.getvalue(), runs, resets, now[0]

    def test_a_reset_is_not_started_that_could_end_after_the_deadline(self):
        a, b = self.tests[0], self.tests[1]
        # After a: 10 s. Under MIN_RETRY left: not retried, and no reset for b either.
        deadline = 10 + integration_shard.MIN_RETRY - 1
        status, out, runs, resets, now = self.run_stuck(deadline)
        self.assertEqual(status, 1)
        self.assertEqual([file for file, _ in runs], [a])
        self.assertEqual(resets, [])
        self.assertLessEqual(now, deadline)
        self.assertRegex(out, f"Not run: {b}, for only {integration_shard.MIN_RETRY - 1} s are left.*too little for the reset")
        self.assertIn(f"Not run: {' '.join(self.tests[1:])}.", out)

    def test_no_reset_ever_ends_after_the_deadline_nor_leaves_a_file_no_time(self):
        for spare in range(0, 700, 37):
            deadline = integration_shard.MIN_RETRY + spare
            _, _, runs, resets, now = self.run_stuck(deadline)
            self.assertTrue(all(timeout > 0 for _, timeout in runs), spare)
            for started in resets:
                self.assertLessEqual(started + integration_shard.integration_host.RESET_SECONDS, deadline, spare)

    def test_the_reset_budget_covers_a_run_after_it(self):
        self.assertGreaterEqual(
            integration_shard.MIN_RETRY, integration_shard.integration_host.RESET_SECONDS + integration_shard.MIN_RUN
        )
        # The reset's own waits, as the host script bounds them, are inside the budget.
        host = integration_shard.integration_host
        self.assertGreater(host.RESET_SECONDS, host.DOWN_SECONDS + host.BOOT_SECONDS)

    def test_a_retry_whose_reset_used_the_time_is_not_run_with_no_time(self):
        a = self.tests[0]
        now = [0.0]
        runs = []

        class Slow:
            def reset(self):
                now[0] += 450

        def flutter(command, **kwargs):
            runs.append(kwargs["timeout"])
            return (1, "no device") if command[-1] == a else (0, None)

        out = io.StringIO()
        deadline = integration_shard.MIN_RETRY + 200  # enough to retry, not after the reset
        with mock.patch("integration_host.run_file", flutter), contextlib.redirect_stdout(out):
            integration_shard.main(["0", "1"], self.app, {a: 100}, deadline, lambda: now[0], Slow(), {})
        self.assertRegex(out.getvalue(), f"Not retried: {a}, for only \\d+ s are left after the reset")
        self.assertTrue(all(timeout > 0 for timeout in runs))

    def test_a_shard_outside_the_total_is_refused(self):
        for index, total in [(3, 3), (-1, 3), (0, 0)]:
            with self.assertRaises(ValueError):
                self.run_shard(index, total)


if __name__ == "__main__":
    unittest.main()
