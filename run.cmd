@echo off
rem Levelup on Windows: installs dependencies on first run, then starts
rem the app on http://localhost:4000. Needs Elixir 1.15+ (elixir-lang.org/install.html#windows).
cd /d "%~dp0"

where mix >nul 2>nul
if errorlevel 1 (
  echo Elixir is not installed. Get the Windows installer from https://elixir-lang.org/install.html#windows
  pause
  exit /b 1
)

if not exist deps goto setup
if not exist levelup_dev.db goto setup
goto start

:setup
call mix local.hex --force --if-missing || goto failed
call mix local.rebar --force --if-missing || goto failed
call mix setup || goto failed

:start
echo Levelup is starting on http://localhost:4000
start "" http://localhost:4000
call mix phx.server
exit /b 0

:failed
echo Setup failed. See the messages above.
pause
exit /b 1
