# Conventions

How work moves from idea to `main`. Agents and humans follow the same rules.

## Branches

```
<type>/<short-kebab-description>
```

| Type | Use for | Example |
|---|---|---|
| `feat/` | a user-visible capability | `feat/gap-analysis` |
| `fix/` | a bug fix | `fix/path-order-cycle` |
| `refactor/` | behaviour-preserving change | `refactor/extract-graph-module` |
| `test/` | tests only | `test/advisor-failure-modes` |
| `docs/` | docs, decision log, README | `docs/decision-log-d5` |
| `chore/` | tooling, config, deps, agent setup | `chore/ai-workflow` |

- One branch per task file in `tasks/`. Keep branches short-lived (hours, not days).
- Merge into `main` with `git merge --no-ff <branch>` so the branch stays
  visible in history. Delete the branch after merging.
- **Never** squash, rebase or force-push. The decision log links to commits.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/) subject line:

```
<type>(<scope>): <imperative summary, max 72 chars>

<optional body: what and why, wrapped at 72>

Decision: D3
```

- `type`: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`, `style`, `perf`.
- `scope`: the context or area: `skills`, `profiles`, `planning`, `advisor`,
  `llm`, `ui`, `worklog`, `agents`, `deps`.
- Imperative mood: "add gap analysis", not "added" or "adds".
- One logical change per commit. Tests go in the same commit as the code.
- **Trailers** (last lines, one per line):
  - `Decision: Dn` for each decision from `.worklog/README.md` the commit
    carries out.
- **Author:** the repository owner is the only author. No `Co-Authored-By:`
  trailers and no "Generated with" lines for coding agents. How agents were used
  is recorded in `.worklog/README.md` and the session logs instead.
- `mix precommit` passes before every commit.

Examples:

```
feat(planning): order gap skills with a topological sort

Prerequisites come from parent links in the skill graph, so a child
skill is never scheduled before its parent.

Decision: D5
```

```
test(advisor): cover malformed JSON and hallucinated skill ids
```

## Code layout

```
lib/levelup/            # core: contexts, schemas, pure algorithms
  skills/               # skill graph (pure, loaded once at boot)
  profiles/             # Ecto schemas for profiles and their skills
  planning/             # gap analysis, path building, progress, revisions
  advisor/              # LLM-backed features + their deterministic fallbacks
  llm/                  # LLM behaviour, providers, gateway (breaker, faults)
lib/levelup_web/        # web: LiveViews, components, router
  live/                 # one folder per LiveView area
  components/           # function components
test/                   # mirrors lib/
tasks/                  # task files and plans (see tasks/README.md)
.worklog/README.md      # decision log (submitted to judges)
```

## Naming

- Modules: `Levelup.<Context>.<Thing>`; contexts are plural nouns or areas
  (`Profiles`, `Planning`), schemas singular (`Profile`, `Step`).
- Functions: verbs; predicates end in `?`; raising variants end in `!`.
- LiveViews: `LevelupWeb.<Area>Live.<Action>` (e.g. `ProfileLive.Show`).
- Tests: `test/<same path as lib>/<file>_test.exs`.

## Definition of done

- [ ] Task file checkboxes ticked, `Status: done`
- [ ] `mix precommit` green
- [ ] Decision logged if a real choice was made
- [ ] `elixir-reviewer` agent run on the diff, findings fixed or noted
- [ ] Merged with `--no-ff`
