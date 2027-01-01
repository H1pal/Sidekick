# Sidekick

macOS 화면 가장자리에 머무르며 개발 상태를 보여주고, 필요한 작업으로 돌아가도록 돕는 데스크톱 동반자 프로젝트.

기존 프로젝트 작업명은 **pr**이며, 현재 폴더와 제품 가칭은 **Sidekick**이다. 최종 공개 제품명은 아직 정하지 않았다.

## 현재 상태

현재 병합 기준은 [Git 작업 규칙](docs/git-workflow.md)을 따른다. 아래 날짜별 기록에 나오는 정식 `Approve` 조건은 당시 기준이다.

2026-11-14 개발을 재개했다. 사용자 선택에 따라 **주 1개 핵심 작업, 매주 금요일 23:59 KST 마감**으로 [주간 계획](tasks/plan.md)을 세웠다. 첫 목표는 11월 20일까지 기존 #37 종료 증거 수정의 재검증·리뷰·통합이다. actual Zero와 실제 JUnit E2E·저장/설정·최종 캐릭터·정식 배포는 남아 있다. 2027-03-05 게시 목표는 모든 출시 게이트와 외부 준비를 통과할 때만 유효하다.

2026-11-16 확인: 문서 [PR #41](https://github.com/H1pal/Sidekick/pull/41)과 코드 [PR #42](https://github.com/H1pal/Sidekick/pull/42)는 11월 14일 이미 병합됐고 최신 push·PR CI는 각각 3개 SUCCESS다. 오늘 Astra의 병합 후 코드 리뷰는 필수 수정 0건이나 정식 `Approve` 증거는 미확보여서 W1 게이트는 미완료다. [#37은 OPEN으로 정정](https://github.com/H1pal/Sidekick/issues/37#issuecomment-6906391886)했으며 actual Zero·#27은 미완료다. 오늘의 공개 종료 API·정확 탭 조사는 구현이나 실제 IDE E2E 통과가 아니다. 근거와 검증 범위는 [실행 기록](tasks/execution-log.md)의 반복 12를 따른다.

재개 전 루트는 `develop d3f89e8` clean이며 기존 #27/#29/#37 미커밋 소스를 백업·보존했다. 아래는 날짜별 과거 검사 기록으로, 최신 HEAD를 새로 검사했다는 뜻이 아니다. 최신 결과는 [실행 기록](tasks/execution-log.md)에 별도로 추가한다.

2026-10-29 07:42 KST(10월 28일 22:42 UTC) 상태 snapshot 기준, 루트는 clean한 `develop` `683a79f`다. 이 HEAD에서 새 제품 검사를 실행했다는 뜻은 아니다. 앱의 브리지 시작·연결 관리·프로젝트 상태 표시 [#18 / PR #26](https://github.com/H1pal/Sidekick/pull/26)은 `21556ee`, Swift 검사 조기 종료를 바로잡은 [#28 / PR #30](https://github.com/H1pal/Sidekick/pull/30)은 `4d7a6f4`, 서버 요청 deadline·동시 연결 상한 [#22 / PR #31](https://github.com/H1pal/Sidekick/pull/31)은 `5dafc241`로 병합했다.

루트 `4d7a6f4`에서 Swift 96/96 완료를 확인했다. 후속 #22 head `a19ddbd`는 원격 Swift 6.1.2에서 106/106 고유 테스트(UI 21+Core 39+Bridge 46), parameterized case 100개, 완료 run 1개를 기록했다. 종료 코드 0만으로 통과를 판정하지 않고 발견·완료 집계와 완료 run을 대조한다. 같은 head의 push·PR CI는 각각 3개 GREEN 후 병합됐다. 이 원격 106개 결과를 최신 루트에서 새로 실행한 결과로 표현하지 않는다.

IDEA coordinator [#19 / PR #33](https://github.com/H1pal/Sidekick/pull/33)은 head `b110aa8f9b8300ecbab6c7659c19cc995174bb51`를 CI 6개 통과 후 develop `683a79fa13043592c252e7c8dbf722f04d49707d`로 병합했다. 실제 E2E 기준이 남아 이슈 #19는 [OPEN을 유지](https://github.com/H1pal/Sidekick/issues/19#issuecomment-6471061372)한다. 공식 IU-262.10315.125에서 Kotlin 120개(실패/오류/skip 0)와 Plugin Verifier Compatible을 확인했다. 실제 JUnit 검증 #27은 Pass 후 두 번째 Fail 실행 전에 fixture SDK/VirtualFile 오류로 중단됐고, Zero의 이전 RED도 미해결이다. 이후 공개 VFS refresh API·명시적 NO_LOCK 보완은 compile GREEN과 handoff를 확인했으나 actual Zero·동시 실행·정확 탭은 아직 재검증하지 않았다. 여섯 시나리오·동시 실행·정확한 결과 탭 복귀 완료가 아니다.

저장·앱 설정 #29는 복구한 소스로 SQLite·세션·TCP 경계 후속 15개와 Core 2개가 통과했다. 선택 복원의 `lastState != nil` 좁은 수정 뒤 preference 5개·신규 panel 2개도 통과했지만, 같은 14개 filter에서는 기존 포커스 테스트의 assertion 두 개가 실패했다. 미동결·미병합이며 #28 async host가 없는 옛 base에 최신 develop을 일반 merge한 뒤 재검증할 예정이다. 전체 저장·복구·앱 통합 완료로 표시하지 않는다. 10월 28일 사라진 worktree는 Git registry/objects와 성공한 쓰기 결과의 제한된 AST 해석으로 복구했다. 복원한 #29 18개·#27 7개 파일의 backup SHA를 대조했고 과거 명령을 통째로 재실행하지 않았다.

설치된 일상용 IDEA는 IU-263.7307.44로 바뀌었지만 공식 검증 대상은 IU-262.10315.125를 유지한다. 263의 정식 지원은 확정하지 않았다. F-01~09 전 범위, 결과 명령·링크 CRUD·reset/recovery·최종 자산/상태 애니메이션·48/64/80pt·접근성·최소 OS 실기·성능/2시간 사용·Developer ID/공증·실제 배포가 남아 있다. M0와 MVP 전체는 진행 중이다. [연속 실행 계획](tasks/continuous-plan.md)과 [실행 기록](tasks/execution-log.md)에서 근거와 남은 검증을 추적한다.

## 핵심 경험

1. IntelliJ IDEA에서 연결할 프로젝트를 선택한다.
2. 로컬 JUnit 테스트를 실행하면 작은 캐릭터가 실행 상태를 표시한다.
3. 다른 앱을 사용하는 동안에도 테스트 종료 결과를 배지로 확인한다.
4. 결과를 클릭하면 해당 프로젝트의 정확한 실행 결과로 돌아간다.
5. 프로젝트 선반에서 문서와 로컬 개발 서버의 바로가기를 연다.

## 첫 MVP

- 기본 캐릭터 1개와 대기·실행·성공·실패 표현
- 취소·결과 미확정·연결 끊김을 구분하는 설명과 배지
- IDEA 자체 JUnit 실행 경로 1개와 실행별 결과 화면 복귀
- 프로젝트별 이벤트 구분 및 표시 프로젝트 선택
- 프로젝트별 HTTP/HTTPS 바로가기 최대 10개
- 위치·크기·숨기기·동작 줄이기와 로컬 설정 저장
- 연결 해제와 로컬 데이터 초기화

시작 시 실행은 P1 후속 개선이다. AI 대화, 임의 명령 실행, 클라우드 동기화, 공개 마켓, 원격 개발 및 Gradle 위임 실행은 첫 MVP 범위에 포함하지 않는다.

## 설계 기준

기존 명세는 macOS 앱, IntelliJ 플러그인, 인증된 로컬 통신으로 구성한다. 외형·연동·동작의 책임을 분리하며, 지원 버전과 세부 라이브러리는 기술 검증 후 확정한다.

사용자가 클릭하기 전에는 편집 포커스를 빼앗지 않는다. 취소·결과 누락을 성공으로 표시하지 않고, 프로젝트와 실행을 혼동하지 않는다. 코드·환경변수·전체 경로·원문 콘솔 로그는 수집하지 않는다.

## 문서

기획과 명세의 기준은 [Notion 프로젝트 문서 허브](https://app.notion.com/p/3fd925cab09c818180b8ebe4d8557495)다. 문서는 2026-10-19 FaFREa 계정의 SideKick 워크스페이스로 이전했다. 이 README는 v0.1의 요약이며 자동 동기화되지 않는다.

| 문서 | 내용 |
| --- | --- |
| [프로젝트 기획서](https://app.notion.com/p/3fd925cab09c81dc9497d934e405e416) | 사용자, MVP, 제품 가설 |
| [기능 명세서](https://app.notion.com/p/3fd925cab09c815ebca6ef6e433d5896) | F-01~10, 예외, 수용 기준 |
| [UX 명세](https://app.notion.com/p/3fd925cab09c812fa85fc867279a7276) | 화면, 인터랙션, 접근성 |
| [아키텍처·데이터·보안](https://app.notion.com/p/3fd925cab09c812095bbe5bf6b56315f) | 구성, 저장, 연결 수명주기 |
| [API·이벤트 계약](https://app.notion.com/p/3fd925cab09c81f880f5d6cc4ad750e2) | 로컬 통신, 이벤트, 명령 |
| [테스트·수용 기준](https://app.notion.com/p/3fd925cab09c8197a887d0995eb679db) | 기능 검증, 성능, 출시 조건 |
| [개발·배포 계획](https://app.notion.com/p/3fd925cab09c8124a33ed2ff2432382d) | M0~M3, 개발 의존성, 배포 |
| [결정·리스크·참고 자료](https://app.notion.com/p/3fd925cab09c81659da6ca4cbdd37908) | ADR, 미확정 사항, 참고 사례 |

마지막 Notion 연결 확인은 2026-10-24이며 승인된 SideKick 워크스페이스와 달라 외부 문서를 수정하지 않았다. 2026-10-28에는 다시 조회하거나 외부 쓰기를 하지 않았다. 최신 Notion을 열람·동기화했다고 주장하지 않으며, 로드맵·진행 상태는 로컬 문서에 반영한다. Notion 대조·갱신은 올바른 워크스페이스 연결 후 수행한다.

- [전체 로드맵](docs/roadmap.md) · [개발 준비 점검](docs/readiness.md)
- [M0 기술 검증 계획](docs/m0-plan.md) · [구현 계획](tasks/plan.md) · [작업 목록](tasks/todo.md)
- [연속 실행 계획](tasks/continuous-plan.md) · [실행 기록·질문](tasks/execution-log.md) · [과거 내보내기 기준](docs/reference/baseline.md)
- [첫 패널 검증 결과와 수동 체크리스트](docs/verification/m0-panel.md)
- [개발 에이전트 지침](AGENTS.md) · [Issue·PR·병합 및 배포 절차](docs/git-workflow.md)

## 로컬 실행

Xcode와 Command Line Tools가 있는 macOS의 로그인된 데스크톱 세션에서 실행한다. AppKit 테스트는 실제 창을 잠깐 표시하므로 GUI 세션이 필요하다.

```sh
cd /Users/gmlvkf282/Desktop/Sidekick
./scripts/check.sh
./scripts/package-dev.sh
open -g "build/Sidekick Dev.app"
```

화면 오른쪽 아래의 발바닥은 임시 외형이다. 메뉴 막대의 발바닥에서 동반자 숨기기·보이기, 기본 위치로 복구, Sidekick 종료를 선택할 수 있다. 앱은 병합된 #18의 브리지와 연결 관리·프로젝트 상태 표시를 제공한다. #19 coordinator 구현은 병합됐지만 실제 E2E 이슈는 OPEN이며 위치·숨김 등 영구 설정은 #29에서 검증 중이다. 실제 JUnit 연결 완료로 해석하지 않는다.

패키지는 로컬 개발용 ad-hoc 서명이며 공개 배포용 공증을 받지 않았다. 빌드 결과는 `apps/macos/.build`와 `build/`에 생성한다. 필요하면 `SIDEKICK_BUILD_PATH`로 Swift 빌드 경로를 지정할 수 있다.
