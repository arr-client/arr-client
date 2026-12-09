---
date: 2026-12-09
title: "The Prowlarr minimum is 1.17.2.4511, not 1.0 (#523, #539)"
---

## Decision

The app refuses a Prowlarr older than 1.17.2.4511 as too old. The module's minimum was 1.0; the tested version stays 3.1.0.5799.

## Evidence

The real-server round of #523 drove the app's grab against throwaway Prowlarr containers with a fake indexer and stub download clients. Before 1.17 the answers are wrong for a write: on 1.0.1.2220 and 1.2.2.2699 a grab of a result whose indexer link fails and a grab of an expired result both answered 200 with nothing sent, so the app would have said the grab was accepted; on 1.0.1.2220, 1.2.2.2699, 1.11.4.4173 and 1.15.0.4361 a `downloadClientId` was ignored (a client that refuses, and a client id that does not exist, both answered 200 and the download went to the client chosen by priority). On 1.17.2.4511, 1.19.0.4568, 1.29.2.4915, 2.7.0.5723 and 3.1.0.5799 the failed grabs answer 409 and 404 and an unusable client answers 500. 1.17.2.4511 is the earliest version seen to do so; versions between 1.15.0.4361 and 1.17.2.4511 were not run, so the minimum is conservative. A search sent without `limit` answers an empty list up to 1.29.2; the app always sends `limit=100`.

The refusal is `UnsupportedVersion`, as for the other services. A person on an older Prowlarr is told to update it.
