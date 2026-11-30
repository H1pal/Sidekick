# Sidekick 개발 재개 주간 계획

## 2026-11-30 / 지연 #27 우선과 실행 ID 조사 (#45)

W2/#27의 **2026-11-27 마감은 미달**이다. 이번 주 핵심 결과는 지연된 #27 실제 JUnit 경로이며 재목표 마감은 **2026-12-04 금요일 23:59 KST**다. 원래 W3/#29는 보류·지연 위험으로 두고 후속 일정은 재계획이 필요하다. 아래 역사적 주간표를 일괄 순연하지 않는다. 수용 기준은 Zero 종료 근거 포함 6개 상태 일치·두 프로젝트 각 3개 혼합 0건·exact/closed/reused 최종 assertion PASS로 유지한다.

Sol 조사에서 기본 fallback build의 ID 0·실행 시 부여/재할당·재사용 descriptor의 새 ID/이전 handler 공존을 확인했다. 다음 단위는 #27 dirty 7개 보존 → 최신 develop/#37 통합 → `JUnitJourneyIntegrationTest.kt`·`IdeRemotes.kt`에서 실제 실행 후 ID+fresh handler+현재 descriptor membership/root ID 일치를 검증하는 harness 수정이다. positive exact는 다음 실행 전에 수행하고 closed/reused의 실제 제거·재사용·옛 key 거절·nonnull 선택 불변을 유지한다. callback Driver 전달·원격 동일성·공식 source/지원 계약은 미검증이라 후보를 구현 확정으로 쓰지 않는다. 부모 모델 조건 미확인으로 이번은 fallback 준비이며 제품 구현·새 제품 검사 0회, Astra 제품 코드 리뷰 미실행이다. actual Zero `UNKNOWN`·W1 승인·#27/#37 미완료와 [기존 Draft PR #46](https://github.com/H1pal/Sidekick/pull/46)·#45 재사용 근거는 [실행 기록 반복 14](execution-log.md)를 따른다. 아래는 당시 snapshot으로 보존한다.

## 2026-11-23 / W2 준비 상태 (#45)

W2 목표는 **2026-11-27 금요일 23:59 KST**의 #27 실제 JUnit 경로이며 미완료다. W1은 정식 `Approve` 증거 미확보로 미완료이고 #27/#37은 OPEN이다. 이번 GPT-6.1 Sol 작업은 읽기 전용 준비이며 제품 구현·새 제품 검사 0회, Astra 코드 리뷰 미실행이다. 부모 세션을 GPT-6.1 Sol로 지정·전환할 도구가 없어 모델 조건 충족을 보장할 수 없으므로 명시된 fallback에 따라 준비만 진행했다. Sol/Astra 하위 모델의 사용 가능 여부와 구분한다.

다음 순서는 #27 dirty 7개 보존 → #37 수정이 없는 base `3998684`에 최신 develop 의존성 통합 → harness의 `JUnitJourneyIntegrationTest.kt`·`IdeRemotes.kt` 두 파일에서 이름 조회를 실행별 ID/handler 식별로 바꾸고 positive exact 검사를 다음 실행 전에 수행하는 단위다. IU-262 바이너리의 일부 builder/ID 메서드 서명은 확인했으나 ID 부여·재할당 lifecycle과 API annotation은 미확인이다. 실행 전 ID 안정성을 보장할 수 없어 구현 전 source/lifecycle 검증이 필요하다. actual Zero는 별도 종료 신호 설계·sandbox EP 주입·실행별 상관 신호 실험이 필요하며 `UNKNOWN`을 유지한다.

6개 기대 상태 일치·두 프로젝트 각 3개 결과 혼합 0건·exact/closed/reused 최종 assertion PASS 기준과 주간 날짜는 유지한다. W1 승인·Zero 종료 근거·실제 E2E가 남아 마감 위험이 있다. 수용 기준을 낮추거나 일정을 자동 순연하지 않는다. [실행 기록 반복 13](execution-log.md)의 원격 상태·보존 근거를 따르며 아래 11월 16일 상태와 이전 기록은 당시 snapshot으로 보존한다.

