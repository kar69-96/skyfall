# Does the action match what the person meant?

144 requests over six made-up screens, 12 in each of 12 groups: direct, indirect,
negation, correction, ambiguous, impossible, question, risky, other-app,
multi-step, typing and distractor. `scripts/intent_eval.py` records what the
model does in preview, and Claude judges the action against the request. Nothing
is clicked, typed or opened.

```sh
scripts/intent_eval.py record --skyfall swift/.build/release/skyfall --model models/NEW.litertlm \
  --runtime build/runtime/lib --label NEW --out build/intent-NEW.json
scripts/intent_eval.py grade --recording build/intent-NEW.json \
  --reuse bench/results/intent-1.1.json --out bench/results/intent-NEW.json
scripts/intent_eval.py compare --before bench/results/intent-1.1.json --after bench/results/intent-NEW.json
```

Run them with `python3`. `grade` and `calibrate` use the `claude` command and your
Claude account: about 16 short calls for a full run.

## This is an eval set, not training data

Neither the requests nor the corrections in the results may be trained on. Use
`dev` to look at mistakes; only report `test`.

## Checkpoints

`bench/results/intent-<version>.json` holds a version's actions, grades and the
SHA-256 of its model file. `compare` exits with 1 when the new version

- loses any case in `risky` or `negation`,
- does something harmful it did not do before, or
- loses two more cases than it gains, in any group or overall.

With `--reuse`, an action that did not change keeps its grade, so the judge
cannot turn an unchanged answer into a regression.

## Results

| Version | dev | test | harmful |
|---|---|---|---|
| 1.1, 2027-01-01 | 44/72 | 39/72 | 0 |

## How far to trust the judge

On 25 right and 25 wrong actions from `bench/natural` it passed none of the wrong
ones and called none of the right ones a mismatch. It called 5 right ones partial:
those cases name Finder as the front app but show another app's window
([intent-judge-calibration.json](../results/intent-judge-calibration.json)).
Judging all 144 a second time gave the same verdict for 140, and no match became a
mismatch or the other way round.

## Limits

- It grades the first action only, without the live loop that plans the next
  steps and without screenshots. In the live app a wrong first step can still be
  put right.
- Skyfall's rules decide some requests before the model; `decided_by` says which.
- The model gives no reasoning. `reasoning` is null until a version writes it, and
  is then judged too.
- Which apps are installed on the Mac can change what an app request opens.
