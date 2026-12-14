---
name: code-review
description: Review a local branch, working tree, or changes since a Git ref. For GitHub PRs use multi-agent-pr-review.
---

# Local review

Review in this session. Do not edit, commit, push, or post a review.

1. State the scope. Honor an explicit ref or range. For uncommitted work, check `git status --short`, `git diff HEAD` and relevant untracked source files. For a branch, use `git diff <base>...<tip>` against its parent or the repo default. Include working changes only when requested. If the base is ambiguous, ask; with `--yolo`, report the gap instead.
2. Compare the change with the request, any supplied spec, and repo rules. No tracker or spec required. Separate an observed behavior change from guesses about intent.
3. Report introduced problems first, highest impact first. Give `path:line`, the triggering case, the consequence and a practical fix. Verify dependency claims against the pinned version. Skip style preferences and lint output unless they block the change.

If nothing needs fixing, say so. Name any material verification gap.
