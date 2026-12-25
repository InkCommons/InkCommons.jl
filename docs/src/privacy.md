<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Privacy

Handwriting is personal data: a style profile can identify its writer. The
graphometry functions (milestone 0.0.6) follow these rules, and the
rest of the package already follows the first one.

- **Local only.** The package never uploads ink, profiles or results, and
  it never fetches data referenced by an InkML document. Recognition runs
  on the machine. Its only network access is the download of the published
  model files from the Hugging Face Hub, at pinned revisions with SHA-256
  checks, on first use (see [Recognition](recognition.md)); no ink, text
  or result is sent with it. Synthesis needs no model and no network.
  Gesture reports are computed on the machine too; they hold the text and
  links to the writer's ink, so treat them like the ink.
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
