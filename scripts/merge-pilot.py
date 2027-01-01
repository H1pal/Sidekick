#!/usr/bin/env python3
"""Read-only GitHub evidence gate for the Sidekick documentation pilot."""
import argparse
import json
import re
import subprocess
import sys

REPO = 'H1pal/Sidekick'
JOBS = {'branch-policy', 'macos', 'plugin'}
REVIEW_APP = 347564
WORKFLOW = 391719649
BRANCH = r'(?:feature|fix|refactor)/#([1-9][0-9]*)-[a-z0-9]+(?:-[a-z0-9]+)*'
SHA = r'[0-9a-f]{40}'


class Blocked(Exception):
    pass


def require(condition, reason):
    if not condition:
        raise Blocked(reason)


def validate(pr, files, sha, issue):
    head, base = pr['head'], pr['base']
    require(pr['state'] == 'open' and not pr['draft'] and pr['mergeable_state'] == 'clean',
            'PR이 열려 있고 병합 가능한 상태여야 합니다.')
    require(head['repo']['full_name'] == base['repo']['full_name'] == REPO and base['ref'] == 'develop',
            '동일 저장소의 develop 대상 PR만 허용합니다.')
    require(head['sha'] == sha and re.fullmatch(SHA, sha), '최신 PR SHA가 일치하지 않습니다.')
    branch = re.fullmatch(BRANCH, head['ref'])
    require(branch and int(branch[1]) == issue, '브랜치와 이슈 번호가 다릅니다.')
    refs = re.findall(r'(?im)^\s*-?\s*Refs #([1-9][0-9]*)\s*$', pr.get('body') or '')
    require(refs == [str(issue)], 'PR 본문에 작업 이슈 하나를 Refs로 연결해야 합니다.')
    require(files and all(re.fullmatch(r'docs/(?:[a-z0-9_-]+/)*[a-z0-9_-]+\.md', f['filename'])
                          and f['status'] in {'added', 'modified'} for f in files),
            '파일럿은 docs/ 아래 Markdown 추가·수정만 허용합니다.')


def validate_base(pr, base_sha):
    require(re.fullmatch(SHA, base_sha) and pr['base']['sha'] == base_sha,
            'PR 기준 SHA가 현재 develop과 다릅니다.')


def validate_trees(old, new):
    changed = {path for path in old.keys() | new.keys() if old.get(path) != new.get(path)}
    require(changed and all(
        re.fullmatch(r'docs/(?:[a-z0-9_-]+/)*[a-z0-9_-]+\.md', path)
        and path in new and new[path][:2] == ('100644', 'blob')
        and (path not in old or old[path][:2] == ('100644', 'blob')) for path in changed
    ), '파일럿은 일반 Markdown 파일의 추가·수정만 허용합니다.')


def validate_evidence(jobs, number, merge_sha):
    expected = f'PR evidence {number} {merge_sha}'
    matches = [step for job in jobs if job['name'] == 'branch-policy'
               for step in job.get('steps', []) if step['name'] == expected]
    require(len(matches) == 1 and matches[0]['conclusion'] == 'success',
            '대상 PR의 정확한 통합 커밋을 검사한 CI 근거가 없습니다.')


def validate_ci(run, jobs, sha, branch):
    require(run['event'] == 'pull_request' and run['head_sha'] == sha
            and run['head_branch'] == branch and run['head_repository']['full_name'] == REPO
            and run['conclusion'] == 'success', '최신 PR CI 실행이 통과하지 않았습니다.')
    require(len(jobs) == len(JOBS) and {job['name'] for job in jobs} == JOBS
            and all(job['conclusion'] == 'success' for job in jobs), '필수 CI 작업이 모두 통과하지 않았습니다.')


def validate_review(checks, comments, sha):
    trusted = [check for check in checks if check['name'] == 'CodeRabbit' and check['app']['id'] == REVIEW_APP
               and check['head_sha'] == sha]
    require(len(trusted) == 1 and trusted[0]['conclusion'] == 'success', '최신 CodeRabbit 검사가 필요합니다.')
    require(any(
        c['user']['login'] == 'coderabbitai[bot]' and c['user']['type'] == 'Bot'
        and review_covers(c['body'], sha)
        and re.search(r'<!-- recent_review_status_start -->\s*'
                      r'No actionable comments were generated in the recent review\.\s*'
                      r'<!-- recent_review_status_end -->', c['body'])
        for c in comments), '동일 커밋에 대한 수정 사항 없는 독립 리뷰 근거가 없습니다.')


def review_covers(body, sha):
    match = re.search(r'<!-- final_review_risk_coverage:(\{[^\n]+\}) -->', body)
    if not match:
        return False
    try:
        coverage = json.loads(match[1])
    except json.JSONDecodeError:
        return False
    return coverage == {'sourceCommitId': sha, 'coveredCommitId': sha, 'kind': 'reviewed'}


def read(endpoint, paginate=False):
    args = ['gh', 'api', '--method', 'GET']
    if paginate:
        args += ['--paginate', '--slurp']
    return json.loads(subprocess.check_output([*args, f'repos/{REPO}/{endpoint}'], text=True))


