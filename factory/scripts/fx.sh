#!/usr/bin/env bash
# usage: fx.sh new <job-id> <RepoDir>...   creates factory worktrees from main
ROOT=/Users/adrianlogane/Desarrollo/06-ComercialCastro
cmd=$1; shift
case $cmd in
new) job=$1; shift
  for r in "$@"; do
    if [ ! -d "$ROOT/.factory-worktrees/$job/$r" ]; then
      git -C "$ROOT/$r" worktree add "$ROOT/.factory-worktrees/$job/$r" -b "factory/$job" main >/dev/null 2>&1 && echo "worktree $job/$r ok" || echo "worktree $job/$r FAILED"
    else echo "exists $job/$r"; fi
  done;;
esac
