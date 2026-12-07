---
date: 2026-12-07
title: "Export is still refused while a service of a type the build lacks is saved, but now names those services and says what to do (#174)"
---

`SetupBackup.export` returns the new `BackupProblem.unsupportedService` instead of `invalidContent` when a saved instance belongs to a module the build does not have, and `SetupBackup.unsupportedInstances` lists them by name and service type. The export screen says which services block the export and that removing them under Services lets the export go ahead (`exportUnsupported`). Leaving them out was not chosen: a file that silently or knowingly drops saved services would not restore the setup, and the choice of what a backup may omit belongs with the backup format (#114). Only a fork or a build that drops a module can reach this.
