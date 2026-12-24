<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Security policy

## Supported versions

InkCommons.jl is in its `0.0.x` milestones. Only the latest commit of the
`main` branch receives security fixes.

## Reporting a vulnerability

Please do **not** open a public issue for a vulnerability.

Report it privately through GitHub Security Advisories:

1. Go to the [Security tab](https://github.com/InkCommons/InkCommons.jl/security)
   of the repository.
2. Choose **Report a vulnerability** (or open
   <https://github.com/InkCommons/InkCommons.jl/security/advisories/new>).
3. Describe the issue, the affected versions, and how to reproduce it.

The maintainers acknowledge reports within seven days, agree on a fix and a
disclosure date with the reporter, and publish a GitHub Security Advisory
(GHSA) once a fix is available, crediting the reporter unless they prefer
otherwise.

## Scope

Relevant reports include, for example, crashes or excessive resource use
when reading a crafted InkML document, any network access by the package,
and any leak of personal data from style profiles (see the privacy page of
the documentation).
