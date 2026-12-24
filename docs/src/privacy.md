<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Privacy

Handwriting is personal data: a style profile can identify its writer. The
graphometry functions (milestone 0.0.6) follow these rules, and the
rest of the package already follows the first one.

- **Local only.** The package never accesses the network. It never uploads
  ink, profiles or results, and it never fetches data referenced by an
  InkML document.
- **Private files.** `write(path, p::StyleProfile)` creates the file with
  mode `600` (owner read and write only).
- **No accidental commits.** `write(path, p::StyleProfile)` refuses a path
  inside a git work tree unless the call passes `force = true`.
- **Publishable populations only.** A `PopulationProfile` is marked
  publishable only when it pools at least five writers. Individual style
  profiles are never publishable.
- **Synthetic examples.** Documentation, tests and examples use synthetic
  writers only, such as the school hands of the InkCommons cursive engine.
- **Pseudonymous keys.** The InkML `hand` annotation holds a synthetic hand
  preset or a consented pseudonymous writer key, never a name or another
  personal identifier.

These rules follow the decision on graphometry of the InkCommons
recognition project (ADR 0043).
