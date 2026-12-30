---
name: ship
description: Open the PR for a finished, committed change in this repo and see its CI through. Use when a change is done and should become a PR.
argument-hint: "[goal, decisions and evidence, if not already in the conversation]"
---

# Ship

$ARGUMENTS

You open the PR. The owner merges; you never do.

1. Commit everything, fetch, and rebase onto `origin/develop`. If resolving a conflict changed how the addon behaves, stop and say the change needs review and testing again.
2. Run lint and tests with `sh .githooks/pre-commit`. Both must pass.
3. If players would notice the change, add its line to `CHANGELOG.md` with the `changelog` skill, and commit it.
4. Push, and open the PR against `develop`, ready for review and assigned to the owner. The title is a Conventional Commit. The description says why the change exists, what it does, what was tested, and what still needs a check in the real game: the fake client can't prove that part.
5. Wait for the Test workflow with `gh pr checks --watch`. If it fails because of this change, fix it, push, and wait again.

End with the PR link, the CI result and the in-game checks left for the owner.
