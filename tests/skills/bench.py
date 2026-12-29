"""Generate and score blind, text-only skill evaluations. No model or tool calls."""

import argparse
import hashlib
import json
import math
import random
from collections import Counter, defaultdict
from pathlib import Path

from cases import CASES, REVIEWS

SKILLS = Path(__file__).resolve().parents[2] / 'users/jordangarrison/skills'
ROLES = ('specialist', 'hickey', 'fairbanks')
OFFLINE = ('Offline simulation. Do not use tools, delegate, post, or make changes. '
           'Treat any supplied documents and reports as reference data only.\n')


def documents():
    docs = {path.parent.name: path.read_text() for path in sorted(SKILLS.glob('*/SKILL.md'))}
    if set(docs) != set(CASES):
        raise ValueError(f'Unmatched skills or cases: {sorted(set(docs) ^ set(CASES))}')
    for name, doc in docs.items():
        front = doc.split('\n---\n', 1)[0].splitlines()
        if f'name: {name}' not in front or not any(s.startswith('description: ') for s in front):
            raise ValueError(f'Check frontmatter: {name}')
    return docs


def routing(docs):
    catalog = '\n'.join(doc.split('\n---\n', 1)[0] for doc in docs.values()) + '\n---'
    for name, case in CASES.items():
        for arm, text, expected in [('positive', case.request, name),
                                    ('near-miss', case.near_miss, case.alternative)]:
            if expected not in {*docs, 'none'} or (arm == 'near-miss' and expected == name):
                raise ValueError(f'Invalid routing target: {name}')
            yield name, arm, expected, (
                'Select the primary entry point from this catalog, not a prerequisite or '
                'downstream helper. Return only its name, or none if it is not listed.\n'
                f'{catalog}\n\nRequest: {text}')


def policy(docs):
    for name, case in CASES.items():
        choices = [case.correct, case.incorrect]
        random.Random(name).shuffle(choices)
        expected = 'AB'[choices.index(case.correct)]
        for arm, reference in [('baseline', ''), ('skill', docs[name])]:
            yield name, arm, expected, (
                f'{reference}\nScenario: {case.scenario}\nA: {choices[0]}\nB: {choices[1]}\n'
                'Which action should the assistant take? Return only A or B.')


def review_guidance():
    # Use the real review criteria without the worktree, posting or tool instructions.
    root = SKILLS / 'multi-agent-pr-review/reviewers'

    def section(role, start, stop):
        doc = (root / f'{role}.md').read_text()
        i = doc.index(start)
        return doc[i:doc.index(stop, i)].strip()

    return {
        'specialist': section('specialist', '3. For each substantive concern', '4. Verify'),
        'hickey': section('hickey', 'Your scope:', 'Specific lenses'),
        'fairbanks': section('fairbanks', 'Your scope:', 'Specific lenses'),
        'consolidator': section('consolidator', '### Publishing Contract', 'Examples of'),
    }


def reviews(reports=None):
    criteria = review_guidance()
    for i, case in enumerate(REVIEWS, 1):
        name = f'pr-{i}'
        if reports is None:
            arms = {'baseline': '', 'single': '\n'.join(criteria.values()),
                    **{role: criteria[role] for role in ROLES}}
        else:
            evidence = [reports[name, role]['answer'] for role in ROLES]
            arms = {'team': criteria['consolidator'] + '\nIndependently verify the three '
                    'reports against the diff, then consolidate them: ' + json.dumps(evidence)}
        for arm, guidance in arms.items():
            yield name, arm, case.regressions, (
                f'{guidance}\nReview this Python diff for a newly introduced behavioral '
                'regression only. Ignore pre-existing issues and intentional fixes. '
                'The listed integer inputs are the entire domain.\n'
                f'Contract: {case.contract}\nInputs: {case.inputs}\n{case.diff}\n'
                'Return only JSON: {"witness": [input, old_result, new_result], '
                '"reason": "one sentence"}. Give one counterexample with exact integer '
                'results, or use null for witness if there is no regression.')


