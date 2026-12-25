<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Privacy

Handwriting is personal data: a style profile can identify its writer. The
style profile functions ([Style profiles](graphometry.md)) follow these
rules, and the rest of the package follows the first one.

- **Local only.** The package never uploads ink, profiles or results, and
  it never fetches data referenced by an InkML document. Recognition runs
  on the machine. Its only network accesses are two downloads on first use,
  with nothing sent but the request for the file: the engine library from
  its GitHub release, checked by SHA-256 and tree hash (none when
  `INKCOMMONS_LIB` names a local build), and the published model files
  from the Hugging Face Hub, at pinned revisions with SHA-256 checks (see
  [Recognition](recognition.md)). No ink, text or result is sent. Synthesis
  needs no model.
  Gesture reports are computed on the machine too; they hold the text and
  links to the writer's ink, so treat them like the ink. Style profiles,
  populations and comparisons are computed on the machine as well; the
  only network access of `profile` is the same pinned model download, for
  the text-to-ink alignment.
- **Summaries only.** A style profile holds summaries: no ink, no text, no
  per-line values, no names or paths, and the month of creation without
  the day. It still describes one writer, so it is personal data.
- **Private files.** `write(path, p::StyleProfile)` and
  `write(path, pop::PopulationProfile)` create the file with mode `600`
  (owner read and write only), through a temporary file in the same
  directory, and check the document against the schema first.
- **No accidental commits.** `write` refuses a path inside a git work tree
  unless the call passes `force = true`.
- **Publishable populations only.** A `PopulationProfile` is publishable
  only when it pools at least five writers. Only its exported form is
  written, with every element measured by fewer than five writers reduced
  to its status; the pooled profile and the writers' own profiles
  (`pop.members`) stay in memory. Individual style profiles are never
  publishable.
- **Ink in a writer's style.** `synthesize(text, p::StyleProfile)` from an
  individual profile imitates that writer: treat the ink as personal data.
  Ink to publish comes only from a publishable population.
- **Synthetic examples.** Documentation, tests and examples use synthetic
  writers only, such as the school hands of the InkCommons cursive engine.
- **Pseudonymous keys.** The InkML `hand` annotation holds a synthetic hand
  preset or a consented pseudonymous writer key, never a name or another
  personal identifier.

These rules follow the decision on graphometry of the InkCommons
recognition project (ADR 0043).
