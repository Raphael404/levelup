---
description: Run all checks, then commit the current change with the right message and trailers
argument-hint: [optional hint for the commit message]
---

Ship the current change. $ARGUMENTS

1. Run `mix precommit`. If anything fails, fix it and run it again. Do not
   commit with failing checks and do not skip tests.
2. Check `git status` and `git diff --staged`. Make sure no secrets, `.env`
   files, local paths or personal data are staged.
3. Write a Conventional Commits message per `docs/CONVENTIONS.md`:
   `<type>(<scope>): <imperative summary>`, an optional short body with the why,
   then trailers: one `Decision: Dn` line per decision this commit carries out
   (check `.worklog/README.md`). Never add a `Co-Authored-By:` line or any
   agent attribution: the repository owner is the only author.
4. Update the matching task file in `tasks/` (tick steps) in the same commit.
5. Show me the message, then commit. Never use `--amend`, `--no-verify`,
   rebase or force-push.
