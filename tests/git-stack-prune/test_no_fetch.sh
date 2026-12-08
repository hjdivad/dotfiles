#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/utils.sh"

# Stack: master <- a <- b, st at b. Both PRs merged at the local tips.
# With --no-fetch, expect the stack deleted but the stale remote-tracking
# refs kept, since 'git fetch --prune origin' is skipped.
test_no_fetch() {
  make_stack
  merge_pr "hjdivad/foo/a" 100
  merge_pr "hjdivad/foo/b" 101

  local output exit_code=0
  output=$("$GIT_STACK_PRUNE" --dry-run --no-fetch foo 2>&1) || exit_code=$?
  assert_exit_code 0 "$exit_code"
  assert_contains "$output" "git update-ref -d refs/heads/hjdivad/foo/a"
  assert_not_contains "$output" "git fetch --prune origin"
  assert_stack_intact

  exit_code=0
  output=$("$GIT_STACK_PRUNE" --no-fetch foo 2>&1) || exit_code=$?
  if [[ $exit_code -ne 0 ]]; then
    echo "$output" >&2
  fi
  assert_exit_code 0 "$exit_code"

  assert_branch_not_exists "hjdivad/foo/a"
  assert_branch_not_exists "hjdivad/foo/b"
  assert_branch_not_exists "hjdivad/foo/st"
  assert_outsiders_intact

  # No fetch ran, so the refs GitHub already deleted are still tracked.
  assert_ref_exists "refs/remotes/origin/hjdivad/foo/a"
  assert_ref_exists "refs/remotes/origin/hjdivad/foo/b"
}

run_test test_no_fetch "--no-fetch → stack deleted, remote-tracking refs not pruned"
