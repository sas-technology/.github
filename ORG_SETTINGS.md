# Org settings — apply guide

Everything in this repo that's just a _file_ (community health files,
templates, reusable workflows) takes effect automatically, per the
table in [`README.md`](./README.md). Everything below needs a human
with **organization owner** access to click through GitHub's UI (or
use a `gh`/API script with `admin:org` scope) — there is no file that
applies these for you.

## Plan: GitHub Team

This org is on **GitHub Team**, so branch protection and rulesets
enforce on every repo — public and private alike. The import steps
below apply org-wide as written; there's no public/private split to
worry about.

## 1. Import the branch/tag rulesets

For each JSON file in [`github-rulesets/`](./github-rulesets/):

1. Go to **github.com/organizations/sas-technology/settings/rules** →
   **New ruleset** → **Import a ruleset**.
2. Upload the JSON file.
3. Review it, then set **Enforcement status** to **Active**.

Or run `scripts/apply-org-rulesets.sh` (imports both files as
_disabled_; add `--active` to enforce, `--dry-run` to preview).

| File                            | What it does                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `org-wide-main-protection.json` | On every repo's default branch: no deletion, no force-push, PR required (0 approvals), review threads resolved, merge/squash/rebase allowed, **squash merge queue**, the `Org check` status up to date, and the org-required workflows `org-lint.yml` and `pr-metadata.yml`. Org admins can bypass only through a pull request, never by pushing straight to the branch. The push that CREATES a covered branch is exempt from the checks and workflow rules (`do_not_enforce_on_create`), so a member-created repo can land its first commit on `main`; every push after that is fully enforced. |
| `release-tag-protection.json`   | Tags matching `vX.Y.Z` can't be deleted, force-pushed, or moved once created — for any repo that does semver releases.                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |

**Merge the PR that adds the required workflows first.** The
`workflows` rule names two files on this repo's `main`
(`org-lint.yml`, `pr-metadata.yml`);
importing the ruleset before they exist fails. It hardcodes this
repo's numeric ID (`1211111495`) for that rule, which only changes if
this repo is deleted and recreated.

**One check, one job.** GitHub bills every job in a private repo as at
least one whole minute, so ten jobs of a few seconds cost ten minutes a
push. `org-lint.yml` therefore does all the required work in one job,
`Org check`. Add a new org rule as a step there, not as a workflow. A repo's
own tests run locally before the push (`AGENTS.md`, rule 6).

**Tidy-up after the move to one check (January 2027).** The live ruleset
may still name the earlier checks. That blocks nothing and costs nothing:
their files are still here, with jobs that skip, and a skipped job passes.
To finish, an org owner opens **Org settings → Rules → Rulesets →
org-wide-main-protection** and:

1. under **Require status checks to pass**, adds `Org check` and removes
   the five `lint / ...` names;
2. under **Require workflows to pass before merging**, keeps `org-lint.yml`
   and `pr-metadata.yml` and removes `release-version-check.yml`,
   `repo-standards.yml` and `all-checks-green.yml`.

(`scripts/apply-org-rulesets.sh --active` does both from the JSON.) Only
then delete those three files and the `old-*` jobs in `org-lint.yml`.

**Merge queue.** Org rulesets cannot hold a `merge_queue` rule, so it
is a repo-level ruleset (`github-rulesets/repo/merge-queue.json`)
applied to each repo by `scripts/apply-org-settings.sh`: squash, batch
size 1, on the default branch. GitHub offers merge queue
on public repos on any plan but on private repos only with GitHub
Enterprise Cloud, so on the Team plan it runs on the public repos
(`.github`, `knowledge`, `sas-default-app`, `sas-knowledge`) and the
script skips the private ones. A queued PR runs its required checks on
the `merge_group` event; a repo whose own required checks don't
trigger on `merge_group` will stall until that workflow adds it.
`org-lint.yml` warns about exactly this.

**Trunk-based.** There is no `staging` branch, in any repo. Work lands
on the default branch through short-lived branches and reviewed PRs, and
the bootstrap never creates `staging`. Every merge to `main` is a release,
tagged as the next patch by `main-release.yml` (or the repo's own
`reusable-auto-tag.yml` caller) — or the next minor when the merged PR
carried the `semver:minor` label; a major is by hand only
(`org-lint.yml` enforces this on PRs).

