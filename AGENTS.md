# Rules for AI coding agents

This file is read by AI coding agents (Claude, GitHub Copilot, Cursor,
etc.) operating in sas-technology repositories. It does not
auto-propagate — copy it into a repo that wants these rules applied to
its own agent sessions.

## Hard rules

1. **Never commit real student, staff, or family data.** No names,
   emails, grades, attendance, health, or disciplinary records in code,
   tests, fixtures, logs, or commit messages — synthetic data only.
2. **Never commit secrets.** API keys, tokens, passwords, connection
   strings, service-account JSON — all go in environment variables or
   the platform's secret store, never in the repo.
3. **Review is optional; green checks are not.** The org ruleset needs
   no approving review, so an agent may merge a PR it opened, or turn on
   auto-merge, once every required check is green and the tests have passed
   locally (rule 6), for any release below a major version. A major version
   is only ever released by a person. Agents never bypass branch protection (no `--admin`, no override) and
   never change rulesets, secrets or settings without being asked.
4. **Don't weaken security or CI controls to make a task easier** —
   no disabling tests, linters, or required checks to get a change
   through; no `--no-verify`, no silently loosening a GitHub ruleset.
5. **Flag anything uncertain** rather than guessing on: data retention
   rules, FERPA/COPPA-adjacent handling, third-party integrations that
   touch student data, or infra/production changes. Ask a human.
6. **Run the tests on your own machine before every push.** GitHub runs
   one small required check, `Org check`: lint on the files you changed and
   the version rule. It does not run the repo's tests for you, and it
   cannot tell whether you ran them, so this rule is what protects `main`.
   - Run everything the repo has: tests, type check, lint, build. The
     commands are in its `README.md`, `CLAUDE.md`, `package.json` scripts or
     `Makefile`.
   - Push only when they pass, and list the commands and their results in
     the PR description.
   - Can't run one (a missing tool or account)? Say which in the PR, and
     leave it as a draft.
   - Push a finished change once, not commit by commit. Every push to a
     private repo uses paid minutes.
   - Don't add a workflow that repeats the org check or the local tests.
   - This changes where the tests run, not whether they have to pass.
     Rule 4 still stands.

## Pull request hygiene

Every PR an agent opens, in any repo:

- **Assign the requesting human** as assignee (`--assignee <login>`). Never
  leave a PR unassigned, and never assign the agent.
- **Add labels**: one `type:` label (`type: feature`, `type: bug`,
  `type: chore`, `type: docs`, `type: security`, `type: release`) plus any
  repo-specific ones. Org standard labels exist in every repo.
- **Target `main`.** The org is trunk-based: there is no `staging` branch.
  Open a short-lived branch, get the PR reviewed and merged to `main`; a
  merge to `main` is the release (see `main-release.yml`). Never create a
  `staging` branch.
- **Fill in the PR template**: what changed and why, the related issue, the
  checklist, and the AI-assistance note.
- The org workflow `pr-metadata.yml` fills in a missing assignee and label as
  a backstop; don't rely on it.

## Expected behavior

- Follow this repo's own `CONTRIBUTING.md` and lint/format config
  (falls back to the org defaults in `sas-technology/.github` if the
  repo doesn't have its own).
- Keep changes scoped to what was asked; don't opportunistically
  refactor unrelated code in the same PR.
- Explain non-obvious changes in the PR description, not just in code
  comments.
- When generating a commit or PR authored with AI assistance, it's
  fine (and encouraged) to note that in the PR description.

## Scope

These rules apply to agent sessions working inside sas-technology
repositories. They are guidance for how an agent should behave here,
not a legal agreement.
