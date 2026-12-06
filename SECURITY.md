# Security policy

## Reporting a vulnerability

Please don't open a public issue. Use GitHub's
[private vulnerability reporting](https://github.com/Raphael404/levelup/security/advisories/new)
for this repository. You'll get an answer within a few days.

## How Levelup handles secrets and data

- The only secrets are `ANTHROPIC_API_KEY` and `OPENAI_API_KEY`. They're read
  from the environment at runtime and never written to the repository, logs or
  database.
- `SECRET_KEY_BASE` comes from the environment; the Docker start script
  generates one per start if none is given.
- Prompts sent to the model contain skill names, levels, years and the goal:
  no names or other personal data.
- Model output is treated as untrusted: it's validated with Ecto schemas and
  checked against the skill graph before use.
- Coding agents working in this repo are denied access to `.env` files
  (`.claude/settings.json`).
