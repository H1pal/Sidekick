import importlib.util
import pathlib
import unittest


path = pathlib.Path(__file__).resolve().parents[1] / 'merge-pilot.py'
spec = importlib.util.spec_from_file_location('merge_pilot', path)
assert spec is not None and spec.loader is not None
loader = spec.loader
pilot = importlib.util.module_from_spec(spec)


class PilotTest(unittest.TestCase):
    def test_only_current_reviewed_document_pr_can_pass(self):
        self.assertTrue(path.is_file(), 'merge pilot is not implemented')
        loader.exec_module(pilot)
        sha = 'a' * 40
        pr = {'state': 'open', 'draft': False, 'mergeable_state': 'clean',
              'head': {'sha': sha, 'ref': 'refactor/#61-docs', 'repo': {'full_name': pilot.REPO}},
              'base': {'ref': 'develop', 'repo': {'full_name': pilot.REPO}},
              'body': '## 관련 이슈\n\n- Refs #61'}
        files = [{'filename': 'docs/automation.md', 'status': 'modified'}]
        pilot.validate(pr, files, sha, 61)
        with self.assertRaises(pilot.Blocked):
            pilot.validate(pr, files, 'b' * 40, 61)
        with self.assertRaises(pilot.Blocked):
            pilot.validate(pr, [{'filename': '.github/workflows/ci.yml', 'status': 'modified'}], sha, 61)
        with self.assertRaises(pilot.Blocked):
            pilot.validate(pr, [{'filename': 'docs/automation.md', 'status': 'renamed', 'previous_filename': 'AGENTS.md'}], sha, 61)

    def test_ci_must_be_pr_run_with_all_required_jobs(self):
        self.assertTrue(path.is_file(), 'merge pilot is not implemented')
        loader.exec_module(pilot)
        sha = 'a' * 40
        run = {'event': 'pull_request', 'head_sha': sha, 'head_branch': 'refactor/#61-docs',
               'head_repository': {'full_name': pilot.REPO}, 'conclusion': 'success'}
        jobs = [{'name': name, 'conclusion': 'success'} for name in pilot.JOBS]
        pilot.validate_ci(run, jobs, sha, 'refactor/#61-docs')
        for event in ('push', 'workflow_dispatch'):
            with self.assertRaises(pilot.Blocked):
                pilot.validate_ci(dict(run, event=event), jobs, sha, 'refactor/#61-docs')
        for invalid in (jobs[:-1], jobs[:-1] + [dict(jobs[-1], conclusion='skipped')]):
            with self.assertRaises(pilot.Blocked):
                pilot.validate_ci(run, invalid, sha, 'refactor/#61-docs')

    def test_latest_ci_never_falls_back_to_old_success(self):
        loader.exec_module(pilot)
        old = {'id': 101, 'run_number': 10, 'run_attempt': 1, 'conclusion': 'success'}
        for conclusion in (None, 'failure', 'success'):
            latest = {'id': 102, 'run_number': 11, 'run_attempt': 1, 'conclusion': conclusion}
            self.assertEqual(pilot.latest_run([latest, old]), latest)
            self.assertEqual(pilot.latest_run([old, latest]), latest)
        with self.assertRaises(pilot.Blocked):
            pilot.latest_run([old, dict(old, id=102)])
        with self.assertRaises(pilot.Blocked):
            pilot.latest_run([])

    def test_fixed_tree_diff_rejects_nonregular_files(self):
        loader.exec_module(pilot)
        old = {'docs/pilot.md': ('100644', 'blob', 'a' * 40)}
        pilot.validate_trees(old, {'docs/pilot.md': ('100644', 'blob', 'b' * 40)})
        for new in ({}, {'docs/pilot.md': ('120000', 'blob', 'b' * 40)},
                    {'docs/pilot.md': ('100755', 'blob', 'b' * 40)},
                    dict(old, **{'scripts/new.md': ('100644', 'blob', 'b' * 40)})):
            with self.assertRaises(pilot.Blocked):
                pilot.validate_trees(old, new)

    def test_ci_binds_pr_and_tested_merge_commit(self):
        loader.exec_module(pilot)
        merge = 'c' * 40
        job = {'name': 'branch-policy', 'steps': [
            {'name': f'PR evidence 62 {merge}', 'conclusion': 'success'}]}
        pilot.validate_evidence([job], 62, merge)
        for number, sha in ((63, merge), (62, 'd' * 40)):
            with self.assertRaises(pilot.Blocked):
                pilot.validate_evidence([job], number, sha)

    def test_current_base_must_match_both_snapshots(self):
        loader.exec_module(pilot)
        first = {'base': {'sha': 'a' * 40}}
        pilot.validate_base(first, 'a' * 40)
        with self.assertRaises(pilot.Blocked):
            pilot.validate_base(first, 'b' * 40)

    def test_review_must_be_fresh_and_have_no_findings(self):
        self.assertTrue(path.is_file(), 'merge pilot is not implemented')
        loader.exec_module(pilot)
        sha = 'a' * 40
        mark = '<!-- final_review_risk_coverage:{"sourceCommitId":"' + sha + '","coveredCommitId":"' + sha + '","kind":"reviewed"} -->'
        comment = {'user': {'login': 'coderabbitai[bot]', 'type': 'Bot'}, 'body': mark + '\n<!-- recent_review_status_start -->\nNo actionable comments were generated in the recent review.\n<!-- recent_review_status_end -->'}
        check = {'app': {'id': pilot.REVIEW_APP}, 'name': 'CodeRabbit', 'head_sha': sha, 'conclusion': 'success'}
        pilot.validate_review([check], [comment], sha)
        for checks, comments in (([dict(check, head_sha='b' * 40)], [comment]),
                                 ([check], [dict(comment, user={'login': 'someone', 'type': 'User'})]),
                                 ([check], [dict(comment, body=mark)]), ([check], [])):
            with self.assertRaises(pilot.Blocked):
                pilot.validate_review(checks, comments, sha)
