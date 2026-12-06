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

## The advisor's API key (optional)

Without a key everything works and the advisor uses built-in rules. To use the
model, set the key in your shell before starting; it is never stored.

```bash
export ANTHROPIC_API_KEY=sk-ant-...          # macOS / Linux
$env:ANTHROPIC_API_KEY = "sk-ant-..."        # Windows PowerShell
```

`LEVELUP_LLM_MODEL` picks the model (default `claude-haiku-5-5`).

## Troubleshooting

- **"mix is not recognized" on Windows:** open a new terminal after installing,
  or re-run the installer.
- **SQLite fails to compile on Windows:** a precompiled build is normally used. If
  not, install the Microsoft C++ Build Tools, or use WSL 2 or Docker.
- **Port 4000 is busy:** `PORT=4001 mix phx.server`.
