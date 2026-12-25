<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Upstream bugs

Bugs found in dependencies and tools, with the versions where they were
observed. Add an entry before working around a bug, and remove the
workaround once a fixed version is required by `[compat]`.

| Date | Package or tool | Version | Julia | Description | Workaround | Upstream issue |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-24 | markdownlint-cli2 pre-commit hook | v0.25.0, with pre-commit 4.5.1 | n/a | The hook environment runs `npm install --include=dev`, which installs the development dependencies of markdownlint-cli2. Their engine constraints (for example eslint-plugin-jsdoc 65.7.4 needs Node.js `^22.22.2 \|\| >=24.15.0`) fail on Node.js 18.20.4, 22.12.0 and 24.11.1. | Hook not used; `.markdownlint.yml` kept for editors and a later re-enable. | Not reported yet |
| 2026-12-24 | GitHub Actions hosted runner `macos-latest` (arm64) | runner image of 2026-12-24 | 1.13 | Jobs were never assigned a runner ("The job was not acquired by Runner of type hosted even after multiple attempts"; "Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times") and were cancelled after 15 minutes, which turns the Test workflow red. | macOS removed from the Test matrix; restore it once runners are available again. The artifact job pins `macos-15` and `macos-15-intel`, which the recognition repository uses without the problem (its #371). | GitHub capacity notice in the job annotations |
