import unittest

import tree_attest as t

TREE = "a" * 40
OTHER = "b" * 40
SHA = "c" * 40
QUEUE = f"refs/heads/gh-readonly-queue/main/pr-287-{SHA}"
ENV = {"GITHUB_EVENT_NAME": "merge_group", "GITHUB_REF": QUEUE, "GITHUB_REPOSITORY": "o/r"}


def status(**changes):
    base = {"context": t.CONTEXT, "state": "success", "description": t.describe(TREE), "creator": {"login": t.CREATOR}}
    return {**base, **changes}


def getter(statuses):
    def get(path):
        if "/pulls/" in path:
            return [{"head": {"sha": SHA}}]
        return [statuses]

    return get


class TreeAttestTest(unittest.TestCase):
    def test_reads_the_pull_request_from_the_queue_branch(self):
        self.assertEqual(t.queue_pr(QUEUE), 287)
        for ref in [None, "", "refs/heads/main", "refs/pull/287/merge", "refs/heads/gh-readonly-queue/main/pr-x-" + SHA,
                    "refs/heads/gh-readonly-queue/main/pr-287-abc", QUEUE + "/extra"]:
            with self.subTest(ref=ref):
                self.assertIsNone(t.queue_pr(ref))

    def test_matches_a_status_for_this_tree_from_the_bot(self):
        self.assertTrue(t.verify(ENV, lambda: TREE, getter([status()])))

    def test_runs_everything_when_the_tree_moved(self):
        self.assertFalse(t.verify(ENV, lambda: OTHER, getter([status()])))

    def test_runs_everything_for_a_status_that_is_not_trusted(self):
        for changed in [
            {"creator": {"login": "someone"}},
            {"creator": None},
            {"state": "failure"},
            {"state": "pending"},
            {"context": "other"},
            {"description": "tree " + OTHER},
        ]:
            with self.subTest(changed=changed):
                self.assertFalse(t.verify(ENV, lambda: TREE, getter([status(**changed)])))

    def test_runs_everything_without_a_status(self):
        self.assertFalse(t.verify(ENV, lambda: TREE, getter([])))

    def test_runs_everything_on_any_error(self):
        def broken(path):
            raise RuntimeError("api down")

        self.assertFalse(t.verify(ENV, lambda: TREE, broken))
        self.assertFalse(t.verify(ENV, lambda: "not a tree", getter([status()])))
        self.assertFalse(t.verify({**ENV, "GITHUB_REPOSITORY": None}, lambda: TREE, getter([status()])))

    def test_only_the_merge_queue_skips(self):
        self.assertFalse(t.verify({**ENV, "GITHUB_EVENT_NAME": "pull_request"}, lambda: TREE, getter([status()])))
        self.assertFalse(t.verify({**ENV, "GITHUB_REF": "refs/heads/main"}, lambda: TREE, getter([status()])))

    def test_attest_posts_the_tree_on_the_head(self):
        calls = []
        t.attest({"GITHUB_REPOSITORY": "o/r", "HEAD_SHA": SHA}, lambda: TREE, calls.append)
        self.assertEqual(len(calls), 1)
        self.assertIn(f"repos/o/r/statuses/{SHA}", calls[0])
        self.assertIn(f"description={t.describe(TREE)}", calls[0])
        self.assertIn("state=success", calls[0])

    def test_attest_refuses_bad_input(self):
        with self.assertRaises(ValueError):
            t.attest({"GITHUB_REPOSITORY": "o/r", "HEAD_SHA": "x"}, lambda: TREE, lambda args: None)
        with self.assertRaises(ValueError):
            t.attest({"GITHUB_REPOSITORY": "o/r", "HEAD_SHA": SHA}, lambda: "x", lambda args: None)


if __name__ == "__main__":
    unittest.main()
