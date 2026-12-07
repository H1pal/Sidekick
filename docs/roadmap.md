# Sidekick 기획부터 배포까지의 로드맵

## 2026-11-14 주간 실행 계획

현재 작업 마감은 [주간 계획](../tasks/plan.md)을 따른다. 사용자 선택은 주 1개 핵심 작업이며 첫 마감은 2026-11-20 23:59 KST다. 16주 목표를 두되 고정 출시일은 약속하지 않는다. 기존 범위·게이트는 유지하며 CHECK-M0는 실제 앱→정확한 결과 E2E와 수동·재연결·지원 환경 기준을 모두 만족한 뒤 판정한다. 아래 날짜별 구현/검사 snapshot은 과거 기록이다.

기준일: 2026-10-21 · 상태 갱신: 2026-10-29 · 제품 가칭: Sidekick · 개발 위치: `/Users/gmlvkf282/Desktop/Sidekick`

## 목표와 범위

Mac에서 다른 작업을 하는 동안 IDEA의 테스트 상태를 확인하고, 사용자가 클릭하면 정확한 프로젝트·실행 결과로 돌아간다. 캐릭터 1개와 프로젝트별 바로가기 선반을 첫 제품으로 만든다.

기획 기준은 [Notion 문서 허브](https://app.notion.com/p/3fd925cab09c818180b8ebe4d8557495)의 v0.1이다. 이번 점검에서는 Notion 연결이 이전 계정에 남아 있어 최신 페이지를 읽지 못했다. 2026-10-19에 검증한 내보내기 파일과 기존 README·M0 계획을 사용했다. 이후 변경된 Notion 내용이 있다면 구현 전 차이를 반영한다. 로드맵은 저장소에서 관리하며 Notion에 자동 동기화되지 않는다.

## 준비 상태와 진행 판단

제품 목적, MVP, F-01~10, API 초안, T-01~10, 성능 목표, 배포 방향은 문서화되어 있다. 64pt 패널의 구현·자동 테스트와 개발용 패키지 실행까지 확인했다. IDEA 관찰기·공통 계약·상태 기반, 인증된 세션 API와 IDEA HTTP 클라이언트의 자동 검사·독립 리뷰·develop 병합까지 확인했다. 앱 연결·상태 표시(#18/PR #26), 검사 완료 판정(#28/PR #30), 서버 deadline/cap(#22/PR #31)은 병합됐다. IDEA coordinator(#19/PR #33)는 develop `683a79f`에 병합됐지만 실제 E2E 기준 때문에 이슈 #19는 OPEN이며 #27 실제 JUnit·#29 저장/설정은 부분 검증 중이다. 실제 JUnit GUI 6개·결과 복귀와 최종 지원 범위 검증은 남아 있다. Swift·Xcode·IDEA·JDK가 있어 M0 개발을 시작했다. 정식 배포까지의 모든 준비가 끝났다는 의미는 아니다.

추가한 준비 항목은 전용 Git 저장소, 도구 버전 기록, 단계별 완료 기준, 실행 가능한 작업 목록, 로컬 실행·검증 방법이다. 상세 근거는 [개발 준비 점검](readiness.md), 기존 패널 작업은 [M0 패널 계획](../tasks/plan.md), 이후 반복은 [연속 실행 계획](../tasks/continuous-plan.md), 실제 상태와 증거는 [작업 목록](../tasks/todo.md)·[실행 기록](../tasks/execution-log.md)을 따른다.

## 단계별 로드맵

| 단계 | 결과물과 구현 순서 | 다음 단계로 넘어가는 조건 |
| --- | --- | --- |
| 기획 정리 | 대상 사용자·핵심 흐름·MVP·제외 범위·기능/API/UX/QA 명세 | 상태 오인·포커스 탈취·다른 결과 열기를 금지하고 요구사항 ID로 추적 |
| 개발 준비 | 전용 저장소, 환경 기록, 프로젝트 구성, 실행·테스트 명령 | 앱을 빌드하고 자동 테스트를 실행할 수 있음 |
| M0 기술 검증 | DEV-01 패널 → DEV-02 IDEA JUnit 감지·결과 복귀 → DEV-03 인증된 로컬 연결 | 포커스 유지, 6개 테스트 시나리오, 토큰 폐기·재시작 복구를 실제로 검증 |
| M1 핵심 흐름 | DEV-04 공통 계약·상태·저장 → DEV-05 IDEA 연결 → DEV-06 캐릭터·결과 카드 | 실제 JUnit 실행 → 앱 상태 반영 → 정확한 결과 탭 열기 E2E 통과 |
| M2 사용성·안정화 | DEV-07 선반·데이터 관리 → DEV-08 접근성·화면 복구 → DEV-09 성능·장시간 사용 | P0 수용 기준·동시 실행·재연결·성능·2시간 연속 사용 검증 |
| M3 배포·운영 | DEV-10 설치·지원표·CI·패키지 → DEV-11 서명·공증·설치 검증 → DEV-12 파일럿·공개 | 깨끗한 환경에서 설치·연결·제거 통과, 출시 결함 해결, 게시 계정·권한 확보 |

고정 납기는 정하지 않는다. M0 결과에 따라 범위와 작업량을 다시 산정한다. M0에서 핵심 API가 동작하지 않으면 확장 개발보다 지원 범위·계약 수정을 먼저 한다.

## M0: 먼저 증명할 세 가지

1. **DEV-01 / F-01,F-08:** 64pt 소형 패널을 표시하고 메뉴에서 숨김·표시·기본 위치 복구를 수행한다. 다른 앱의 입력 포커스를 빼앗지 않아야 한다. 위치 계산을 자동 테스트하고 창 동작은 실제 실행으로 확인한다. 드래그·전체 화면·모니터 연결 해제는 수동 검증 항목이다.
2. **DEV-02 / F-04,F-06:** IDEA 자체 JUnit 실행기로 시작·통과·실패·취소·0개 테스트·결과 미확정을 재현한다. `project_id`·`session_id`·`run_id`를 구분하고 요청한 실행 탭으로만 복귀한다. IDE 샌드박스에서 개발하며 일상 작업용 IDE에 자동 설치하지 않는다.
3. **DEV-03 / F-02:** loopback 전용 서버, 연결별 토큰, Keychain/PasswordSafe 저장, 인증 실패·폐기·재시작 재연결을 검증한다. HTTP 서버 라이브러리는 이 단계에서 비교·고정하고 자체 HTTP 파서는 만들지 않는다. FlyingFox 0.27.1은 실제 TCP 검사에서 탈락했다. [SwiftNIO 2.104.0](adr/001-local-http-server.md)을 사용한 브리지 첫 단위는 PR #11로 병합했고 로컬·원격 Swift 6.1.2에서 총 53개 테스트를 통과했다. 이는 첫 단위의 Keychain·인증·discovery·health 검증 결과다. 세션 API와 PasswordSafe·HTTP 클라이언트는 아래 후속 PR로 병합했고 앱/IDE 실제 통합은 진행 중이다.

현재 DEV-02 관찰기는 PR #7, 선행 계약·상태 기반은 PR #5, 브리지 첫 단위는 PR #11, Gregorian 수정과 Kotlin wire 계약은 PR #17/#13으로 develop에 병합됐다. 후속 [#14 세션·이벤트 API / PR #21](https://github.com/H1pal/Sidekick/pull/21)은 `d2a1360`, [#15 클라이언트 / PR #23](https://github.com/H1pal/Sidekick/pull/23)은 `db74784`로 병합됐다. 실제 루트의 Swift 74개·Kotlin 84개, 빌드·개발용 패키지·strict codesign과 clean 상태를 확인했다. 이전 Swift 74개·Kotlin 84개 결과는 당시 이력이다. 현재 앱 연결 #18과 #28/#22는 병합됐고 갱신 snapshot의 루트는 develop `683a79f` clean이며 이 HEAD에서 새 제품 검사를 실행한 것은 아니다. 루트 `4d7a6f4`의 96/96, #22 head `a19ddbd`의 원격 Swift 6.1.2 106/106(UI 21+Core 39+Bridge 46) 완료를 확인했다. #19 PR #33은 공식 IU-262에서 120/0/0/0·Verifier Compatible 후 CI 6개 통과 후 `683a79f`로 병합됐다. 이슈 #19의 실제 E2E 완료는 별도다. #27은 Pass 뒤 SDK/VirtualFile 오류로 다음 실행이 중단됐고 Zero RED가 남아 있다. 후속 VFS refresh 보완은 compile GREEN이나 실제 실행은 재검증 전이다. #29 저장/TCP 15개+Core 2개와 좁은 선택 복원 수정 뒤 preference 5개·신규 panel 2개는 GREEN이다. 같은 14개 filter의 기존 focus assertion 두 개는 실패했으며 옛 base에 #28 async host가 없어 최신 develop 일반 merge 후 재검증 예정이다. 전체 검사 완료가 아니다. SQLite·보존 기간·결과 명령·실제 JUnit E2E가 남아 있어 M0/M1이나 DEV-04 전체를 완료로 표시하지 않는다. [실행 기록](../tasks/execution-log.md)에서 로컬·SDK·CI 검증 범위를 구분한다.

M0 이전의 UI는 개발용 상태 표시기다. IDEA가 연결되지 않은 상태를 성공·실행 중으로 위장하지 않는다. 미니 패널의 성공이 JUnit 연동이나 MVP 완성을 뜻하지 않는다.

## M1: 한 번의 실제 작업 흐름 완성

- **DEV-04 / F-02~05,F-09:** `contracts/openapi.yaml`과 공통 JSON fixture 작성, Swift·Kotlin 계약 테스트, 상태 환원기·SQLite·스냅샷·중복 처리 구현.
- **DEV-05 / F-03~06:** 프로젝트 선택·실행 결과 식별·명령 TTL·중복 명령 처리 구현. 처음부터 두 프로젝트를 사용해 결과 혼합을 검사한다.
- **DEV-06 / F-01,F-05,F-08:** 외형 4개 상태와 실제 작업 상태를 분리한다. 취소·미확정·중단·연결 끊김을 설명 배지로 구분하고 사용자 클릭 시에만 결과를 연다.

계약을 먼저 확정한 뒤 양쪽 프로그램을 구현한다. API major가 다르면 조용히 처리하지 않고 호환성 오류를 표시한다. 새 기능마다 자동 테스트와 해당 실행 경로의 통합 검증을 남긴다.

## M2: 매일 켜둘 수 있는 제품으로 안정화

- **DEV-07 / F-07,F-09:** 프로젝트별 HTTP/HTTPS 링크 최대 10개, CRUD·재시작 복구·보존 기간·전체 초기화. 자격 증명 포함 URL과 임의 명령 스킴을 거절한다.
- **DEV-08 / F-08,F-10:** 48/64/80pt, 위치·숨김·동작 줄이기, 키보드·VoiceOver, 화면 제거 시 복구. 시작 시 실행은 P1이며 포함 여부를 명시한다.
- **DEV-09 / N-01~05:** 실제 기기에서 이벤트 지연 p95 500ms 이하, 대기 10분 평균 CPU 1% 이하·메모리 150MB 이하를 측정한다. 두 프로젝트에서 각 3개 동시 실행의 결과 혼합은 0건이어야 한다. 숨김·대기에서 반복 애니메이션을 중단한다.

이 수치는 목표이며 아직 달성한 값이 아니다. 최소 지원 OS와 설치된 OS를 각각 검증한다. 장비가 없는 조합은 지원 완료로 표시하지 않는다.

## M3: 배포와 운영

1. **DEV-10:** 앱/플러그인/API 버전 호환표, 설치·제거·문제 해결 문서, 코드·자산 라이선스, 개인정보 설명, 릴리스 노트·체크섬과 CI를 준비한다.
2. **DEV-11:** Apple Developer ID 서명·Hardened Runtime·공증·staple·Gatekeeper 검사와 깨끗한 사용자 환경의 설치 검증을 진행한다. 플러그인은 ZIP 설치와 Plugin Verifier를 검증한다.
3. **DEV-12:** 개인 사용 → 동의한 소규모 사용자 → 공개 릴리스 순서로 진행한다. 첫 배포는 앱 DMG/ZIP와 플러그인 ZIP을 제안하며, Marketplace 제출은 게시 계정 준비 후 진행한다. 자동 업데이트는 초기 범위에 넣지 않는다.
4. 문제가 발생하면 이전 정상 패키지·호환표·DB 백업 복구 절차를 제공한다. 비호환 DB의 자동 다운그레이드를 막는다. 원격 로그 업로드는 도입하지 않는다.

## 공개 전 확정해야 할 사항

| 항목 | 결정 시점 | 현재 상태 |
| --- | --- | --- |
| 최소 지원 macOS·IDEA 빌드·Java·Gradle·라이브러리 | M0 종료 | macOS 14+/Apple Silicon은 제안, 최소 OS 실기 미검증. 일상용 IDEA 263과 공식 검증 262를 구분 |
| 캐릭터 최종 디자인·자산 이용 조건 | DEV-06 착수 / 공개 전 | 자작 기본 캐릭터 사용 허용 질문 답변 대기 |
| 제품명·번들 ID·플러그인 ID·코드 라이선스 | DEV-10 전 | Sidekick 이름 질문 답변 대기, 개발용/공개용 ID 구분, 원격의 기존 MIT 라이선스 보존 |
| GitHub 저장소 소유자·공개 범위·게시 위치 | 원격 저장소 연결 전 | 사용자 지정 H1pal/Sidekick, PRIVATE·기본 브랜치 develop, production은 main. MIT 유지·릴리스 게시 검증 대기 |
| Apple 가입·인증서·공증 자격 증명 | DEV-11 전 | Apple Development 1개 확인, Developer ID Application 없음. 배포용 Developer ID·공증 준비 대기 |
| JetBrains 게시자 계정 | Marketplace 제출 전 | 미확인, 로컬 플러그인 개발을 막지 않음 |

## 출시 완료 기준

- 모든 P0의 T-01~09 통과와 증거, P1 포함 여부 명시
- 상태 오인·프로젝트 혼합·잘못된 결과 열기·포커스 탈취 결함 0건
- 공통 fixture·상태/보안/저장 테스트, Plugin Verifier, 실제 E2E 통과
- 목표 환경 성능 측정과 2시간 연속 사용 완료
- 정식 서명·공증 패키지의 다운로드·설치·연결·제거 검증
- 실제 공개 URL·태그·commit·체크섬·롤백 패키지 기록

문서 작성, 구현, 빌드, 테스트, 런타임 검증, 실제 배포는 각각 별도로 기록한다.

## 기술 근거

- [Apple NSPanel](https://developer.apple.com/documentation/appkit/nspanel), [비활성 패널](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel)
- [Apple 공증](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [JetBrains Execution API](https://plugins.jetbrains.com/docs/intellij/execution.html), [테스트 개요](https://plugins.jetbrains.com/docs/intellij/testing-plugins.html)
- [IntelliJ Platform Gradle Plugin](https://plugins.jetbrains.com/docs/intellij/tools-intellij-platform-gradle-plugin.html), [호환성 범위](https://plugins.jetbrains.com/docs/intellij/build-number-ranges.html)
