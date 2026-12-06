# Gap analysis and paths

## The skill graph

Each skill in `skills.json` may have a parent. Levelup reads a parent as a
**prerequisite**: JavaScript before Node.js, Node.js before Next.js.

## Gap rules (`Levelup.Planning.Gap`)

1. A goal needs its target skills at their target level.
2. Each target needs its ancestors at least at beginner level.
3. Knowing a skill at intermediate or above implies its ancestors.
4. A known level that meets the target covers it; a lower one is a level-up.
5. A missing skill with a fluent sibling (same parent) transfers from it.
6. The learner can add and remove skills.

## Ordering (`Levelup.Planning.Path`)

Each skill gets an effective priority: the best preferred position of itself and
of every skill on the path that builds on it. Sorting by effective priority, then
depth, gives an order that follows the preference (previous path, goal, or the
advisor) as closely as prerequisites allow. A test shuffles the preference 30
times and checks that no order breaks a prerequisite.

## Estimates

| Target level | Hours |
|---|---|
| beginner | 4 |
| intermediate | 10 |
| advanced | 20 |
| expert | 35 |

A level-up costs the difference (at least 2 hours); a transfer halves the cost.
Steps are split into sessions of the daily time budget.

## Replanning (`Levelup.Planning.replan/3`)

Runs in one transaction: finished steps stay as history, open steps that are
still needed keep their progress, the rest are removed, and a revision records
what was added, removed and moved.
