# PostToolUse hook: run `mix format` on the Elixir file Claude just edited.
#
# Claude Code passes the tool call as JSON on stdin. We only need the
# `file_path`, so a regex is enough and the hook needs no dependencies.
# Works on Windows, macOS and Linux as long as `elixir` and `mix` are on PATH.

input = IO.read(:stdio, :eof)

with [_, raw_path] <- Regex.run(~r/"file_path"\s*:\s*"((?:[^"\\]|\\.)*)"/, input),
     path = raw_path |> String.replace("\\\\", "\\") |> String.replace("\\/", "/"),
     true <- Path.extname(path) in [".ex", ".exs", ".heex"],
     true <- File.exists?(path) do
  {output, status} = System.cmd("mix", ["format", path], stderr_to_stdout: true)

  # Exit code 2 sends stderr back to Claude so it can fix the syntax error.
  if status != 0 do
    IO.puts(:stderr, "mix format failed for #{path}:\n#{output}")
    System.halt(2)
  end
else
  _ -> :ok
end