**Adjust before importing, if needed:**

- `required_approving_review_count: 0` — most work here is built in
  isolation, so no reviewer is required. Raise it per your needs; a
  value above 0 locks out repos with no second reviewer.
- `require_code_owner_review: false` — flip to `true` once most repos
  actually have a `.github/CODEOWNERS` (see §3). Turning it on before
  that just makes PRs unmergeable on repos with no owners defined.
- `repository_name.exclude` — add any repo name patterns that should
  be exempt (e.g. scratch/sandbox repos).

**Optional: require a human review before a merge to the default
branch.** `github-rulesets/optional/main-release-review.json` is a
second ruleset, imported **disabled** by default and left out of
`scripts/apply-org-rulesets.sh`'s glob on purpose (it only picks up
`github-rulesets/*.json`, not the `optional/` subfolder) — nothing
enables it without a deliberate choice. It targets only
`~DEFAULT_BRANCH`; it stacks with
`org-wide-main-protection.json` and GitHub takes the stricter of the
two `required_approving_review_count` values for `main`, so this one
alone is enough to require 1 approval there. To turn it on: import it
the same way as §1's files (UI import, or
`gh api -X POST /orgs/sas-technology/rulesets --input github-rulesets/optional/main-release-review.json`),
then edit its **Enforcement status** to **Active**.

**Optional: require review only for major-version PRs.**
`github-rulesets/optional/major-version-review.json` is a third
ruleset, also disabled by default and also left out of
`scripts/apply-org-rulesets.sh`'s glob. Unlike `main-release-review.json`
above, it does not touch `required_approving_review_count` at all — it
requires the new `major-version-review.yml` workflow (see that file's
header) to pass, which is a no-op for any PR not labeled `semver:major`
and fails only a `semver:major` PR that has no current approving review
(one whose `commit_id` matches the PR's latest commit — a push after
approval makes the check red again). Turn it on the same way: import,
then set **Enforcement status** to **Active**.

This depends on the `semver:major` label existing on a repo and being
applied to the PR; nothing in this org currently creates that label
automatically (the version step of `org-lint.yml` has
the same dependency). Create it by hand on a repo before relying on
either check there (`gh label create semver:major --repo
sas-technology/<repo> --color b60205 --description "Breaking change -
bumps MAJOR"`), or add it to the repo's bootstrap.

## 2. Turn on org-wide security defaults

**github.com/organizations/sas-technology/settings/security**:

- [ ] Dependabot alerts: **on** for all repos
- [ ] Dependabot security updates: **on** for all repos
- [ ] Secret scanning: **on** for all repos (private repos need this
      enabled explicitly — it's not on by default like it is for
      public repos)
- [ ] Secret scanning push protection: **on**, at least for new repos

Some of these (secret scanning in particular) have historically had
their own plan/add-on requirements for private repos, separate from
the branch-protection limitation above — check what's actually offered
for this org's plan on the settings page itself before assuming it's
available.

## 3. GitHub teams

Teams that exist: `edtech` (the default CODEOWNERS team for repos the
bootstrap sets up), `innovation`, `maintainers` and `security` (the
last two are what `CODEOWNERS.example` and `.github/CODEOWNERS` in this
repo name). Add members at **github.com/orgs/sas-technology/teams**.

A CODEOWNERS entry only works when the team has **write** access to
the repo. `scripts/bootstrap-repos.sh` warns about repos where
`edtech` has no access; `--grant-team` adds it.

## 4. Roll reusable workflows + Dependabot out per repo