def develop_sha():
    return read('git/ref/heads/develop')['object']['sha']


def tree_entries(tree_sha):
    require(re.fullmatch(SHA, tree_sha), '유효한 Git 트리 SHA가 필요합니다.')
    tree = read(f'git/trees/{tree_sha}?recursive=1')
    require(tree['sha'] == tree_sha and tree['truncated'] is False, '전체 Git 트리를 읽지 못했습니다.')
    entries = tree['tree']
    paths = {entry['path']: (entry['mode'], entry['type'], entry['sha']) for entry in entries}
    require(len(paths) == len(entries), 'Git 트리 경로가 중복되었습니다.')
    return {path: entry for path, entry in paths.items() if entry[1] != 'tree'}


def latest_run(runs):
    require(runs, 'PR CI 실행이 없습니다.')
    numbers = [run['run_number'] for run in runs]
    require(all(type(number) is int and number > 0 for number in numbers)
            and len(set(numbers)) == len(numbers), '최신 PR CI 실행을 특정할 수 없습니다.')
    return max(runs, key=lambda run: run['run_number'])


def current_run(sha):
    data = read(f'actions/workflows/{WORKFLOW}/runs?event=pull_request&head_sha={sha}&per_page=100')
    require(data['total_count'] == len(data['workflow_runs']), '전체 PR CI 실행을 확인하지 못했습니다.')
    return latest_run(data['workflow_runs'])


def run_gate(number, issue, sha):
    base_sha = develop_sha()
    pr = read(f'pulls/{number}')
    validate_base(pr, base_sha)
    files = [f for page in read(f'pulls/{number}/files?per_page=100', True) for f in page]
    require(len(files) == pr['changed_files'], '전체 변경 파일을 확인하지 못했습니다.')
    validate(pr, files, sha, issue)
    comparison = read(f'compare/{base_sha}...{sha}')
    require(comparison['status'] == 'ahead' and comparison['merge_base_commit']['sha'] == base_sha,
            '현재 develop을 포함한 PR head만 검증할 수 있습니다.')
    merge_sha = pr.get('merge_commit_sha') or ''
    require(re.fullmatch(SHA, merge_sha), 'PR 통합 커밋을 확인하지 못했습니다.')
    base_commit = read(f'git/commits/{base_sha}')
    head_commit = read(f'git/commits/{sha}')
    merge_commit = read(f'git/commits/{merge_sha}')
    require([parent['sha'] for parent in merge_commit['parents']] == [base_sha, sha]
            and merge_commit['tree']['sha'] == head_commit['tree']['sha'],
            '통합 커밋의 부모와 트리가 현재 기준 및 PR head와 일치하지 않습니다.')
    validate_trees(tree_entries(base_commit['tree']['sha']), tree_entries(head_commit['tree']['sha']))
    linked_issue = read(f'issues/{issue}')
    require(linked_issue['state'] == 'open' and 'pull_request' not in linked_issue, '열린 작업 이슈가 필요합니다.')
    run = current_run(sha)
    jobs = read(f"actions/runs/{run['id']}/attempts/{run['run_attempt']}/jobs?per_page=100")
    require(jobs['total_count'] == len(jobs['jobs']), '전체 CI 작업을 확인하지 못했습니다.')
    validate_ci(run, jobs['jobs'], sha, pr['head']['ref'])
    validate_evidence(jobs['jobs'], number, merge_sha)
    checks = [check for page in read(f'commits/{sha}/check-runs?filter=latest&per_page=100', True)
              for check in page['check_runs']]
    comments = [c for page in read(f'issues/{number}/comments?per_page=100', True) for c in page]
    validate_review(checks, comments, sha)
    inline = [c for page in read(f'pulls/{number}/comments?per_page=100', True) for c in page]
    require(not any(c['user']['login'] == 'coderabbitai[bot]' for c in inline),
            '인라인 리뷰 의견이 있는 PR은 파일럿 자동 병합 대상이 아닙니다.')
    latest = read(f'pulls/{number}')
    validate(latest, files, sha, issue)
    validate_base(latest, base_sha)
    require(latest.get('merge_commit_sha') == merge_sha and develop_sha() == base_sha,
            '검증 중 develop 또는 PR 통합 커밋이 변경되었습니다.')
    latest_ci = current_run(sha)
    require(all(latest_ci[key] == run[key] for key in ('id', 'run_attempt', 'conclusion')),
            '검증 중 PR CI 실행이 변경되었습니다.')
    return run['id']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('pr', type=int)
    parser.add_argument('issue', type=int)
    parser.add_argument('sha')
    args = parser.parse_args()
    if min(args.pr, args.issue) <= 0 or not re.fullmatch(SHA, args.sha):
        parser.error('양의 PR/이슈 번호와 소문자 40자리 SHA가 필요합니다.')
    try:
        run = run_gate(args.pr, args.issue, args.sha)
    except (Blocked, KeyError, TypeError, ValueError, subprocess.CalledProcessError) as error:
        print(f'검증 차단: {error}', file=sys.stderr)
        return 1
    print(f'검증 통과: PR #{args.pr}, 이슈 #{args.issue}, SHA {args.sha}, CI {run}. 병합은 수행하지 않았습니다.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
