# tasks/

Where work is planned before it is coded. Agents read this folder first.

```
tasks/
├── README.md          # this file
├── TEMPLATE.md        # copy for every new task
├── plans/             # designs bigger than one task (roadmap, architecture sketches)
└── NNN-name.md        # one file per unit of work, numbered in order
```

## Rules

- **One task = one branch = one merge.** The task file names the branch.
- Create the task file (with `/plan`) **before** writing code; commit it on the
  task's branch with the first code.
- Tick the checkboxes as commits land; set `Status: done` in the last commit.
- Statuses: `todo` → `in progress` → `done` (or `dropped`, with a reason).
- If a task produces a real decision, add it to `.worklog/README.md` and link
  the `Dn` here.

## Index

| # | Task | Capability | Status |
|---|---|---|---|
| 001 | [AI workflow setup](001-ai-workflow.md) | tooling | done |
| 002 | [Phoenix scaffold](002-phoenix-scaffold.md) | tooling | done |
| 003 | [Skill graph and goals](003-skill-graph.md) | gap analysis | done |
| 004 | [Skill profiles](004-skill-profiles.md) | skill profile | done |
| 005 | [Gap analysis](005-gap-analysis.md) | gap analysis | done |
| 006 | [Learning path and progress](006-path-and-progress.md) | path, progress | done |
| 007 | [LLM gateway](007-llm-gateway.md) | agent feature | done |
| 008 | [Advisor](008-advisor.md) | agent feature | done |
| 009 | [UI](009-ui.md) | all | done |
| 010 | [Docs and submission](010-submission.md) | submission | in progress |
| 011 | [Loading states and UX polish](011-loading-and-ux.md) | interface | done |
| 012 | [Long reviews cut off mid-answer](012-advisor-truncation.md) | agent feature | done |
| 013 | [Faster path review](013-faster-review.md) | agent feature | done |
| 014 | [Choose how much the review covers](014-review-scope.md) | agent feature | done |
| 015 | [Home shows real progress; confirmations fade out](015-home-paths-and-flash.md) | progress check | done |

The full plan is in [plans/roadmap.md](plans/roadmap.md).
