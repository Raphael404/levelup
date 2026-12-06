# Getting started

Levelup runs on **macOS, Linux and Windows**. CI tests all three on every push.

## With a script (needs Elixir 1.15+)

| OS | Install Elixir | Run |
|---|---|---|
| macOS | `brew install elixir` | `./run.sh` |
| Linux | package manager, asdf or mise | `./run.sh` |
| Windows | installer from elixir-lang.org/install.html#windows | double-click `run.cmd` |

The first run installs dependencies and creates a SQLite database with a demo
profile. Then open <http://localhost:4000>.

Check your install in a new terminal:

```bash
elixir --version
mix --version
```

## With Docker (no Elixir needed)

```bash
docker compose up --build
```

## By hand

```bash
mix setup
mix phx.server
```

## LLMs: Claude and ChatGPT (optional)

Without any key everything works and the advisor uses built-in rules. Set one or
both keys in your shell before starting; they are never stored.

```bash
export ANTHROPIC_API_KEY=sk-ant-...          # Claude, macOS / Linux
export OPENAI_API_KEY=sk-...                 # ChatGPT
$env:OPENAI_API_KEY = "sk-..."               # Windows PowerShell
```

| Variable | Purpose |
|---|---|
| `ANTHROPIC_API_KEY` | enables Claude models |
| `ANTHROPIC_WORKSPACE_ID` | only for Anthropic keys not scoped to a workspace |
| `OPENAI_API_KEY` | enables ChatGPT models |
| `OPENAI_BASE_URL` | any OpenAI-compatible server, e.g. `http://localhost:11434/v1` (Ollama, no key) |
| `LEVELUP_LLM_PROVIDER` | start with `anthropic` or `openai` |
| `LEVELUP_LLM_MODEL` | start with this model id (added to the list if new) |

Switch models at any time in the advisor panel.

## Troubleshooting

- **"mix is not recognized" on Windows:** open a new terminal after installing,
  or re-run the installer.
- **SQLite fails to compile on Windows:** a precompiled build is normally used. If
  not, install the Microsoft C++ Build Tools, or use WSL 2 or Docker.
- **"The API key was rejected (401)":** the provider refused the key; the
  server log shows the provider's reason. For Anthropic, a key linked to a user
  (not to a workspace) also needs `ANTHROPIC_WORKSPACE_ID`, or create a workspace
  key in the Console. Check the account has API credit.
- **Port 4000 is busy:** `PORT=4001 mix phx.server`.
