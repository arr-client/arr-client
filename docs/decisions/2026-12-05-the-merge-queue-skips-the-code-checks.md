---
date: 2026-12-05
title: "The merge queue skips the code checks when the tree it tests is one that a pull request run passed"
---

The merge queue skips the code checks when the tree it tests is one that a pull request run passed: the run's `attest` job posts the status `ci-tree-verified` ("tree <hash>") on the pull request's head, and the queue's `changes` step accepts only a success from the Actions bot whose hash is the queue commit's tree. Any other case, or any error, runs the full suite (the fallback); to turn the skip off, delete the `merge_group` branch of `.github/actions/changes/action.yml`
