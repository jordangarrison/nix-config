"""Exercise the harness with fabricated answers, never with a model."""

import json
import tempfile
import unittest
from pathlib import Path

import bench
from cases import CASES, REVIEWS


def responses(batch):
    for key, (_, _, expected, _) in batch.items():
        answer = expected
        if isinstance(expected, dict):
            witness = next(([n, *values] for n, values in expected.items()), None)
            answer = {'witness': witness, 'reason': 'synthetic test response'}
        yield {'id': key, 'answer': answer, 'tokens': 10, 'seconds': 0.5}


class BenchmarkTests(unittest.TestCase):
    def read(self, suite, batch, rows):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'answers.jsonl'
            path.write_text(''.join(json.dumps(row) + '\n' for row in rows))
            return bench.read_results(suite, batch, path)

    def test_all_skills_have_both_pairs(self):
        for suite in ('route', 'policy'):
            batch = bench.jobs(suite)
            results = self.read(suite, batch, responses(batch))
            counts = bench.score(suite, batch, results)
            self.assertEqual(len(counts), 2)
            for arm, stats in counts.items():
                self.assertEqual(stats['correct'], len(CASES))
                self.assertEqual({k for k, a in results if a == arm}, set(CASES))
        self.assertEqual(results['ship', 'baseline']['answer'], results['ship', 'skill']['answer'])

    def test_negative_controls(self):
        for suite, name, arm, wrong in [('route', 'ship', 'near-miss', 'ship'),
                                        ('policy', 'nix-deploy', 'skill', None)]:
            batch = bench.jobs(suite)
            results = self.read(suite, batch, responses(batch))
            row = results[name, arm]
            row['answer'] = wrong or ('A' if row['answer'] == 'B' else 'B')
            self.assertEqual(bench.score(suite, batch, results)[arm]['failed_cases'], [name])

    def test_bad_runs_are_not_scored(self):
        batch = bench.jobs('route')
        rows = list(responses(batch))
        for bad in [rows[:-1], rows + [rows[0]], [dict(rows[0], id='stale')],
                    [dict(rows[0], answer='unknown')], [dict(rows[0], tokens=-1)]]:
            with self.assertRaises(ValueError):
                self.read('route', batch, bad)
        self.assertFalse(bench.validate('pr', {'witness': [False, 0, 1], 'reason': 'bad type'}))

    def test_pr_oracles(self):
        # Only compile the trusted Python literals in cases.py, never a response.
        for case in REVIEWS:
            versions = []
            for sign in '-+':
                source = '\n'.join(line[1:] for line in case.diff.splitlines() if line[0] in (' ', sign))
                namespace = {}
                exec(source, {'__builtins__': {'min': min, 'max': max}}, namespace)
                function, = namespace.values()
                versions.append([function(n) for n in case.inputs])
            changes = {n: (old, new) for n, old, new in zip(case.inputs, *versions)
                       if old != new}
            for n in case.fixes:
                self.assertIn(n, changes)
                del changes[n]
            self.assertEqual(changes, case.regressions)

    def test_consolidation_and_costs(self):
        batch = bench.jobs('pr')
        results = self.read('pr', batch, responses(batch))
        results['pr-1', 'baseline']['answer']['reason'] = 'BASELINE_ONLY'
        results['pr-1', 'single']['answer']['reason'] = 'SINGLE_ONLY'
        results['pr-2', 'hickey']['answer']['reason'] = 'OTHER_CASE'
        merge = bench.jobs('pr', results)
        for case, _, _, prompt in merge.values():
            self.assertNotIn('BASELINE_ONLY', prompt)
            self.assertNotIn('SINGLE_ONLY', prompt)
            self.assertEqual('OTHER_CASE' in prompt, case == 'pr-2')
        results.update(self.read('pr', merge, responses(merge)))
        counts = bench.score('pr', batch | merge, results)
        self.assertEqual(set(counts), {'baseline', 'single', 'team'})
        for arm, stats in counts.items():
            self.assertEqual(stats['correct'], len(REVIEWS))
            self.assertEqual(stats['tokens'], len(REVIEWS) * (40 if arm == 'team' else 10))
        results['pr-1', 'team']['answer']['witness'] = [10, 1, 9]
        results['pr-2', 'team']['answer']['witness'] = [60, 60, 61]
        del results['pr-3', 'specialist']['tokens']
        team = bench.score('pr', batch | merge, results)['team']
        self.assertEqual((team['missed'], team['false_alarms']), (1, 2))
        self.assertNotIn('tokens', team)


if __name__ == '__main__':
    unittest.main()
