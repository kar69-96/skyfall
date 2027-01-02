# Picking the app a request needs

`skyfall bench app-pick` asks the model which app each request is meant for and
grades the answer. It is the one decision Skyfall makes when the app in front is
one it may not control. Nothing is opened, clicked or typed.

```sh
skyfall bench app-pick --label 1.0 --out replies.json   # ask the model, keep its replies
skyfall bench app-pick --replay replies.json            # grade kept replies, no model
```

Both take `--split dev` (the default) or `--split test`. `--model` takes another
model file.

## This is an eval set, not training data

Keep these requests, and rewordings of them, out of anything a model is trained
on. Use `dev` to look at mistakes and to tune the prompt; only report `test`.

## Results

Right answers, on an M3 Pro (2027-01-01):

| split | cases | Gemma 1.0 | Gemma 1.1 |
|---|---:|---:|---:|
| `dev` | 20 | 19 | 16 |
| `test` | 20 | 14 | 17 |

1.1 gained three cases in `test` and lost three in `dev`: it more often says "none",
which is right for small talk and wrong for questions about the weather. The replies
are in `bench/results/app-pick-<model>-<split>.json`. With 20 cases a split, a
difference of one or two is chance: compare two models case by case.

## Reading the numbers

- A replay grades what a model said at the time. It shows a change in how a reply
  is read or what counts as right; a new prompt or model has to be recorded again.
- A recording with a missing, repeated or changed case is an error, not a score.
- Replies are matched against the fixed `apps` in `cases.json`, not the apps of
  this Mac. A reply that names none of them is wrong, and needing no app has to
  be said as "none".
- The model gives a short answer without its reasoning, so the recording holds
  the request and that answer.

To add a case, add it to `cases.json` with every app that would be right in
`accept`, and record the split again.
