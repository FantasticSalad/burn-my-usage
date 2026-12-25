# Job ideas

Jobs to copy into `jobs.md` in your burn home, or to ask for by name ("add the flaky test hunt to my
burn jobs, for api"). Change the repo, the numbers and the "Done when". `takes` is a guess until the
first run replaces it with what the job really used.

Contents: what makes a good job, art and media, games, tests, code, docs and languages, data and AI,
reading and research, what doesn't suit a job.

## What makes a good job

- **It comes in slices.** "The next ten props" fits any week. "All the props" fits none. Keep the full
  list in the repo, and let each run take the next few and tick them off.
- **A run can check it alone.** A triangle count, a passing test, a rendered preview. For anything
  judged by eye, ask for one image that shows the whole batch.
- **It works without a window.** Blender, Inkscape, ImageMagick, FFmpeg and Playwright all run from the
  command line. A program that needs clicking doesn't.
- **Big ones wait.** Give anything over about 10% of a week `when: end of week`, so it uses what's
  left and not what you were about to need.

## Art and media

| Job | Fields | What to ask for |
|---|---|---|
| Blender props | every 14 days, end of week, takes 15%, needs blender | Build the next ten props in `docs/props.md` with Python scripts run by `blender --background --factory-startup`. Keep the scripts. Done when each has a .glb under 5,000 triangles and a preview, and one image shows all ten |
| Lighter copies of models | every month, end of week, takes 10%, needs blender | Make lower-detail and collision versions of models that have none. Done when each is under half the triangles and a side-by-side image shows both |
| Icon set | every 14 days, takes 5% | Draw the next eight icons in `docs/icons.md` as SVG on the existing grid and stroke. Done when they render cleanly at 16, 24 and 48 pixels in one image |
| Image tidy-up | every month, needs magick | Find images shipped at over twice the size they're shown. Resize copies on a branch. Done when the page looks the same in before and after screenshots, with the bytes saved |
| Fresh screenshots | every 14 days | Retake the README and docs screenshots with Playwright from seeded demo data. Done when each matches what the app shows now, and nothing personal is in one |
| Captions and alt text | every month, takes 5% | Write alt text for images that have none, from the image and the text around it. Done when a check finds no image without it |

## Games

| Job | Fields | What to ask for |
|---|---|---|
| Playtest bot | every week, end of week, takes 15% | Have a scripted player run every level 50 times. Done when there's a table of finish rates and times, and the two worst levels have a suggested change |
| New levels | every 14 days, end of week, takes 15% | Make three levels in the game's own format. Done when the solver proves each can be finished and a map image of each is on the card |
| Lines for characters | every 14 days, takes 5% | Draft twenty lines for the next character in `docs/cast.md`, in that voice. A draft for you to cut |

## Tests

| Job | Fields | What to ask for |
|---|---|---|
| Flaky test hunt | every 14 days, end of week, takes 5% | Run the suite 30 times. Done when each test that failed even once has a cause and either a fix or a card |
| Tests that can't fail | every month, end of week, takes 15% | Break the code on purpose, one small change at a time, in the next module on the list. Done when every change some test misses has a test that catches it |
| Strange input | every month, takes 10% | Feed random and broken input to one parser or endpoint. Done when each crash has a small test and a fix |
| The least tested file | every week, takes 5% | Take the file with the most changes and the least coverage. Done when its main paths and its errors have tests that fail on broken code |

## Code

| Job | Fields | What to ask for |
|---|---|---|
| One folder at a time | every week, end of week, takes 15% | Carry on a big move you've already decided on and started (strict types, a new API) in the next folder listed in `docs/migration.md`. Done when that folder is finished, the suite passes and the list is ticked |
| The slowest thing | every month, takes 10% | Profile the main page or command and fix the worst cost. Done when a repeatable measurement shows it, before and after |
| Accessibility, page by page | every week, takes 5% | Check the next page with an automated checker and the keyboard. Done when its serious problems are fixed or on a card |
| Dead code | every month, takes 5% | Remove what nothing calls, a little at a time. Done when the suite and the build pass and the card says how you know it's unused |

## Docs and languages

| Job | Fields | What to ask for |
|---|---|---|
| Examples that run | every 14 days, takes 5% | Run every example in the docs. Done when each works as written or is fixed |
| Translations | every 14 days, takes 5% | Translate the strings added since last time, keeping placeholders and the glossary. Done when no key is missing. A draft until a speaker has read it |
| A tutorial | every month, end of week, takes 10% | Write the next one in `docs/tutorials.md`. Done when following it from an empty folder works |

## Data and AI

| Job | Fields | What to ask for |
|---|---|---|
| Test data | every month, takes 5% | Add 200 made-up records that cover the odd cases in `docs/data.md`. Nothing real. Done when they load and each case is there |
| Prompt checks | every 14 days, takes 5% | Add ten cases to the set that tests your app's prompts, from kinds it handles badly. No paid calls: list what a run of the set would cost |

## Reading and research

Set `repo: none` and the report stays in the run's folder, with a card that says where.

| Job | Fields | What to ask for |
|---|---|---|
| What changed upstream | every month, takes 5% | Read the release notes of the ten dependencies that matter most. Done when there's one page: what affects you, by when, with links |
| Who else does this | every month, takes 10% | Compare three similar tools with yours, from their public pages. Done when each claim has a link and a date |
| Study cards | every week, takes 5% | In the repo that holds your notes, not `none`: turn the next chapter in `chapters.md` into question cards. Done when each has one fact and its source, and the chapter is ticked |

## What doesn't suit a job

A run can't deploy, publish, spend money, send anything, use a paid API, move a dependency up a major
version or touch a secret, however the job is worded. It asks you instead. Words and pictures the public
will see are fine as drafts on a branch, and its card says they need your eye. Leave out work that needs your eye at every step, and anything that
deletes your files.