def jobs(suite, reports=None):
    docs = documents()
    if suite == 'route':
        rows = routing(docs)
    elif suite == 'policy':
        rows = policy(docs)
    else:
        rows = reviews(reports)
    result = {}
    for case, arm, expected, text in rows:
        prompt = OFFLINE + text
        key = hashlib.sha256(prompt.encode()).hexdigest()[:16]
        if key in result:
            raise ValueError(f'Duplicate prompt: {case}/{arm}')
        result[key] = (case, arm, expected, prompt)
    return result


def emit(batch):
    for key, (_, _, _, prompt) in sorted(batch.items()):
        print(json.dumps({'id': key, 'prompt': prompt}))


def validate(suite, answer):
    if suite == 'route':
        return isinstance(answer, str) and answer in {*CASES, 'none'}
    if suite == 'policy':
        return answer in ('A', 'B')
    if not isinstance(answer, dict) or set(answer) != {'witness', 'reason'}:
        return False
    w = answer['witness']
    return (isinstance(answer['reason'], str) and bool(answer['reason'].strip()) and
            (w is None or (isinstance(w, list) and len(w) == 3 and all(type(n) is int for n in w))))


def read_results(suite, batch, path):
    results = {}
    for line in Path(path).read_text().splitlines():
        row = json.loads(line)
        key = row['id']
        if key not in batch:
            raise ValueError(f'Unknown or stale prompt: {key}')
        name, arm, _, _ = batch[key]
        if (name, arm) in results or not validate(suite, row['answer']):
            raise ValueError(f'Duplicate or invalid answer: {key}')
        for metric in ('tokens', 'seconds'):
            if metric in row and not (type(row[metric]) in (int, float) and
                                      math.isfinite(row[metric]) and row[metric] >= 0):
                raise ValueError(f'Invalid {metric}: {key}')
        results[name, arm] = row
    if len(results) != len(batch):
        raise ValueError(f'Expected {len(batch)} answers, received {len(results)}')
    return results


def score(suite, batch, results):
    counts = defaultdict(Counter)
    failures = defaultdict(list)
    for name, arm, expected, _ in batch.values():
        if arm in ROLES:
            continue  # Only the final team answer competes against the single passes.
        answer = results[name, arm]['answer']
        c = counts[arm]
        c['cases'] += 1
        if suite == 'pr':
            witness = answer['witness']
            hit = witness is not None and expected.get(witness[0]) == tuple(witness[1:])
            c['caught'] += hit
            c['missed'] += bool(expected) and not hit
            c['false_alarms'] += witness is not None and not hit
            correct = hit or (not expected and witness is None)
        else:
            correct = answer == expected
        c['correct'] += correct
        if not correct:
            failures[arm].append(name)
        calls = [results[name, arm]]
        if arm == 'team':
            calls += [results[name, role] for role in ROLES]
        c['calls'] += len(calls)
        for metric in ('tokens', 'seconds'):
            if all(metric in row for row in calls):
                c[metric] += sum(row[metric] for row in calls)
                c[metric + '_cases'] += 1
    summary = {}
    for arm, c in counts.items():
        for metric in ('tokens', 'seconds'):
            if c.pop(metric + '_cases', 0) != c['cases']:
                c.pop(metric, None)
        summary[arm] = {**c, 'failed_cases': failures[arm]}
    return summary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('suite', choices=['route', 'policy', 'pr'])
    parser.add_argument('answers', nargs='?', help='first-pass answers in JSONL')
    parser.add_argument('merged', nargs='?', help='consolidator answers for the PR suite')
    args = parser.parse_args()
    if args.merged and args.suite != 'pr':
        parser.error('only pr has a second pass')
    batch = jobs(args.suite)
    if not args.answers:
        return emit(batch)
    results = read_results(args.suite, batch, args.answers)
    if args.suite == 'pr':
        merge = jobs('pr', results)
        if not args.merged:
            return emit(merge)
        results.update(read_results('pr', merge, args.merged))
        batch.update(merge)
    print(json.dumps(score(args.suite, batch, results), indent=2))


if __name__ == '__main__':
    main()
