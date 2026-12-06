#!/bin/sh
# Levelup on macOS or Linux: installs dependencies on first run, then starts
# the app on http://localhost:4000. Needs Elixir 1.15+ (brew install elixir).
set -eu
cd "$(dirname "$0")"

if ! command -v mix >/dev/null 2>&1; then
  echo "Elixir isn't installed."
  echo "  macOS:  brew install elixir"
  echo "  Linux:  see https://elixir-lang.org/install.html (or: mise use -g elixir erlang)"
  exit 1
fi

if [ ! -d deps ] || [ ! -f levelup_dev.db ]; then
  mix local.hex --force --if-missing
  mix local.rebar --force --if-missing
  mix setup
fi

echo "Levelup is starting on http://localhost:4000"
exec mix phx.server
