#!/usr/bin/env bash
# The org lint, in one script: JSON validity, prettier, markdownlint,
# yamllint and actionlint. The org check on GitHub runs it, and so can you,
# from the root of any repo, before you push:
#
#   bash ../.github/.github/actions/lint/lint.sh            # what you changed
#   bash ../.github/.github/actions/lint/lint.sh --all      # every file
#
# (that is a clone of sas-technology/.github next to the repo you are in)
#
# By default only the files changed since the base are checked: $LINT_BASE,
# or the default branch of `origin`. Uncommitted changes count too. With no
# base to compare with, every file is checked.
#
# A repo's own .prettierrc, .prettierignore, .markdownlint.jsonc and
# .yamllint.yaml at its root win; a missing one is borrowed from
# sas-technology/.github for the run and removed again.
#
# Every linter runs even when an earlier one fails, so one run shows
# everything there is to fix. Needs git, node and python3.
set -uo pipefail

PRETTIER="prettier@3"
MARKDOWNLINT="markdownlint-cli2@0"
YAMLLINT="yamllint==1.*"

defaults="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
cd "$(git rev-parse --show-toplevel)" || exit 2

scope=changed
case "${1:-}" in
  "") ;;
  --all) scope=all ;;
  *) sed -n '2,20p' "${BASH_SOURCE[0]}"; exit 2 ;;
esac

work="$(mktemp -d)"
borrowed=()
cleanup() {
  rm -rf "$work"
  [ "${#borrowed[@]}" -eq 0 ] || rm -f -- "${borrowed[@]}"
}
trap cleanup EXIT

for cfg in .prettierrc .prettierignore .markdownlint.jsonc .yamllint.yaml; do
  if [ ! -e "$cfg" ] && [ -f "$defaults/$cfg" ]; then
    cp "$defaults/$cfg" "$cfg" && borrowed+=("$cfg")
  fi
done

# --- which files ---------------------------------------------------------
base="${LINT_BASE:-}"
if [ -z "$base" ] && [ -z "${CI:-}" ]; then
  base="$(git rev-parse --verify --quiet origin/HEAD || git rev-parse --verify --quiet origin/main || true)"
fi
from=""
if [ "$scope" = changed ] && [ -n "$base" ]; then
  from="$(git merge-base "$base" HEAD 2>/dev/null || true)"
fi
if [ -n "$from" ]; then
  git diff --name-only -z --diff-filter=ACMRT "$from" > "$work/files" || exit 2
  # Files you have not added to git yet, but not the borrowed configs or the
  # checkout of the org's checks on a runner.
  if [ -z "${CI:-}" ]; then
    git ls-files -z --others --exclude-standard > "$work/new"
    for cfg in ${borrowed[@]+"${borrowed[@]}"}; do
      grep -z -v -x -F -- "$cfg" "$work/new" > "$work/new2" || true
      mv "$work/new2" "$work/new"
    done
    cat "$work/new" >> "$work/files"
  fi
  echo "Checking the files changed since $from."
else
  git ls-files -z > "$work/files" || exit 2
  echo "Checking every file."
fi

# pick <file> <regex>: the listed files that match, NUL-separated.
pick() {
  { grep -z -E "$2" "$work/files" || true; } \
    | { grep -z -v -E '(^|/)node_modules/' || true; } > "$1"
  [ -s "$1" ]
}

failed=()
start() { echo; echo "== $1"; }
check() { # check <name> <command...>
  local name=$1
  shift
  if "$@"; then
    echo "$name: ok"
  else
    failed+=("$name")
    if [ -n "${CI:-}" ]; then echo "::error title=$name::$name failed; the log above says where."; fi
  fi
}

# --- JSON validity -------------------------------------------------------
json() {
  local f bad=0
  while IFS= read -r -d '' f; do
    case "$f" in *-lock.json) continue ;; esac
    if ! python3 -m json.tool "$f" > /dev/null; then
      echo "Invalid JSON: $f"
      bad=1
    fi
  done < "$1"
  return "$bad"
}
start "JSON validity"
if pick "$work/json" '\.json$'; then check "JSON validity" json "$work/json"; else echo "no files"; fi

# --- markdownlint --------------------------------------------------------
start markdownlint
if pick "$work/md" '\.(md|markdown)$'; then
  # A leading ":" makes each argument a literal path, not a glob.
  sed -z 's/^/:/' "$work/md" > "$work/md-literal"
  check markdownlint xargs -0 -a "$work/md-literal" npx --yes "$MARKDOWNLINT"
else echo "no files"; fi

# --- yamllint ------------------------------------------------------------
yaml() {
  if command -v yamllint > /dev/null; then
    xargs -0 -a "$1" yamllint -c .yamllint.yaml
  elif command -v pipx > /dev/null; then
    xargs -0 -a "$1" pipx run --spec "$YAMLLINT" yamllint -c .yamllint.yaml
  else
    echo "yamllint is not installed (pipx install yamllint)."
    return 1
  fi
}
start yamllint
if pick "$work/yaml" '\.ya?ml$'; then check yamllint yaml "$work/yaml"; else echo "no files"; fi

# --- actionlint ----------------------------------------------------------
# On GitHub the lint action runs actionlint itself, in the step before this.
if [ -z "${CI:-}" ]; then
  start actionlint
  if ! pick "$work/wf" '^\.github/workflows/[^/]+\.ya?ml$'; then
    echo "no files"
  elif command -v actionlint > /dev/null; then
    check actionlint xargs -0 -a "$work/wf" actionlint
  else
    echo "skipped: actionlint is not installed (brew install actionlint). GitHub still runs it."
  fi
fi

# --- prettier ------------------------------------------------------------
# Last, because a repo's own Prettier config can load code from the repo.
plugins() {
  local cfg
  for cfg in .prettierrc .prettierrc.json .prettierrc.yml .prettierrc.yaml prettier.config.js prettier.config.mjs; do
    if [ -f "$cfg" ] && grep -q plugins "$cfg"; then return 0; fi
  done
  [ -f package.json ] && grep -q '"plugins"' package.json
}
install() {
  if [ -f pnpm-lock.yaml ]; then
    corepack enable && pnpm install --frozen-lockfile --ignore-scripts
  elif [ -f yarn.lock ]; then
    corepack enable && yarn install --frozen-lockfile --ignore-scripts
  elif [ -f package-lock.json ]; then
    npm ci --ignore-scripts
  else
    echo "Prettier plugins are configured but there is no lockfile; not installing."
  fi
}
prettier() {
  # A fresh runner has no node_modules; on your machine you already do.
  if [ -n "${CI:-}" ] && plugins; then install || return 1; fi
  xargs -0 -a "$1" npx --yes "$PRETTIER" --check --ignore-unknown
}
start prettier
if pick "$work/all" '.'; then check prettier prettier "$work/all"; else echo "no files"; fi

echo
if [ "${#failed[@]}" -gt 0 ]; then
  echo "Failed: ${failed[*]}"
  exit 1
fi
echo "All clear."
