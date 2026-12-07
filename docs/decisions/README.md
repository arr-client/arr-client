# Decision records

One decision, one file. Add a new file; never edit an index, because there is none. A directory listing is
the list, newest last by date. Two pull requests that each add a decision then never touch the same line,
so neither turns the other conflicted.

## Adding one

Create `docs/decisions/YYYY-MM-DD-short-slug.md`. The date is the day the decision was made, the slug is a
few lowercase words with hyphens, and no other file may have the same name.

```
---
date: 2026-12-07
title: "One line that says what was decided"
---

The decision, with the reason and the issue and pull request numbers it refers to.
```

The `repo-checks` job (`.github/scripts/check_repo.py`) fails a file that has no front matter, a `date`
that is not a date or that differs from the date in its name, an empty `title`, or an empty body.

## Rules

- The text of an old decision is not rewritten. To change a decision, add a new file that says it
  replaces the earlier one and names it.
- Reasons for code go here or in the pull request description, never in a comment (see the coding
  standards).
- Open items for the owner are in [decisions.md](../decisions.md), under Open.
- The files of 2026-11-26 to 2026-12-06 were made from the rows of the former table in `decisions.md` by
  `tool/split_decisions.py`; the body of each file is the row text unchanged.
