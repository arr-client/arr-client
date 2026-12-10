---
date: 2026-12-09
title: "Bazarr providers screen: good, throttled and failing, read only, from a closed model"
---

Issue #547. A Providers screen explains why a search found nothing. Read only.

- One read: `GET api/providers`, with no query. Bazarr answers `{"data": [{"name", "status", "retry"}]}`. Only those three
  fields are read; any other field in an entry or beside `data` is dropped when the answer is decoded, so a provider
  account (user name, password, token, key, address) cannot reach the model, the screen, the log or a cache. The
  allow-list permits exactly this read: `?history=true` and every write to `providers`, including `action=reset`, are
  refused.
- The state comes from the two texts Bazarr gives. `Good` is good. Any other status with a retry time is throttled; any
  other status with `-` as the retry is failing; no status is unknown. Throttled come first, then failing, unknown and
  good, each by name.
- The reason (Bazarr's status, an exception class name such as `ConfigurationError`) and the retry (Bazarr's own words,
  such as `in 12 hours`) are shown as text, and only when they have the shape Bazarr uses: a plain identifier, and
  `now` or `in` followed by a short count of time units. Anything else is not shown, so a status that carried free text,
  a message with a login or a key for example, shows only its state.
- Colours are the shared item state colours (good: downloaded, throttled: needs attention, failing: missing, unknown:
  unmonitored), each with an icon and the word; a screen reader hears the state first, then the name, reason and retry.
- No reset. Resetting clears every throttle and invites requests to providers that asked Bazarr to stop, and it changes
  server state; the screen says it is done in Bazarr. This follows the product owner's reading of the scope in the
  Bazarr parity audit.
- The screen opens from a button on the Subtitles page, and the manual search offers it when the providers offered
  nothing. Nothing is stored on the device.
- The fixture is a recording of Bazarr 1.6.2 (a throwaway container with three providers enabled and no network, so one
  was throttled), sanitised by the fixture sanitiser; its closed allow-list gained the provider names, the throttle
  reasons and the retry shape. There is no recording of 1.5.x, so the answer of that
  version was not seen.
