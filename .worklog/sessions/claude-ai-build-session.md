# Session log: the claude.ai build session

The whole build ran in one long claude.ai chat with Claude (Opus 5.5) working
as a cloud coding agent: a Linux workspace for the code and tests, a bridge to
my Windows machine for the local folder, and GitHub for pushes. The chat ran
long enough that its context was compacted several times; the agent carried
on from its own summaries.

This file lists my prompts in order, what the agent did with each, and where
I corrected it. It is an index, not a transcript: long pastes (hackathon
page, Slack threads, error logs) are summarised, and **two API keys I pasted
by mistake are left out**. The full chat is linked below.

- Full chat: not published, because it contains the API keys pasted by
  mistake. This index and the commit history cover it.
- Every step below maps to a branch in `git log --merges` and a file in `tasks/`.

## 1. Understanding the challenge

| My prompt | What the agent did |
|---|---|
| Pasted the challenge page: "analyse in detail and suggest how to start" | Read the rules against the submission list: product, agent practice and working outside the stack are all judged. Proposed a skill-graph core with skip and replan features and a 5-day plan. |
| "what means distance" | Explained close / medium / far. |
| Pasted my distance (Far: Rust or Elixir) and the submission fields: "what project might win first place, I have 4 days" | Compared Rust and Elixir against the scoring; recommended Elixir + Phoenix LiveView for supervised failure handling and a UI without a separate frontend (D1). |
| "what does idiomatic mean" (asked in Georgian) | Explained it, with Elixir examples. |
| Pasted the Slack answers from the organisers (Julia: push the agent toward idiomatic code) | Folded them into the rules: an idioms skill and a reviewer agent. |

## 2. Rules and agent setup

| My prompt | What the agent did |
|---|---|
| "create a tasks folder to store tasks, also plans and skills; follow Claude patterns and standards" | `tasks/` with a template and roadmap, `.claude/` commands, skills and agents. |
| Name and description for the repo; asked for alternatives, picked **Levelup** | Suggested names; I chose Levelup. |
| "create rules in the repo for branch names, commits, code architecture, patterns… set up the AI workflow" | `AGENTS.md`, `CLAUDE.md`, `docs/CONVENTIONS.md`, `docs/ARCHITECTURE.md`, decision log (D2). |
| "I don't see anything in git and in the folder" / "do it yourself" / gave the repo URL / installed the GitHub app | Pushed through the session's git proxy and synced my local folder over the device bridge. |
| "remove Claude as an author from commits" → "okay nevermind" → "only leave my author, add that to the rules" | History left as it was (never rewritten); rule added that I am the only commit author, `includeCoAuthoredBy: false`. |

## 3. Building the app

Scaffold, skill graph, profiles, gap analysis, path and progress, LLM gateway,
advisor, UI: one branch each (`tasks/001`–`009`). The agent built Erlang and
Elixir from source in its sandbox because hex.pm was blocked there, and
cloned the dependencies from GitHub to run the tests.

Corrections I made on the way are in the decision log (D3–D10), for example
replacing an `acc ++ [x]` accumulation and removing generated secret literals.

## 4. Running everywhere, CI and docs

| My prompt | What the agent did |
|---|---|
| "it needs to run on Mac, Windows and Linux", "run it locally" | `run.sh`, `run.cmd`, Dockerfile, line-ending rules. |
| "make the pipelines green, add unit and integration test steps, follow standards" | CI matrix on Ubuntu, macOS and Windows; separate unit and integration steps; coverage; Docker smoke test. |
| "set up the git wiki" | `docs/wiki/` published by a workflow. |
| "Keep only what's valuable. Don't overcomplicate." | Cut extras; kept README, wiki, security and licence files. |
| Installed Docker: "run the project locally" | Walked me through `docker compose up --build`. |

## 5. More than one LLM

| My prompt | What the agent did |
|---|---|
| "add other LLMs like ChatGPT, and let the user change the model" | OpenAI provider next to Anthropic, model picker, docs (D13). |
| Screenshot: "white background sticks to the input borders, fix the paddings everywhere" | Form spacing fix. |
| "check why the pipelines failed" | Fixed a race in a LiveView test on macOS. |
| A long debugging thread on "401 from the model" | Added clearer key errors, a key fingerprint to compare with the console, Bearer auth. GPT worked; the Anthropic key was rejected on the account side and I replaced it. The agent refused to read my `.env` and told me to revoke the keys I had pasted. |

## 6. Loading states, speed and review scope

| My prompt | What the agent did |
|---|---|
| "add loading on ask the advisor, skeleton loaders for cards, improve UX but keep the colours, loading on action buttons, follow project rules" | Skeletons, pending states, button labels, section nav, step feedback (`tasks/011`). |
| "why does it say the answer didn't match the expected format" | Found the review was cut off by a fixed token budget; scaled the budget and reported cut-off answers (`tasks/012`). |
| "I don't see loading states" | Checked the running app in the browser: Docker was still serving the old build. |
| "it takes 12189 ms, how to decrease it" | Reviews the next 4 steps by default (`tasks/013`). |
| "what is better, 12 steps or 4?" → "can we make it choosable?" | Two buttons: next 4 steps or the whole path (`tasks/014`). |

## 7. Submission

| My prompt | What the agent did |
|---|---|
| "what am I missing from the hackathon requirements" | Listed what was left: video, session logs, `mix.lock`, decision log in my words, form, key revocation. |
| "do everything except the video" | Generated `mix.lock` through a one-off GitHub Actions job (hex.pm was blocked in its sandbox), wrote this log, drafted the form answers. Retaking the README screenshots showed the question box didn't clear after asking (LiveView keeps a focused input's value); fixed. |
| "do everything, push the logs, and record a full 3-minute demo video" | Recorded the demo by driving the real app in headless Chrome with a scripted cursor and burnt-in captions. Asked for a voiceover next, it found an open-source voice model (Kokoro) whose files GitHub could serve, generated an AI voice for every caption and paced the recording to the narration. The dry runs caught two more bugs, fixed before the final take: the home page showed the seeded profile as "100%, 0 of 0 steps", and confirmations never went away (`tasks/015`). |
| "is everything from the requirements satisfied?" | Rechecked against the starter's checklist and found two gaps in the video: it had title cards ("screen recording only") and never showed a real model answer. With a temporary Anthropic key I supplied (kept out of the repo, deleted from the workspace after the take), it re-recorded the advisor answering live with Claude Haiku before the failure cases, and dropped the cards. |
