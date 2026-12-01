import contextlib
import io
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

    def run_shard(self, index, total, failing=(), env=None):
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
            status = integration_shard.main([str(index), str(total)], self.app)
        return status, ran

    def test_the_shards_run_every_file_exactly_once_and_evenly(self):
        for total in range(1, len(self.tests) + 1):
            runs = [self.run_shard(index, total) for index in range(total)]
            self.assertEqual([status for status, _ in runs], [0] * total)
            self.assertEqual(sorted(f for _, ran in runs for f in ran), sorted(self.tests))
            sizes = [len(ran) for _, ran in runs]
            self.assertLessEqual(max(sizes) - min(sizes), 1)

    def test_a_shard_without_a_file_fails(self):
        total = len(self.tests) + 1
        self.assertEqual(self.run_shard(total - 1, total), (1, []))

    def test_a_failed_file_fails_the_shard(self):
        for failing in self.tests:
            status, _ = self.run_shard(0, 1, failing=[failing])
            self.assertEqual(status, 1)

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
