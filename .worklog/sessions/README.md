# Agent session logs

Session logs from the coding agents, as the submission asks. Paths, emails and
account IDs are redacted.

- `claude-code/`: Claude Code sessions (exported from `~/.claude/projects/<this repo>/`,
  JSONL). Redact before committing, for example:

  ```bash
  sed -E -i 's#(C:\\\\Users\\\\|/Users/|/home/)[^"/\\\\]+#\1<user>#g; s#[[:alnum:]._%+-]+@[[:alnum:].-]+\.[a-z]{2,}#<email>#g' *.jsonl
  ```

- [`claude-ai-build-session.md`](claude-ai-build-session.md): the claude.ai session the
  whole build ran in, as an index of prompts, actions and corrections, with a link to
  the full chat. The commit history and `tasks/` show each step in detail.
