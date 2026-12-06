# Using Levelup

Everything happens on one profile page, read from top to bottom.

## 1. Skill profile

*New profile*: name your profile, pick a goal (a role, a project, a new stack, or
your own words) and your time per day. List what you know with a level
(beginner to expert) and years of experience.

## 2. Skills you need (gap analysis)

The skills your goal needs that you don't have yet, each with the reason:

- **Your goal needs it** at a given level
- **Comes first**: another skill on the list builds on it
- **Level up** from your current level
- **Shorter: you know X**: you know a similar skill, so the step is halved

Remove a skill you don't want, put it back, or add one the goal didn't ask for.
The path updates and the change is recorded.

## 3. Your path

Steps in an order that never puts a skill before what it builds on. Each mark
is one session of your daily time. **Log a session**, **Mark done**, **Skip** or
**Reopen**. The side rail shows progress, the next session and the finish date;
missing a day moves the date instead of piling up work.

## 4. How your path changed

Every rebuild records what was added, removed or moved, and why.

## 5. The advisor

- **Review my path**: a focus and an exercise for the next four open steps,
  plus skip hints. Later steps get theirs when you get to them; keeping the
  answer short keeps the wait to a few seconds.
- **Question the order**: ask "why X before Y?". The advisor may suggest a new
  order; Levelup only offers it if no skill comes before what it builds on.
- **Goals in your own words** are mapped to skills when you save the profile.
- **Model** (side rail): pick any Claude or ChatGPT model whose key is set.
  Models without a key are shown greyed out with the variable to set. If the
  current model keeps failing, the panel suggests another one.
- **Simulate an LLM outage** (side rail): make the model time out, return HTTP
  503 or answer prose. The advisor falls back to rules and says why.

**Export as Markdown** saves the path for your notes.
