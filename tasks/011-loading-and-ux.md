# 011 · Loading states and UX polish

- **Status:** done
- **Branch:** `feat/loading-states`
- **Capability:** all (interface)
- **Decisions:** D12 (refined)

## Goal

The page never looks frozen or empty while something loads, and the main flows
need fewer clicks and less scrolling. Colours stay as they are.

## Approach

- Load profile data once the LiveView socket connects; the first (HTTP) render
  shows skeleton cards instead (`connected?/1`), so data isn't loaded twice.
- `reviewing?` assign: the review button shows a spinner and is disabled, and
  the review box shows a skeleton until `handle_async(:review, ...)` returns.
- Pending order questions show a skeleton; the question box clears after
  sending; suggested questions built from the path ask in one click.
- Finished and skipped steps collapse to one line.
- Section links at the top of the main column; smooth scroll unless the
  user prefers reduced motion.
- Flash feedback for session, done, skip and reopen.
- Every action button shows a loading label (`phx-disable-with`) and dims
  while its event is in flight.

## Steps

- [x] skeleton component and page skeletons (profile page, home)
- [x] review loading state
- [x] ask: skeleton, clear input, suggested questions
- [x] compact finished steps, section links, step feedback
- [x] LiveView tests for each state
- [x] `mix precommit` green, screenshots checked
