# Git 작업 규칙

기준일: 2026-10-21 · 상태 갱신: 2026-10-22 · 적용 대상: H1pal/Sidekick · 사용자 지정 규칙

## 브랜치와 이슈

`main`은 production, `develop`은 staging이다. 두 브랜치 외에는 실제 이슈와 1:1로 연결한다. 이슈를 먼저 확인하고 다음 형식으로 브랜치를 만든다.

| 종류 | 이름과 대상 |
| --- | --- |
| feature / fix / refactor | `prefix/#실제이슈번호-영문소문자-kebab` → `develop` PR |
| hotfix | 같은 이름 형식, `main`과 `develop` 모두 PR 가능 |
| release | `release/v2.0.0`과 같은 semver 형식 → `main` PR. 이름의 이슈 번호 예외지만 실제 release 이슈와 1:1 문서 매핑 필수 |

작업 브랜치의 검증 형식은 `^(feature|fix|refactor|hotfix)/#[1-9][0-9]*-[a-z0-9]+(-[a-z0-9]+)*$`다. `#`는 필수이며 한국어·대문자·공백·period는 허용하지 않는다. `release/vMAJOR.MINOR.PATCH`의 점은 예외다. 브랜치 이름은 셸에서 항상 인용한다. 예: `git switch -c 'feature/#1-m0-panel-bootstrap'`.

| 실제 이슈 | 대응할 브랜치 | 현재 상태 |
| --- | --- | --- |
| [#1 M0 패널·초기 구성](https://github.com/H1pal/Sidekick/issues/1) | `feature/#1-m0-panel-bootstrap` | [PR #4](https://github.com/H1pal/Sidekick/pull/4) → develop 병합, `4716c16` |
| [#2 IDEA JUnit 결과 복귀](https://github.com/H1pal/Sidekick/issues/2) | `feature/#2-idea-junit-result-navigation` | [PR #7](https://github.com/H1pal/Sidekick/pull/7) → develop 병합, `78d97de`; 실제 GUI 검증 대기 |
| [#3 브리지 실행 계약·상태](https://github.com/H1pal/Sidekick/issues/3) | `feature/#3-bridge-run-contract-state` | [PR #5](https://github.com/H1pal/Sidekick/pull/5) → develop 병합, `70b9901` |
| [#6 인증된 loopback 브리지](https://github.com/H1pal/Sidekick/issues/6) | `feature/#6-authenticated-loopback-bridge` | `/private/tmp/sidekick-bridge`, 구현 중 |
| [#8 플러그인 wire 계약](https://github.com/H1pal/Sidekick/issues/8) | `feature/#8-plugin-wire-contract` | `/private/tmp/sidekick-plugin-contract`, base `78d97de`에서 codec·fixture 검증 착수 |
| [#9 실행·협업 문서 동기화](https://github.com/H1pal/Sidekick/issues/9) | `feature/#9-workflow-docs-sync` | `/private/tmp/sidekick-docs`, 원본 보존 검증 후 문서 PR 준비 |

release 이슈는 해당 작업 착수 시 실제 번호를 확인해 여기에 매핑한다. 없는 번호를 추정해 쓰지 않는다.

## 구현 인계와 병합

git_manager는 브랜치·이슈 범위를 정리해 기본 기능 구현을 dev_worker에게 인계하고, 구현 결과를 코드 리뷰·필요 수정·검증·PR·병합으로 연결한다. 직접 리뷰 수정은 부모의 명시 배정과 파일 소유권 인계 후 가능하며 관련 테스트를 실행한다. 같은 파일의 동시 쓰기는 금지한다.

각 PR은 이슈·변경 범위·검사 결과·미검증 항목을 설명한다. CI 통과와 독립 코드 리뷰 증거를 확보하고 필요한 수정을 검증한 뒤 대상 브랜치로 병합한다. feature/fix/refactor는 develop, release는 main을 따른다. hotfix는 두 대상에 필요한 PR을 만들고 결과를 기록한다. main은 [출시 게이트](roadmap.md)를 유지하며 미검증 개발 상태를 production 출시 완료로 표시하지 않는다.

이번 사용자 지시는 통상적인 이슈·브랜치·push·PR·리뷰·필요 수정·병합 수행을 승인한다. 배정된 범위에서 같은 승인을 다시 요청하지 않는다. 원격의 PRIVATE 설정과 기존 MIT `LICENSE`를 보존한다. 보호 설정 변경은 아직 배정되지 않았다.

## 현재 통합 배정안

2026-10-22 기준 #1/#3/#2의 PR #4/#5/#7은 develop에 병합됐고 최신 병합 commit은 `78d97de9ad72930fd310a573d6aa3bafb7264d93`다. 원격 main은 기존 LICENSE만 있는 production 기준을 유지하고 저장소는 PRIVATE다. #6은 별도 bridge worktree에서 구현 중이다. `/Users/gmlvkf282/Desktop/Sidekick` 원본은 origin 미설정·`codex/m0-panel`의 미커밋 snapshot으로 보존하고 아직 동기화하지 않았다. 문서 변경은 별도 실제 이슈·문서 PR로 통합한 뒤 보존 동기화할 예정이다. 각 체크아웃에 담당자가 쓰는 동안 checkout·stage·commit·merge를 하지 않는다. 상세 검증 범위는 [재개 기록](../tasks/execution-log.md)을 따른다.

모든 Git 변경은 git_manager 한 명이 순차 수행한다. 기존 파일·미커밋 변경·커밋 이력을 보존하고 force push·이력 재작성은 금지한다. 전체 추가 대신 검토된 경로만 stage한다. 커밋 메시지는 `<type>: 한국어 개조식`, 50자 이내, 끝 마침표 없이 작성한다.
