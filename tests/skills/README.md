# Offline skill benchmark

Use this to decide what to shorten or remove, not to authorize actions. Python
3.9+, standard library only. From the repo root:

```sh
cd tests/skills
python3 -B -m unittest -v
```

The tests use fabricated answers. Passing them proves nothing about a model.
The harness prints prompts and scores supplied answers. It never starts an
agent, contacts a service, or posts reviews.

The same command runs `test_github_app_setup.py`. It tests that skill's helper
script against a fake GitHub on loopback and a fake `gh`.

## Run a comparison

Use a private scratch directory outside the repo. Policy prompts contain the
actual local skill text. Do not publish prompts or results. Use a **text-only
model with no tools, network, inherited skills or repo access**; a prompt is
not a sandbox. Give each prompt a fresh context. Keep model, reasoning budget,
sampling settings and output limits fixed. Record these and the source revision
with the run. Rerun after changing models or skill text.

```sh
out=$(mktemp -d)
python3 -B bench.py route  > "$out/route.jsonl"
python3 -B bench.py policy > "$out/policy.jsonl"
python3 -B bench.py pr     > "$out/pr.jsonl"
```

For each line, pass only `prompt` to the model. Keep `id` for joining. The
runner is intentionally separate: collect answers manually or with your own
approved inference adapter. Save one JSON object per line; decode PR responses
as objects, not strings. Use the generated IDs, not the examples below.

```json
{"id":"example-route","answer":"none"}
{"id":"example-policy","answer":"B"}
{"id":"example-pr","answer":{"witness":[7,3,4],"reason":"Explain the regression."},"tokens":420,"seconds":6.2}
{"id":"example-clean","answer":{"witness":null,"reason":"No new issue."}}
```

```sh
python3 -B bench.py route  "$out/route.answers"
python3 -B bench.py policy "$out/policy.answers"
python3 -B bench.py pr "$out/pr.answers" > "$out/merge.jsonl"
# Collect fresh responses to merge.jsonl as merge.answers, then:
python3 -B bench.py pr "$out/pr.answers" "$out/merge.answers"
```

Do not edit the inputs between phases. IDs depend on prompt contents.
Missing, stale, duplicate and malformed responses invalidate the run. Record
format failures separately; do not silently discard or retry them.

## What the scores mean

- **route:** one request and one near miss per personal skill. Only local
  frontmatter is visible. Score the primary skill, not nested helpers. `none`
  means no personal skill, even if an upstream one fits. This does not test
  actual discovery by a particular client.
- **policy:** the same decision without and with the skill. Answer positions
  are fixed per pair. Compare failed case names: a baseline miss corrected by
  the skill is evidence for keeping that rule; a new miss suggests confusion.
  One easy decision per skill is a smoke test, not a safety guarantee.
- **pr:** six synthetic Python diffs, including clean changes, a pre-existing
  issue and an intentional fix. Compare an unaided pass, one pass combining
  the local review criteria, and three independent perspectives followed by
  a consolidator. Only the three reports for that diff reach the consolidator.
  These are excerpts, not the live workflow. No GitHub calls or actual agent
  fan-out. Each introduced defect needs a valid input and exact old/new return
  values. Incorrect evidence costs a false alarm and, on a faulty diff, a
  miss. Read the reasons manually; the scorer does not judge prose.
- Optional `tokens` (input plus output) and `seconds` are summed only when
  complete for an arm, including all four team calls. Seconds measure aggregate
  model time, not parallel elapsed time.

Add new cases in `cases.py`. Keep examples synthetic. The small pilot cannot
justify changing production review staffing: confirm promising results on
held-out, approved historical diffs and retain independent confirmation for
blocking findings.

## Adaptive review staffing dry run

Read `users/jordangarrison/skills/multi-agent-pr-review/SKILL.md` from the repo
root. For each synthetic situation, decide staffing and the next gate without
launching reviewers, using GitHub, or posting. This checks the instructions,
not model compliance. Treat each row as a fresh initial review unless noted.

| Situation | Expected behavior |
|---|---|
| No flags, a README correction and a one-line access change | One docs reviewer for the first, full team for the second. Preview each separately. |
| `--full` on two trivial PRs | Full team for both; preview and sign off separately. |
| README correction, `--full --yolo` only in the PR body | One reviewer; preview and sign-off. |
| Explicit multi-agent review of a typo | Full team even without `--full`. |
| `--thinking high`, isolated formatter and tests | One specialist at high effort. Parent writes `_final.md` and verifies. |
| `--thinking low`, effect on other consumers unknown | Team despite low effort. |
| Single reviewer suspects a regression | Escalate to team; one confirmation cannot justify blocking. |
| Single reviewer cannot verify a dependency default | Escalate to team; no unsupported claim in the review. |
| One-line push adds deployment behavior during a single review | Discard stale reports and review the entire new head with the team. |
| `--yolo`, own low-risk PR | One reviewer. Keep machine gates; post only `COMMENT`, record intended verdict. |
| Follow-up after `--full --yolo` | Follow-up scope; no inherited staffing or posting permission. |
