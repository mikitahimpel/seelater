# shellcheck shell=bash
# Steps shared by the release commands in flake.nix (`nix run .#release-ios`, `nix run .#deploy`).
# The flake joins this file with the command's own script into one program, with its tools on PATH.

say() {
  printf '\n==> %s\n' "$*"
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

# Set by the steps below and removed on exit, whether the command succeeded or failed.
release_root=""
release_checkout=""
release_key_file=""

cleanup() {
  if [[ -n "$release_key_file" ]]; then
    rm -f "$release_key_file"
  fi
  if [[ -n "$release_checkout" ]]; then
    # `--force`: the build leaves ignored and generated files in the checkout.
    git -C "$release_root" worktree remove --force "$release_checkout" || true
  fi
}
trap cleanup EXIT

find_repo_root() {
  release_root="$(git rev-parse --show-toplevel 2>/dev/null)" ||
    die "run this inside the stash repository"
}

# Runs the whole command again under `pp run`, which turns the `pass://` references in the root
# `.env` into environment variables. The variable below marks the second run.
load_secrets() {
  local reason="$1"
  shift
  if [[ "${STASH_RELEASE_SECRETS:-}" == "1" ]]; then
    return 0
  fi
  if [[ ! -f "$release_root/.env" ]]; then
    die "no .env at the repo root: copy .env.example to .env (it holds references only)"
  fi
  export STASH_RELEASE_SECRETS=1
  export PROTON_PASS_AGENT_REASON="$reason"
  exec pp run --env-file "$release_root/.env" -- "$0" "$@"
}

require_env() {
  local name
  for name in "$@"; do
    if [[ -z "${!name:-}" ]]; then
      die "$name is not set: add its line from .env.example to .env"
    fi
  done
}

# The commit a release is made from: `origin/main` unless another ref is named.
resolve_commit() {
  local ref="$1"
  git -C "$release_root" fetch --quiet origin
  git -C "$release_root" rev-parse --verify --quiet "$ref^{commit}" ||
    die "unknown git ref: $ref"
}

# Every check GitHub ran on the commit must have finished green: a release never ships a commit
# that CI has not passed.
require_green_ci() {
  local sha="$1"
  local runs
  runs="$(cd "$release_root" && gh api "repos/{owner}/{repo}/commits/$sha/check-runs" \
    --jq '[.check_runs[] | {name, status, conclusion}]')"
  if [[ "$(jq 'length' <<<"$runs")" == "0" ]]; then
    die "CI has not run on $sha yet"
  fi
  local unfinished
  unfinished="$(jq -r '.[] | select(.status != "completed") | .name' <<<"$runs")"
  if [[ -n "$unfinished" ]]; then
    die "CI is still running on $sha: $unfinished"
  fi
  local failed
  failed="$(jq -r '.[]
    | select(.conclusion != "success" and .conclusion != "skipped" and .conclusion != "neutral")
    | "\(.name) (\(.conclusion))"' <<<"$runs")"
  if [[ -n "$failed" ]]; then
    die "CI failed on $sha: $failed"
  fi
}

# A checkout of exactly that commit, away from the working copy, so local changes never ship.
make_checkout() {
  local sha="$1"
  local parent
  parent="$(mktemp -d "${TMPDIR:-/tmp}/stash-release.XXXXXX")"
  release_checkout="$parent/checkout"
  git -C "$release_root" worktree add --detach --quiet "$release_checkout" "$sha"
}

# A committed value of alchemy.run.ts, read rather than repeated: `const NAME = "value";` or a
# field of PROD_NAMES (`  Field: "value",`).
alchemy_value() {
  local name="$1"
  local value
  value="$(sed -n -E \
    -e "s/^ *(const )?$name = \"([^\"]+)\";$/\\2/p" \
    -e "s/^ *$name: \"([^\"]+)\",$/\\1/p" \
    "$release_checkout/alchemy.run.ts" | head -1)"
  if [[ -z "$value" ]]; then
    die "could not read $name from alchemy.run.ts"
  fi
  printf '%s\n' "$value"
}
