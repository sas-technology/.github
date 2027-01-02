# Contributing

Thanks for contributing to an SAS Technology project. This document
covers the workflow that applies across the org unless a repository's
own `CONTRIBUTING.md` says otherwise.

## Before you start

- Check open issues/PRs first so work isn't duplicated.
- For anything non-trivial, open an issue describing the change
  before writing code — it's a lot cheaper to redirect a plan than a
  finished PR.

## Branches

- Branch off the repository's default branch.
- Name branches descriptively, e.g. `<github-username>/<short-description>`
  or `fix/<short-description>`.
- Don't push directly to the default branch — every change goes
  through a pull request (see [`github-rulesets/`](./github-rulesets/)
  for the org's branch rules).

## Commits

- Prefer [Conventional Commits](https://www.conventionalcommits.org/)
  style (`fix:`, `feat:`, `chore:`, `docs:`, …) — it makes history and
  changelogs easier to read, but it is a convention here, not a
  CI-enforced requirement.
- Write commit messages that explain **why**, not just what changed.

## Pull requests

- Keep PRs focused — one logical change per PR.
- Fill in the PR template; link the issue it closes, if any.
- Run the repo's tests on your own machine before you push, and say in the
  PR what you ran. GitHub does not run them for you.
- The one required check, [`Org check`](./.github/workflows/org-lint.yml),
  must pass before merge. You can run its lint locally too: see
  [`lint.sh`](./.github/actions/lint/lint.sh).
- Review approval is optional: the org ruleset (see
  [`github-rulesets/org-wide-main-protection.json`](./github-rulesets/org-wide-main-protection.json))
  requires none. Every required check must be green and review threads
  resolved before merge.
- Squash, rebase, or merge commits are all accepted; pick whichever keeps
  history readable for the change.

## Pull request metadata

Every PR has an assignee (you, as author), at least one `type:` label and a
filled-in description. The org workflow `pr-metadata.yml` adds a missing
assignee and label for you, but fill the description in yourself.

## Code review

- Reviewers: focus on correctness, security, and maintainability
  first; style nits last (and ideally caught by lint/format tooling,
  not a human).
- Authors: respond to every comment, even if just to say "done" or
  explain why not.

## AI-assisted contributions

If you use an AI coding assistant (Claude, Copilot, etc.) to help
with a contribution, see [`AGENTS.md`](./AGENTS.md). You're still the
accountable author of anything you submit — review AI-generated
changes before opening the PR.

## Data handling

Never commit real student, staff, or family data (names, emails,
grades, attendance, health info, etc.) into a repository, even a
private one, even in a test fixture. Use synthetic/fake data for
examples and tests.
