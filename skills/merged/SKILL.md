---
name: merged
description: Use when the user says "merged" (or "it's merged", "PR merged", "that got merged", "merged, clean up"), meaning the pull request for the current branch has been merged. Switches to the default branch (main), pulls the latest, closes the GitHub issues that PR resolved, and deletes the merged branch locally, on GitHub, and any git worktree holding it. Trigger on the bare word "merged" as a full message; no further explanation from the user is needed.
compatibility: Portable Agent Skill for GitHub Copilot, Claude Code, and other Agent Skills-compatible clients. Requires git, a shell, and the GitHub CLI (`gh`, authenticated) for the issue and remote-branch steps.
metadata:
  author: personal-ai-toolkit
  version: "1.1.0"
---

# Merged

The user's feature branch has been merged on GitHub. Put everything back in a clean state so the next piece of work starts fresh: on the up-to-date default branch, with the PR's issues closed and no leftover branch or worktree, locally or on GitHub. The user says "merged" so they don't have to explain this every time: do it, then report briefly.

The user has asked for this cleanup up front, so closing the PR's issues and deleting its branch need no further confirmation. Every destructive step is gated on GitHub confirming the PR really is merged, and on there being no local work that the merge didn't include. That gate is what makes acting without asking safe; if it fails, stop and ask.

## 1. Gather facts (read-only)

```sh
git branch --show-current                 # BRANCH: the feature branch
git status --porcelain                    # must be empty
git rev-parse --show-toplevel             # this worktree's path
git worktree list --porcelain             # all worktrees; the first is the main one
gh pr view "$BRANCH" --json number,state,url,headRefName,headRefOid,isCrossRepository,closingIssuesReferences,body
```

Find the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD | sed 's@^origin/@@'`, falling back to `main`, then `master`.

Stop and ask the user instead of continuing if:
- `git status --porcelain` lists anything: say what's uncommitted and ask whether to stash, commit, or discard. Switching or removing a worktree could lose it.
- You're already on the default branch: there's no feature branch to infer. Pull (step 2), then ask which branch/PR was merged, or skip cleanup if they say so.
- `gh pr view` finds no PR, or its `state` isn't `MERGED`: report what you found and do only step 2 if they want.

**Unpushed-work check:** compare `git rev-parse "$BRANCH"` with the PR's `headRefOid`. If they differ, the local branch has commits that weren't part of the merged PR. Do the pull, but leave the branch and its worktree in place and tell the user.

## 2. Switch to the default branch and pull

- **Normal checkout** (this is the main worktree): `git checkout <default>` then `git pull --prune`.
- **Inside a linked worktree** (this path isn't the first entry in `git worktree list`): the default branch is usually checked out in the main worktree, so checkout here would fail. Run git from the main worktree instead, `git -C <main-worktree> checkout <default>` (if it isn't on it already) and `git -C <main-worktree> pull --prune`. The current worktree gets removed in step 4, so tell the user their shell's directory is going away and give them the main worktree path.

If the pull fails (diverged history, conflicts, network, auth), show the error and stop. Don't force, reset, or rebase without asking.

## 3. Close the resolved issues

Issues in `closingIssuesReferences` are the ones the PR declared it fixes ("Closes #12", "Fixes #12", or linked in the sidebar). GitHub usually auto-closes these when the PR merges into the default branch, but not when it merged into some other base. For each one:

```sh
gh issue view <n> --json state,title,url    # skip if already CLOSED
gh issue close <n> --reason completed --comment "Resolved by <PR url>"
```

Issues merely mentioned in the PR body without a closing keyword (a bare `#34`, "related to #34") may still be open on purpose. Don't close those: list them in the report and ask.

For a cross-repository PR (`isCrossRepository: true`, i.e. from a fork) issue numbers still refer to the base repo, which `gh` targets by default, so this works as is.

## 4. Delete the branch and its worktree

Only if the unpushed-work check passed.

1. **Worktree:** if any worktree in `git worktree list --porcelain` has `branch refs/heads/$BRANCH`, remove it with `git worktree remove <path>` (no `--force`: if it refuses, it has changes, so report and stop). Then `git worktree prune`.
2. **Local branch:** `git branch -D "$BRANCH"`. Use `-D` because squash and rebase merges leave the branch looking unmerged to git; it's safe here because the check above proved the branch tip is exactly what GitHub merged.
3. **Remote branch:** if it still exists (`git ls-remote --exit-code --heads origin "$BRANCH"`), delete it with `git push origin --delete "$BRANCH"`. Skip for cross-repository PRs, since the branch lives on the fork. If it's already gone (repos with auto-delete), that's fine.

## 5. Report

A few short lines, e.g.:

> Merged #41 (`feat/login-form`) → on `main`, fast-forwarded 3 commits.
> Closed #12, #15. #18 was mentioned but not closed: close it too?
> Deleted `feat/login-form` locally and on origin; removed worktree `../app-login`.

Then, as an optional tidy-up, check for other stale branches: `git branch -vv | grep ': gone]'` lists local branches whose remote was deleted. If any show up, offer to delete them, but don't do it unasked, since they weren't part of this PR.

If not in a git repo, or `gh` isn't installed or authenticated, say so; without `gh`, do only step 2 and the local cleanup the user confirms.
