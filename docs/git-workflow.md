# Git 작업 규칙

기준일: 2026-10-21 · 적용 대상: H1pal/Sidekick · 사용자 지정 규칙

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
| [#1 M0 패널·초기 구성](https://github.com/H1pal/Sidekick/issues/1) | `feature/#1-m0-panel-bootstrap` | 별도 통합 체크아웃에 브랜치 생성, PR 준비 중 |
| [#2 IDEA JUnit 결과 복귀](https://github.com/H1pal/Sidekick/issues/2) | `feature/#2-idea-junit-result-navigation` | 이슈 생성 완료, 브랜치 미생성 |
| [#3 브리지 실행 계약·상태](https://github.com/H1pal/Sidekick/issues/3) | `feature/#3-bridge-run-contract-state` | 이슈 생성 완료, 브랜치 미생성 |

release 이슈는 해당 작업 착수 시 실제 번호를 확인해 여기에 매핑한다. 없는 번호를 추정해 쓰지 않는다.

## 구현 인계와 병합

git_manager는 브랜치·이슈 범위를 정리해 기본 기능 구현을 dev_worker에게 인계하고, 구현 결과를 코드 리뷰·필요 수정·검증·PR·병합으로 연결한다. 직접 리뷰 수정은 부모의 명시 배정과 파일 소유권 인계 후 가능하며 관련 테스트를 실행한다. 같은 파일의 동시 쓰기는 금지한다.

각 PR은 이슈·변경 범위·검사 결과·미검증 항목을 설명한다. CI 통과와 독립 코드 리뷰 증거를 확보하고 필요한 수정을 검증한 뒤 대상 브랜치로 병합한다. feature/fix/refactor는 develop, release는 main을 따른다. hotfix는 두 대상에 필요한 PR을 만들고 결과를 기록한다. main은 [출시 게이트](roadmap.md)를 유지하며 미검증 개발 상태를 production 출시 완료로 표시하지 않는다.

이번 사용자 지시는 통상적인 이슈·브랜치·push·PR·리뷰·필요 수정·병합 수행을 승인한다. 배정된 범위에서 같은 승인을 다시 요청하지 않는다. 원격의 PRIVATE 설정과 기존 MIT `LICENSE`를 보존한다. 보호 설정 변경은 아직 배정되지 않았다.

## 현재 통합 배정안

현재 개발·문서 담당이 쓰는 체크아웃에서는 checkout·stage·commit·merge를 하지 않는다. Git 담당은 깨끗한 별도 통합 체크아웃을 배정받아 원격 main 기준 develop과 #1 브랜치를 구성하고 기존 로컬 커밋 이력을 일반 merge로 보존한다. 이후 #2/#3 작업은 해당 파일 범위로 분리한다. 2026-10-21 별도 통합 체크아웃에서 원격 main의 LICENSE 이력으로 develop과 #1 브랜치를 생성했다. #1에는 기존 로컬 네 커밋을 일반 merge로 연결해 양쪽 이력과 LICENSE를 보존했다. #2/#3 작업은 아직 공유 작업 공간에서 구현 중이며 이 브랜치에 포함하지 않았다. PR·CI·독립 리뷰와 병합 상태는 후속 실행 증거로 기록한다.

모든 Git 변경은 git_manager 한 명이 순차 수행한다. 기존 파일·미커밋 변경·커밋 이력을 보존하고 force push·이력 재작성은 금지한다. 전체 추가 대신 검토된 경로만 stage한다. 커밋 메시지는 `<type>: 한국어 개조식`, 50자 이내, 끝 마침표 없이 작성한다.

## CI 검사

[CI 설정](../.github/workflows/ci.yml)은 모든 브랜치 push와 PR에서 실행한다. Linux 작업은 작업 브랜치 이름과 PR 대상 조합을 검사한다. 실제 이슈 존재·1:1 연결과 release 이슈 매핑은 이슈·PR 리뷰에서 추가 확인한다. macOS 작업은 `scripts/check.sh`의 포맷·전체 테스트·앱 빌드 후 `scripts/package-dev.sh`의 개발용 패키지와 ad-hoc 서명을 검사한다. AppKit 테스트를 생략하거나 실패를 성공으로 바꾸지 않는다. GUI 환경이 없으면 해당 실패를 조사하고 병합을 보류한다. 실제 메뉴 클릭·드래그·전체 화면·모니터 제거·VoiceOver 수동 검증은 별도로 남는다.

2026-10-21 [GitHub runner 목록](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)과 [macOS 15 arm64 이미지 명세](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md)를 확인해 `macos-15`와 명시적인 Xcode 16.4 경로를 선택했다. 이미지의 Xcode 16.4는 SwiftPM 도구 버전 6.0을 지원하는 도구 모음이다. [checkout v7.0.1](https://github.com/actions/checkout/releases/tag/v7.0.1)을 전체 SHA로 고정하고 자격 증명 저장을 끈다. workflow 권한은 `contents: read`다. CI 추가만으로 저장소 보호 설정이 생기지 않으며 보호 설정은 변경하지 않았다.