기준일: 2026-11-14 · 상태 확인: 2026-11-16 · 계획 이슈: [#40](https://github.com/H1pal/Sidekick/issues/40) · 사용자 선택: **주 1개 핵심 작업**

매주 금요일 **23:59 KST**에 검증 가능한 결과 1개를 마감한다. 첫 주는 11월 14~20일이다. 아래 날짜는 작업 목표이며 출시일 확약이 아니다. 휴일 주간도 같은 기준으로 두되 주간 점검에서 조정한다. 현재 실행 순서는 이 절을 따르고, 기존 패널 계획 원문은 아래에 보존한다. 제품 범위와 출시 게이트는 [로드맵](../docs/roadmap.md), 전체 백로그는 [작업 목록](todo.md), 증거는 [실행 기록](execution-log.md)을 따른다.

## 재개 기준과 의존성

- 재개 전 루트는 `develop d3f89e8` clean이다. 기존 #27·#29·#37의 미커밋 소스 총 30개는 Git 담당이 `.sidekick-backups/resume-20261114/manifest.json`에 백업·SHA 대조했으며, 새 계획 때문에 초기화하거나 덮어쓰지 않는다.
- #37의 기존 공개 API 기반 수정 2개 파일은 과거 checkpoint의 131 tests/실패·오류·skip 0·IU-262.10315.125 Compatible 결과와 SHA가 일치한다. W1은 이를 재검증·리뷰·통합하는 작업이다. 과거 결과를 새 검사로 바꾸어 쓰지 않는다.
- actual Zero의 `UNKNOWN` 관측은 미해결이다. W1에서 `NO_TESTS` 해결이나 #37 전체 완료를 약속하지 않는다. W2에서 명확한 종료 증거와 실제 시나리오를 검증하며, 증거 없는 종료를 성공으로 처리하지 않는다.
- #29 저장 기반은 M0의 통합 검증을 위해 선행한다. **CHECK-M0는 W7의 앱→정확한 결과 명령/E2E와 기존 수동·재연결·지원 조합 기준까지 모두 통과한 뒤에만** 완료한다. 선행 구현으로 M0/M1을 완료 처리하지 않는다.

## 주간 마감

| 주 | 마감 (금요일 KST) | 핵심 결과 | 수용 기준 | 검증·증거 | 의존성 |
| --- | --- | --- | --- | --- | --- |
| W1 | 2026-11-20 | #37 기존 종료 증거 수정 통합 | 무시/중단의 실패 중복 집계를 막고 빈 tree를 완료로 인정하지 않음; Zero 미해결을 분리 | 공식 262 단위검사·빌드·Verifier, 독립 리뷰·CI·develop 통합 기록 | 기존 수정·백업 |
| W2 | 2026-11-27 | #27 실제 IDEA JUnit 경로 | Zero의 종료 근거 포함 6개 모두 기대 상태 일치; 두 프로젝트 각 3개 결과 혼합 0건; exact/closed/reused 최종 assertion PASS | 별도 IDE 샌드박스의 integrationTest·관측값·최종 assertion PASS·정상 종료 기록 | W1, #37 Zero 후속 |
| W3 | 2026-12-04 | #29 저장·설정 재시작 복구 | SQLite 원자성·손상 거절·복구 유지; 설정 복원과 기존 포커스 실패 해결 | 전체 `check.sh`·개발 패키지, 실제 재시작·포커스 검사 | W1, 기존 #29 |
| W4 | 2026-12-11 | DEV-01c 실제 패널 사용 | 메뉴·드래그·전체 화면·물리 모니터 제거·VoiceOver를 실제 확인 | [수동 체크리스트](../docs/verification/m0-panel.md)에 환경·관측·미실행 구분 | 실제 GUI·장비; 독립 선행 가능 |
| W5 | 2026-12-18 | DEV-03/#19 앱·IDE 재연결 | 토큰 폐기·앱/IDE 재시작·재동기화에서 상태와 프로젝트 구분 보존 | 실제 양쪽 앱 연결·폐기/재시작 기록, 회귀 검사 | W2~3 |
| W6 | 2026-12-25 | DEV-05 결과 명령 계약·API | 프로젝트/실행 소유권·TTL·중복 처리와 만료/없는 대상의 명시적 실패 | 공통 fixture·양쪽 계약·API 경계 검사 | W3·W5 |
| W7 | 2027-01-01 | DEV-05 앱 클릭→정확한 IDEA 결과 | 다른 프로젝트/실행 열기 0건; 닫힘·재사용 대상도 정해진 결과로 처리 | 실제 앱 클릭 E2E·두 프로젝트/동시 실행; W2~5 기준까지 확인 후 CHECK-M0 | W2·W4~6 |
| W8 | 2027-01-08 | DEV-06 상태 표현·결과 카드 | 기본 캐릭터 1개의 4표현과 취소·미확정·연결 끊김 배지 구분 | 상태별 UI·실제 JUnit 흐름·포커스 검사, CHECK-M1 | W7, Q-03 자산 결정 |
| W9 | 2027-01-15 | DEV-07 프로젝트 선반 | HTTP/HTTPS 링크 최대 10개 CRUD·재시작 보존; 자격 증명 URL·임의 스킴 거절 | 경계·저장 검사, 실제 링크 열기 | W3 |
| W10 | 2027-01-22 | DEV-07 연결 해제·전체 초기화 | 토큰/연결 폐기와 로컬 데이터 초기화; 중단·실패 시 데이터 경계 보존 | 저장·인증 회귀, 초기화 후 재시작/재연결 | W3·W5·W9 |
| W11 | 2027-01-29 | DEV-08 크기·접근성 | 48/64/80pt·키보드·VoiceOver·동작 줄이기·화면 복구 확인 | 실제 GUI/접근성 검사와 자동 배치 회귀 | W4·W8 |
| W12 | 2027-02-05 | DEV-09 매일 사용 가능한 안정성 | p95 ≤500ms·대기 10분 CPU ≤1%/메모리 ≤150MB; 2시간·최소 OS·동시 실행 기준 통과 | 환경·표본·측정 방법·결함 기록, CHECK-M2 | W7~11, 최소 OS 장비 |
| W13 | 2027-02-12 | DEV-10 릴리스 후보 준비 | 재현 가능한 앱/플러그인 패키지·호환표·설치/개인정보/라이선스·롤백 문서 | CI·패키지/문서 검사·이전 정상 패키지 보존 | W12, 공개용 이름/ID·게시 위치 결정 |
| W14 | 2027-02-19 | DEV-11 정식 설치 검증 | Developer ID·공증/staple·Gatekeeper·깨끗한 환경 설치/연결/제거 | 서명/공증 결과·앱 설치·플러그인 ZIP/Verifier | W13, Q-02 |
| W15 | 2027-02-26 | DEV-12 파일럿 | 개인 사용과 동의한 소규모 사용자 검증; 출시 차단 결함 해결 | 파일럿 시나리오·결함/재검증 기록 | W14 |
| W16 | 2027-03-05 | 조건부 실제 배포 | 모든 출시 게이트 통과 시 승인된 위치에 게시; 다운로드·설치·롤백 확인 | 실제 URL·태그·commit·체크섬·설치 증거, CHECK-RELEASE | W15와 모든 출시 기준 |

## 실행·검증 단위와 담당

부모가 주간 목표를 배정하고 `dev_worker`가 코드·테스트, `docs_worker`가 확인된 상태·증거, `git_manager`가 이슈·브랜치·PR·CI·독립 리뷰·통합을 담당한다. 같은 파일은 한 명만 수정하며 공유 체크아웃 쓰기 중 Git 상태를 변경하지 않는다.

주간표는 납품 결과이며 거대한 단일 PR의 범위가 아니다. 착수할 때 호출자·테스트·fixture·설정을 추적하고 실제 수정 파일 3~5개 이내의 검증 가능한 단위로 좁힌다. 특히 #29는 저장 계층→세션 연결→앱 설정, W6~7은 계약→서버→플러그인→UI 순서로 나누며 각 단위마다 검사·리뷰한다. 이미 있는 동작은 재사용하고 새 의존성·기능을 선행 추가하지 않는다.

Swift 변경은 `./scripts/check.sh`, 개발 패키지는 `./scripts/package-dev.sh`를 사용한다. 플러그인은 Java 25에서 `./scripts/check-plugin.sh -PideaPath= verifyPlugin`으로 공식 SDK를 검사한다. W2의 `integrationTest`는 #27 전용 Gradle task이며 보통 단위검사와 분리한다. AppKit 자동 검사는 로그인한 GUI 세션에서 수행하고 물리 모니터·VoiceOver·최소 OS·성능 실측을 대신하지 않는다. 모든 통합은 CI 통과·독립 리뷰·독립 계정의 정식 `Approve`가 필요하며 `main` 출시는 별도 게이트를 유지한다. 정식 승인이 없으면 CI와 에이전트 독립 리뷰를 마쳐도 Draft PR로 대기하고 병합하지 않는다.

## W1 현재 작업

W1 제품 범위는 #37의 `JUnitObserver.kt`와 `SMResultSummaryTest.kt` 두 개다. 기존 수정은 아래 코드 PR로 병합됐으며 API/계약·UI·저장 범위는 포함하지 않는다.

- [x] 기존 source SHA·backup과 불변 조건 확인, 공식 IU-262.10315.125 단위검사·빌드·Verifier 새 실행 — focused 12·전체 131개, 실패/오류/skip 0·Compatible
- [x] 검사 XML의 총수/실패/오류/skip과 Verifier 결과·검사한 source SHA 기록 — [새 검사 근거](execution-log.md)의 반복 11 후속
- [x] #41/#42 최신 push·PR CI 각 3 SUCCESS와 11월 14일 develop 병합 확인 — 오늘 새 병합이 아님
- [x] 11월 16일 Astra 병합 후 독립 코드 리뷰·actual Zero 후속 인계 — 필수 수정 0건, 기존 검사 재사용이며 정식 승인 대체 아님
- [ ] 독립 계정의 정식 `Approve` 증거 확보·W1 게이트 완료 판정 — 현재 미확보, 병합 사실과 구분

문서 [PR #41](https://github.com/H1pal/Sidekick/pull/41)은 head `9849450` → merge `4ad0ed4`, 코드 [PR #42](https://github.com/H1pal/Sidekick/pull/42)는 head `f4eec3b` → merge `54c3cba`로 11월 14일 병합됐다. 11월 16일 조회한 두 `reviews` 배열은 비어 있어 정식 `Approve` 증거를 확보하지 못했다. 과거 승인 부재를 단정하거나 오늘 Astra 리뷰를 소급 승인으로 쓰지 않는다. #37은 [OPEN으로 정정](https://github.com/H1pal/Sidekick/issues/37#issuecomment-6906391886)했으며 W1 게이트·actual Zero·#37 전체는 미완료다. #41의 지원 Xcode 원격 검사와 로컬 CLT 컴파일 실패는 기존 결과이며 오늘 재실행하지 않았다.

Sol의 11월 16일 후속 조사는 공식 262 runner의 child 실행에서 Zero 시작·종료 callback과 Missing의 `halt(0)` 뒤 종료 callback 부재를 확인했다. 안전한 실행별 child→IDE 상관 신호·실제 sandbox EP 주입은 미검증이므로 제품 `NO_TESTS` 판정을 변경하지 않는다. 정확 탭 후속 후보는 `JUnitJourneyIntegrationTest.kt`·`IdeRemotes.kt`의 handler/executionId 식별과 positive assertion 순서 조정이며 아직 구현하지 않았다. 실제 재사용 trace와 closed/reused 거절 assertion·최종 E2E는 계속 필요하다. 조사 근거와 툴체인 한계는 [실행 기록](execution-log.md)의 반복 12를 따른다.

W1 게이트가 미완료인 동안에도 W2 실제 IDE 검증을 위한 독립 조사는 진행할 수 있다. 미래 날짜까지 작업을 멈춘다는 뜻은 아니다. 매주 화요일에는 차단 요인과 범위를 점검하고 금요일에는 수용 기준·새 증거·남은 결함을 확인한다. 미완료는 체크를 유지하고 이유·다음 조치·새 목표일을 기록한 뒤 의존 주차를 순연한다. W2의 완료는 6개 기대 상태 일치·결과 혼합 0건·최종 assertion PASS로 판정한다. Zero 종료 근거가 미해결이면 W2/#27도 미완료로 유지하고 지원 범위/API 제약을 검토해 마감을 조정한다.

## 외부 준비와 위험

| 준비 | 권장 해소 기한 | 차단되는 작업 |
| --- | --- | --- |
| 독립 GitHub 계정 리뷰어·정식 `Approve` 확보 | 2026-11-20 권장 | W1 게이트의 승인 증거 미확보; 11월 16일 조회한 협업자/인증은 H1pal뿐. 새 PR은 CI·에이전트 리뷰 후에도 정식 승인 전 Draft·미병합 |
| 로컬 Xcode/지원 툴체인 복구 | 2026-11-20 권장 | #29·향후 Swift 전체/GUI 검사·개발 패키지; 현재 CLT 6.4 매크로 컴파일 실패를 원격 CI와 구분 |
| 물리 모니터·최소 OS 검증 장비 확보 | 2026-12-04 | W4 수동 검증·W12 최소 OS; 없는 조합을 지원 완료로 쓰지 않음 |
| Q-03 기본 캐릭터 자산/이용 조건 결정 | 2026-12-25 | W8 최종 표현; 현재 발바닥은 임시 외형 |
| 공개 제품명·번들/플러그인 ID·게시 위치 결정 | 2027-02-05 | W13~16; 가칭 Sidekick·PRIVATE·기존 MIT 유지 |
| Q-02 Developer ID·공증 계정/인증서 준비 | 2027-02-05 | W14 정식 배포 검사; 개발용 ad-hoc 패키지와 구분 |
| Q-04 올바른 SideKick Notion 연결 확인 | 2026-11-20 권장 | DOC-01 대조·동기화; 로컬 개발은 계속 가능 |

Q-02/03/04는 기존 답변 대기 질문이며 중복 질문하거나 응답을 추정하지 않는다. 위 기한은 준비 점검용이다. 외부 계정·자산·장비가 준비되지 않으면 해당 결과와 후속 주차를 대기로 두고 독립 작업을 진행한다. 로그인 실행·자동 업데이트·Marketplace 제출은 이번 기본 일정에 추가하지 않는다.

---

# Sidekick M0 Panel Implementation Plan

상태: 2026-10-21 · Task 1과 Task 2의 구현·자동 검증 완료. 수동 검증은 [검증 기록](../docs/verification/m0-panel.md)에 남긴다.

**Goal:** 다른 앱의 입력 포커스를 유지하는 작은 macOS 패널과 메뉴 복구 동작을 검증한다.

**Architecture:** SwiftPM 실행 파일이 AppKit 수명주기와 메뉴·NSPanel을 관리한다. SwiftUI는 정적인 임시 외형만 표시한다. CoreGraphics 기반 위치 계산을 별도 라이브러리로 두고 Swift Testing으로 검증한다.

**Tech Stack:** Swift 6 / SwiftPM / AppKit / SwiftUI / Swift Testing. 외부 패키지 없음.

**Spec:** `docs/m0-plan.md`, `docs/roadmap.md`, Notion F-01/F-08. 최신 Notion 연결이 불가능하므로 2026-10-19 내보내기와 기존 로컬 계획을 기준으로 한다.

## Global Constraints

- 패널의 기본 크기 64pt. macOS 14+를 컴파일 하한 후보로 삼되 실제 하위 OS 검증은 별도다.
- 클릭 전 포커스 탈취 금지. `makeKeyAndOrderFront`나 앱 강제 활성화를 사용하지 않는다.
- IDEA 미연결을 성공·실행 중으로 표시하지 않는다.
- 코드·환경변수·원문 로그·토큰 수집 금지. 이번 구현에 네트워크·자격 증명 저장을 추가하지 않는다.
- 작업은 `/Users/gmlvkf282/Desktop/Sidekick` 안에서 수행한다. 상위 홈 Git 저장소를 변경하지 않는다.

## Review Focus

1. 화면 원점이 음수인 보조 모니터에서도 패널이 화면 안으로 복구되어야 한다.
2. 화면보다 큰 패널·너무 큰 여백에서도 유효한 화면 안 사각형을 반환해야 한다.
3. 표시·숨김·복구가 이전 전면 앱을 변경하지 않아야 한다.
4. 모니터가 제거되면 남은 화면으로 복구되어야 한다. 자동 테스트와 실제 연결 해제 테스트를 구분한다.
5. 메뉴 동작과 런타임 검증이 종료를 방해하거나 반복 애니메이션을 남기지 않아야 한다.

## Task 1: 위치 복구 계산과 회귀 테스트

**Files:** `apps/macos/Package.swift`, `apps/macos/Sources/SidekickCore/PanelPlacement.swift`, `apps/macos/Tests/SidekickCoreTests/PanelPlacementTests.swift`

**Interfaces:** `PanelPlacement.defaultFrame(in:size:inset:) -> CGRect`, `PanelPlacement.constrainedFrame(_:to:inset:) -> CGRect`. CoreGraphics CGRect를 입력·출력으로 사용한다.

- [x] 기본 배치·음수 원점·화면 밖 복구·오버사이즈·좁은 화면을 검증하는 테스트 작성
- [x] 구현 전 테스트 실패 확인
- [x] 위치 계산을 구현하고 전체 테스트 통과
- [x] `swift build --package-path apps/macos` 통과

## Task 2: 비활성 패널과 메뉴 바

**Files:** `apps/macos/Sources/SidekickApp/main.swift`, `apps/macos/Sources/SidekickUI/CompanionPanel.swift`, `apps/macos/Tests/SidekickUITests/CompanionPanelTests.swift`, `apps/macos/Support/Info.plist`, `scripts/check.sh`, `scripts/package-dev.sh`, README의 실행 안내

**Interfaces:** 앱 시작 시 패널 표시. 메뉴에서 표시·숨김·복구·종료. 화면 변경 이벤트에서 Task 1의 위치 계산 사용.

- [x] AppKit 런타임 검증에서 창 미생성·포커스 탈취·복구 실패를 탐지하도록 검사 구성
- [x] 비활성 NSPanel과 정적 SwiftUI 외형, 메뉴 구현
- [x] 숨김 후 다시 표시·화면 밖 이동 후 복구·전면 앱 유지 런타임 검사
- [x] 빌드·자동 테스트·포맷 검사 수행
- [x] 드래그·전체 화면·실제 모니터 제거·VoiceOver 수동 체크리스트 기록
- [ ] 실제 메뉴 클릭·드래그·전체 화면·모니터 제거·VoiceOver 수동 검증 수행

## 구현 결정

- 위치 계산은 CoreGraphics를 명시적으로 import한다. 현재 Swift SDK에서 Foundation만 사용하면 CGRect 편의 생성자 테스트가 컴파일되지 않았다.
- NSPanel은 `SidekickUI` 라이브러리에 두어 실제 창 동작을 테스트한다. 실행 파일은 AppDelegate와 메뉴 수명주기를 관리한다.
- 수동 하드웨어·접근성 검증은 자동 테스트와 구분한다. 수행되지 않은 항목을 통과로 추정하지 않는다.

## Checkpoint: DEV-01

앱 실행 증거와 자동 테스트는 각각 기록한다. 수동 검증이 남으면 DEV-01 전체를 완료로 표시하지 않는다. 검증된 코드와 계획은 별도 논리 단위로 커밋한다.

## 다음 작업

DEV-02는 IDE 샌드박스의 JUnit 관찰·결과 복귀, DEV-03은 인증된 loopback 연결이다. 두 작업은 [작업 목록](todo.md)과 M0 결과를 바탕으로 각각 별도 구현 계획으로 좁힌다. 이번 계획에 플러그인이나 서버 코드를 선행 구현하지 않는다.
