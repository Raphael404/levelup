# 015 · Home shows real progress; confirmations fade out

- **Status:** done
- **Branch:** `fix/home-paths-and-flash`
- **Capability:** progress check
- **Decisions:** none

## Goal

The home page shows every profile's real progress, and confirmation
messages don't cover the page for the rest of the session.

## Approach

The seeded demo profile had no path until someone opened it, so its home
card read "100%, 0 of 0 steps". The home page now builds missing paths with
`Planning.ensure_path/1`. Info flashes get an `AutoDismiss` hook that clears
them after four seconds; errors stay until dismissed.

## Steps

- [x] `ensure_path/1` on the home page, with a LiveView test
- [x] `AutoDismiss` hook on info flashes
- [x] `mix precommit` green