These are opt-in per repo (that's intentional — see "Per-repo
configuration" in `README.md`):

- `Org check` (`org-lint.yml`) already runs on every repo automatically once
  §1's ruleset is active — no action needed, and it's a required,
  merge-blocking check on every repo (public and private) under Team.
- For CodeQL / dependency review / PR-title lint / stale-bot / PII scan /
  data farming review on a given repo, add a thin caller workflow
  referencing the matching `reusable-*.yml` (see examples in each
  file's header comment).
  `reusable-pii-scan.yml` flags likely PII (emails, phone numbers, SSNs,
  card numbers) in a PR's added lines for human review — it warns by
  default rather than blocking merge, since regex matching has real
  false positives; a repo sets `fail-on-match: true` once its patterns
  are tuned. Add a school-specific pattern (e.g. a student/staff ID
  format) by copying `pii-patterns.json` into that repo and editing it.
  It runs on **release PRs only** (base = the default branch) and never
  blocks a release: a finding adds the `needs: dpia-review` label and the
  summary says whether the repo's `docs/security` (or `security`, `docs`)
  has a DPIA pre-assessment explaining what the personal data is used for.
  The template is `docs/security/DPIA-PREASSESSMENT-TEMPLATE.md`.
  `reusable-data-farming-review.yml` has Claude read a PR's diff and
  post one comment flagging code that collects personal data and sends
  it somewhere beyond what the PR is actually about — a judgment call
  a regex can't make. Needs an **`ANTHROPIC_API_KEY` secret** (repo or
  org level) that an org owner adds — nothing in this repo creates it.
  It costs real API tokens per run and never blocks merging by itself,
  so it's opt-in per repo, same as the others.
- Copy `.github/dependabot.example.yml` → `.github/dependabot.yml` in
  each repo and delete the ecosystem blocks that don't apply.
- Copy `CODEOWNERS.example` → `.github/CODEOWNERS` in each repo once
  §3's teams exist.

## 5. Daily repo bootstrap

GitHub has no org-level default for repo merge settings, branches or
standard files, so a new repo starts bare. The `Bootstrap repos`
workflow (`bootstrap-repos.yml`, daily at 03:23 Singapore time, or run
it by hand from the Actions tab) runs `scripts/bootstrap-repos.sh`,
which makes every repo match the org standard:

| Item               | Standard                                                                                                                                                                          |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Branches           | a default branch exists (no `staging`)                                                                                                                                            |
| Merge settings     | merge/squash/rebase allowed, auto-merge on, update-branch on, **delete head branch on merge on** (the default branch is protected from deletion by the ruleset's `deletion` rule) |
| Immutable releases | on                                                                                                                                                                                |
| Standard files     | AGENTS.md, CONTRIBUTING.md, SECURITY.md, CODE_OF_CONDUCT.md, PR template, CODEOWNERS, README, proposed in one PR into the default branch from `bootstrap/org-standards`           |
| CODEOWNERS team    | `edtech` gets write access to every repo (workflow passes `--grant-team`)                                                                                                         |

Preview any time with `scripts/bootstrap-repos.sh --dry-run`.

**The GitHub App.** The workflow signs in as the `sas-technology-bootstrap`
GitHub App, installed on **all repositories** (so new repos are covered
automatically). It was created with `scripts/create-bootstrap-app.py`,
which stored `BOOTSTRAP_APP_CLIENT_ID` (repo variable) and
`BOOTSTRAP_APP_PRIVATE_KEY` (secret in the `org-bootstrap` environment,
usable only from `main`). Permissions: administration, contents and
pull requests write; members and metadata read. If the private key is
ever exposed, generate a new one in the app's settings and replace the
environment secret. The job is skipped, not failed, while
`BOOTSTRAP_APP_CLIENT_ID` is unset.

## 6. Releases

The org is trunk-based, so releases need no release PR. A merge to the
default branch is tagged as the next **PATCH** by the repo's tagging
workflow (`main-release.yml` here; `reusable-auto-tag.yml` for other
repos). Add the `semver:minor` label to the PR before it merges for a
**MINOR** instead (`main-release.yml` reads it from the merged PR at tag
time; other repos' `reusable-auto-tag.yml` callers decide this
themselves, via the `bump` input). A MAJOR is by hand only: run the
tagging workflow manually with `bump: major` — a `semver:major` label is
never auto-tagged, only enforced on PRs by `org-lint.yml`.

`scripts/apply-org-settings.sh --verify-only` flags any repo that still
has a leftover `staging` branch; delete it once its work is on the
default branch.

## Review cadence

Revisit this doc and the rulesets at least once a year, or whenever a
new repo type (e.g. a new language/stack) shows up in the org, or the
org's GitHub plan changes.
