#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/utils.sh"

# Abandoned stack: PRs closed unmerged, every branch pushed at its local tip.
# Without --force nothing is deleted; with --force the local branches go and
# origin keeps its copies.
test_force_abandoned_stack() {
  make_stack
  register_pr "hjdivad/foo/a" 100 CLOSED
  register_pr "hjdivad/foo/b" 101 CLOSED

  local before output exit_code=0
  before=$(snapshot_refs)
  output=$("$GIT_STACK_PRUNE" foo 2>&1) || exit_code=$?
  assert_exit_code 1 "$exit_code"
  assert_contains "$output" "deleted nothing"
  assert_equal "$before" "$(snapshot_refs)" "refs"

  exit_code=0
  output=$("$GIT_STACK_PRUNE" --force --no-fetch foo 2>&1) || exit_code=$?
  assert_exit_code 0 "$exit_code"
  assert_contains "$output" "SAFE    hjdivad/foo/a"
  assert_contains "$output" "--force: origin is at the local tip, no open PR"
  assert_ref_not_exists "refs/heads/hjdivad/foo/a"
  assert_ref_not_exists "refs/heads/hjdivad/foo/b"
  assert_ref_not_exists "refs/heads/hjdivad/foo/st"
  assert_upstream_branch_exists "hjdivad/foo/a"
  assert_upstream_branch_exists "hjdivad/foo/b"
  assert_upstream_branch_exists "hjdivad/foo/st"
  assert_outsiders_intact
}

# --force still refuses a branch with an open PR.
test_force_open_pr() {
  make_stack
  register_pr "hjdivad/foo/a" 100 CLOSED
  register_pr "hjdivad/foo/b" 101 OPEN

  local before output exit_code=0
  before=$(snapshot_refs)
  output=$("$GIT_STACK_PRUNE" --force foo 2>&1) || exit_code=$?
  assert_exit_code 1 "$exit_code"
  assert_contains "$output" "UNSAFE  hjdivad/foo/b"
  assert_contains "$output" "--force: open PR #101"
  assert_contains "$output" "deleted nothing"
  assert_equal "$before" "$(snapshot_refs)" "refs"
}

# --force still refuses a branch whose local tip is not on origin.
test_force_unpushed() {
  make_stack
  add_local_commit "hjdivad/foo/b" "local only"
  git -C "$UPSTREAM" update-ref -d "refs/heads/hjdivad/foo/a"

  local before output exit_code=0
  before=$(snapshot_refs)
  output=$("$GIT_STACK_PRUNE" --force foo 2>&1) || exit_code=$?
  assert_exit_code 1 "$exit_code"
  assert_contains "$output" "UNSAFE  hjdivad/foo/a"
  assert_contains "$output" "--force: not on origin"
  assert_contains "$output" "UNSAFE  hjdivad/foo/b"
  assert_contains "$output" "not the local tip"
  assert_contains "$output" "deleted nothing"
  assert_equal "$before" "$(snapshot_refs)" "refs"
}

run_test test_force_abandoned_stack "--force deletes a pushed stack whose PRs were closed"
run_test test_force_open_pr "--force with an open PR → nothing deleted, exit 1"
run_test test_force_unpushed "--force with unpushed or missing origin branches → nothing deleted"
