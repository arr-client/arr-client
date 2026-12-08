---
date: 2026-12-08
title: "A metadata profile filter value names its server (#493); an older bare id still covers that id on every server"
---

A metadata profile id means something only on its own server, but the facet held the bare id, so two Lidarr servers merged different profiles into one chip. The value is now `id@instanceId`, and the Filters sheet and the applied chips list profiles under each server, as quality profiles and tags are. It stays a facet, not a third `InstanceOptionId` field, because saved filters keep facets and drop quality profiles and tags, and a saved metadata profile filter must not be lost. A bare id saved by an earlier build is not rewritten: it is read as that id on every server, which is what it filtered before, and removing one server's chip leaves the others by name. Removing a server drops its values from the views and the saved filters, and a saved filter left with nothing to filter is removed, and the confirmation says how many; a disabled server's values are hidden and kept; copying a profile moves the values to the copied servers.
