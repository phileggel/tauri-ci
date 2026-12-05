#!/usr/bin/env bash
# The tool versions this repository's workflows and actions pin, which Dependabot does not
# read, each against its newest release at least COOLDOWN_DAYS old (Dependabot's cooldown
# here). Prints one Markdown table row per pin behind, nothing when every pin is current.
# Fails when a pin it expects is not found, so a moved pin is never skipped in silence.
#
# The pins: `tool: <crate>@<version>` (taiki-e/install-action), `cargo install <crate>
# --version <version>`, zizmor's `version:`, and actionlint's `VERSION:`.
# Run from the repository root. GH_TOKEN, when set, lifts GitHub's anonymous rate limit.

set -euo pipefail

COOLDOWN_DAYS=7
CUTOFF=$(date -u -d "-${COOLDOWN_DAYS} days" +%Y-%m-%dT%H:%M:%SZ)
# crates.io asks every client for a User-Agent.
UA="tool-versions-check"
FILES=(.github/workflows/*.yml actions/*/action.yml)

# The newest stable, unyanked version of a crate published before the cutoff.
latest_crate() {
  curl -fsS -A "$UA" "https://crates.io/api/v1/crates/$1/versions?per_page=100&sort=semver" |
    jq -r --arg cutoff "$CUTOFF" '.versions[]
      | select((.yanked | not) and (.num | contains("-") | not) and .created_at < $cutoff)
      | .num' |
    sort -V | tail -n 1
}

# The newest stable release of a GitHub repository published before the cutoff.
latest_github() {
  gh api "repos/$1/releases?per_page=30" |
    jq -r --arg cutoff "$CUTOFF" '.[]
      | select((.draft | not) and (.prerelease | not) and .published_at < $cutoff)
      | .tag_name | ltrimstr("v")' |
    sort -V | tail -n 1
}

# One pin: name, pinned version, where (file:line), source (crate or github:<owner/repo>).
check() {
  local name=$1 pinned=$2 where=$3 source=$4 latest
  case $source in
    crate) latest=$(latest_crate "$name") ;;
    github:*) latest=$(latest_github "${source#github:}") ;;
  esac
  if [[ -z $latest ]]; then
    echo "No release found for $name ($source)" >&2
    exit 1
  fi
  # Behind when the latest sorts after the pin; a pin newer than the cooldown allows is not.
  if [[ $latest != "$pinned" && $(printf '%s\n%s\n' "$pinned" "$latest" | sort -V | tail -n 1) == "$latest" ]]; then
    echo "| \`$name\` | $pinned | $latest | \`$where\` |"
  fi
}

# Prints "file:line<TAB>name<TAB>version" for each match of a pattern whose group 1 is the
# name and group 2 the version.
find_pins() {
  grep -nE "$1" "${FILES[@]}" |
    sed -E "s#^([^:]+:[0-9]+):.*$1.*#\1\t\2\t\3#"
}

found=0
while IFS=$'\t' read -r where name version; do
  check "$name" "$version" "$where" crate
  found=$((found + 1))
done < <(
  find_pins 'tool: ([a-z0-9_-]+)@([0-9][0-9.]*)'
  find_pins 'cargo install ([a-z0-9_-]+) --version ([0-9][0-9.]*)'
)
if ((found == 0)); then
  echo "No 'tool:' or 'cargo install' pin found" >&2
  exit 1
fi

# zizmor: the `version:` input of zizmor-action in ci.yml.
where=$(grep -nA4 'zizmorcore/zizmor-action@' .github/workflows/ci.yml |
  sed -nE 's/^([0-9]+)-[[:space:]]+version: ([0-9][0-9.]*)$/\1\t\2/p' | head -n 1)
[[ -n $where ]] || { echo "zizmor's pin not found in ci.yml" >&2; exit 1; }
check zizmor "${where#*$'\t'}" ".github/workflows/ci.yml:${where%%$'\t'*}" crate

# actionlint: the `VERSION:` of the step that downloads it in ci.yml.
where=$(grep -nA3 'name: Install actionlint' .github/workflows/ci.yml |
  sed -nE 's/^([0-9]+)-[[:space:]]+VERSION: ([0-9][0-9.]*)$/\1\t\2/p' | head -n 1)
[[ -n $where ]] || { echo "actionlint's pin not found in ci.yml" >&2; exit 1; }
check actionlint "${where#*$'\t'}" ".github/workflows/ci.yml:${where%%$'\t'*}" github:rhysd/actionlint
