# 개발 준비 점검

## 2026-11-30 현재 확인 / #27 실행 ID 조사 (#45)

W2/#27의 **11월 27일 마감은 미달**이다. 이번 주는 지연된 #27을 우선해 **2026-12-04 금요일 23:59 KST**를 재목표 마감으로 두며, 원래 W3/#29는 보류·지연 위험으로 기록한다. 아래 역사적 날짜·수용 기준을 보존하며 W1 정식 `Approve`·실제 Zero·#27/#37·M0/MVP는 미완료다.

Sol의 공식 IU-262 바이트코드 조사에서 실행 전 ID의 0·재할당과 재사용 descriptor의 새 ID/이전 handler 공존을 확인해 ID 단독 식별의 위험을 좁혔다. 부모 GPT-6.1 Sol 모델 조건을 도구로 확인·선택할 수 없어 fallback 준비만 수행했다. **제품 구현·새 제품 검사 0회, Astra 제품 코드 리뷰 미실행**이며 준비 근거/문서 검토는 별도다. 원격 Driver·공식 source 계약·실제 E2E는 미검증이고 actual Zero는 `UNKNOWN`이다. 기존 [Draft PR #46](https://github.com/H1pal/Sidekick/pull/46)·#45와 [실행 기록 반복 14](../tasks/execution-log.md)에 새 근거·다음 범위·보존 상태를 남긴다. 아래는 과거 snapshot이다.

## 2026-11-23 현재 확인 / W2 준비 (#45)

W2의 #27 실제 JUnit 목표는 **2026-11-27 금요일 23:59 KST**이며 미완료다. W1 정식 `Approve` 증거도 미확보다. GPT-6.1 Sol은 읽기 전용 준비를 수행했고 제품 구현·새 제품 검사 0회, Astra 코드 리뷰 미실행이다. 부모 세션을 GPT-6.1 Sol로 지정·전환할 도구가 없어 조건 충족을 보장하지 못하므로 명시된 fallback에 따라 준비만 진행했다. Sol/Astra 하위 모델 사용 가능 여부와 구분한다.

[PR #44](https://github.com/H1pal/Sidekick/pull/44)는 11월 16일 이미 병합됐다(head `a4ada791` → `77721c4`). 조회한 `reviews=[]`로 정식 승인 증거를 확보하지 못했으며 병합을 승인 대체로 쓰지 않는다. 최신 [PR run 43799910540](https://github.com/H1pal/Sidekick/actions/runs/43799910540)의 macos/plugin은 checkout에서 `Repository not found`·git exit 128로 실패하고 compile/test/package는 skipped다. 제품 검사 실패로 세지 않으며 정확한 인증·접근 원인은 미확정이다. 별도 [develop push 43799950074](https://github.com/H1pal/Sidekick/actions/runs/43799950074)는 3 jobs SUCCESS다.

#27 base `3998684`에는 #37 수정이 없어 dirty 7개 보존 후 최신 develop 통합이 선행한다. 다음 harness 두 파일의 실행별 ID/handler 식별·positive exact 순서 개선과 Zero 종료 신호의 별도 설계·EP/상관 신호 실험은 미구현이다. IU-262 일부 바이너리 서명은 확인했으나 ID lifecycle/API annotation은 미확인으로 실행 전 ID 안정성을 보장할 수 없고 구현 전 source 검증이 필요하다. Zero `UNKNOWN`·#27/#37 OPEN·W1/W2·M0/MVP·출시 게이트 미완료를 유지한다. 수용 기준·날짜를 바꾸지 않으며 승인·Zero·실제 E2E 의존성으로 마감 위험이 있다. 11개 worktree, #27 dirty 7개·#29 dirty 21개와 source 30/30 SHA 일치 근거는 [실행 기록 반복 13](../tasks/execution-log.md)을 따른다. Notion 재조회·외부 쓰기는 없고 동기화 대기다. 아래 기록은 과거 snapshot으로 보존한다.

## 2026-11-16 현재 확인

[PR #41](https://github.com/H1pal/Sidekick/pull/41)(head `9849450` → `4ad0ed4`)과 [PR #42](https://github.com/H1pal/Sidekick/pull/42)(head `f4eec3b` → `54c3cba`)는 11월 14일 이미 병합됐다. 최신 push·PR CI는 양쪽 모두 각 3개 SUCCESS다. 오늘 Astra의 병합 후 독립 코드 리뷰는 필수 수정 0건이며 동일 source SHA의 기존 focused 12개·전체 131개 XML을 재합산하고 공식 262 Verifier Compatible 근거를 재사용했다. 새 전체 검사·GUI 검사가 아니며, 조회한 두 PR의 `reviews=[]`만으로 과거 승인 부재를 단정하지 않는다. 정식 `Approve` 증거는 미확보여서 W1 게이트는 미완료이고, 오늘 리뷰는 소급 승인 근거가 아니다. [#37은 OPEN으로 정정](https://github.com/H1pal/Sidekick/issues/37#issuecomment-6906391886)했으며 새 PR은 정식 승인 전 Draft·미병합을 유지한다.

Sol은 공식 262 JUnit runner를 Java 25 child로 직접 실행해 Zero의 native 시작·종료 callback과 `halt(0)` Missing의 종료 callback 부재를 확인했다. 실제 IDE E2E나 안전한 실행별 종료 신호 전달 검증은 아니므로 actual Zero의 보수적 `UNKNOWN`을 유지한다. 정확 탭의 이름 조회·assertion 순서 개선은 테스트 harness 후속 후보이며 미구현이다. 오늘 로컬 CLT Swift 6.4·Xcode 앱 부재를 재확인했다. TestingMacros dylib는 존재하므로 과거 오류는 discovery/load 실패로 구분하고, SwiftUIMacros는 확인한 CLT tree에 없다. 새 Swift 빌드·테스트·패키지·GUI 실행은 하지 않았다.

11개 worktree와 기존 source 백업 30/30 SHA 일치를 확인했다. #27 dirty 7개·#29 dirty 21개를 보존하며 #27/#37 전체·M0/MVP·출시 게이트는 미완료다. 상세 근거는 [실행 기록](../tasks/execution-log.md)의 반복 12를 따른다. 아래 Draft·CI 대기 표기는 당시 snapshot이며 현재 상태와 구분한다. Notion은 오늘 재조회·외부 쓰기 없이 동기화 대기를 유지한다.

## 2026-11-14 재개 snapshot

[주간 계획](../tasks/plan.md)에 주 1개 핵심 작업·금요일 23:59 KST 마감과 검증 기준을 정했다. 재개 전 루트는 `develop d3f89e8` clean이며 #27/#29/#37의 기존 미커밋 소스 30개를 백업·SHA 대조해 보존했다. #37 기존 수정은 과거 131개 검사·공식 262 Verifier checkpoint와 SHA가 일치해 새 구현보다 재검증·통합을 먼저 진행한다. 새 검사와 툴체인 결과는 아래 후속과 실행 기록에 구분한다.

actual Zero 종료 근거·#27 실제 E2E·#29 포커스/전체 검사·물리 장비/최소 OS·최종 자산·Developer ID/공증은 미완료다. 아래 snapshot은 과거 근거로 유지하며, W1 통합으로 M0/MVP나 #37 전체를 완료하지 않는다.

재개 후 새 검사에서 공식 IU-262 플러그인 focused 12개·전체 131개가 실패/오류/skip 0이고 Verifier Compatible이다. Swift 완료 판정용 Python 검사 18개도 통과했다. 로컬에는 Xcode 앱이 없고 선택 툴체인은 CLT Swift 6.4다. 기본 `check.sh`는 TestingMacros, `package-dev.sh`는 SwiftUIMacros 누락으로 컴파일 단계에서 실패했으며 Swift 테스트·개발 앱 실행은 0회다. 공개 경로를 지정한 native discovery 실험도 실패해 우회를 중단했다.

주간 계획은 commit `5643679`의 [Draft PR #41](https://github.com/H1pal/Sidekick/pull/41)로 게시했다. 해당 push의 원격 Xcode 16.4/Swift 6.1.2 macOS job은 발견=완료=고유 함수 110개·107 cases·1 run과 개발용 패키지/strict ad-hoc 서명 검증을 통과했다. 99개 tracked 제품·계약·검증 경로의 바이트 동일성을 확인해 #37의 Swift 검사 근거로 재사용하며, Kotlin 수정 2개는 새 공식 SDK 검사로 별도 검증했다. #37은 `f4eec3b`의 [Draft PR #42](https://github.com/H1pal/Sidekick/pull/42)로 게시했고 #41/#42 전체 CI는 이 기록 시점 대기다. 로컬 툴체인 복구와 독립 계정의 정식 `Approve`는 별도 필요하다. 상세 실패·검증 범위는 [실행 기록](../tasks/execution-log.md)의 반복 11 후속을 따른다.

점검일: 2026-10-21 · 재개 갱신: 2026-10-30 · 프로젝트: `/Users/gmlvkf282/Desktop/Sidekick`

## 2026-10-30 검증 후속 snapshot

최초 clock 조회는 03:27:53 KST(2026-10-29 18:27:53 UTC)이며 후속 결과는 로그별 시점으로 구분한다. 아래 초기 환경·이전 통합 내용은 당시 기록이며 현재 판정은 이 절과 [실행 기록](../tasks/execution-log.md)의 반복 10을 따른다.

- #35/PR #36은 develop `ba112473`로 병합·이슈 CLOSED다. 최종 두 CI는 각 3 SUCCESS, Swift 6.1.2 110/110 고유 함수·107 cases·1 run(Bridge 46+Core 39+UI 25) 완료다. 표시 한 줄·회귀 4개 범위이며 actual Zero 판정 해결은 아니다.
- #27 실제 진단은 VFS refresh 후 Pass/Fail/Stop·두 프로젝트 각 3 RUNNING·모두 CANCELLED까지 관측했다. Pass descriptor-by-name null로 단일 integration test가 FAIL하여 exact/closed/reused·최종 semantic assertAll은 미도달이다. Zero/Ignored/Missing/EarlyProtocolExit의 네 관측 불일치는 #37에서 수정 중이며 독립 테스트 네 개의 FAIL로 세지 않는다.
- #29 head `b9f744c`는 develop `683a79f` 일반 merge·dirty 21개 SHA 보존 후 잠금 해제 상태에서 전체 검사했다. Core 41·Bridge 64 PASS, UI 28개 중 constructingSettings의 AppIntegrationTests.swift:29 전면 앱 assertion 1개 FAIL·exit 1이다. explicitSettingsAction은 0.456초 PASS여서 예전 assertion 두 개의 지속 실패나 잠금만이 유일 원인이라는 설명을 사용하지 않는다. stop 410/revoked 401/실패 500 회귀는 GREEN이다. 후속 metadata TEXT 두 cases의 RED 6 issues는 blob 형식 corrupted 검사 수정 후 Core 41/Bridge 65 PASS이며, 이전 unlocked UI 실패와 전체 검사 결과를 대체하지 않는다. UUID bundle probe는 컴파일만 PASS·실제 실행 미검증이다.
- 부모의 10월 29일 Notion 재조회는 명시한 연결에서도 workspace “인공지능 우수 활용 사례 공모전”으로 SideKick과 불일치해 외부 쓰기 0회였다. 이전 workspace 관측은 이력으로 유지한다. Q-02/Q-03/Q-04는 기존 답변 대기다.

#29는 source 변경 중이며 로그별 통과를 전체 GREEN으로 합치지 않는다. F-01~09·정식 서명/공증·실제 배포 완료가 아니다. 이 문서 담당은 제품·계정·GUI·Notion 검사를 재실행하지 않았다.

## 판단

M0 개발을 시작할 준비가 되어 있어 DEV-01의 첫 macOS 패널을 구현했다. 위치 계산 7개와 실제 AppKit 창 3개 테스트, 포맷 검사·빌드·개발용 앱 패키지 생성 및 실행이 통과했다. IDEA 연동과 정식 배포 준비는 후속 단계다. 패널의 수동 검증도 남아 있다. [검증 기록](verification/m0-panel.md)을 따른다.

## 초기 직접 확인한 환경 (2026-10-21)

| 항목 | 확인 결과 | 근거 |
| --- | --- | --- |
| 운영체제 | macOS 27.0.1 / 26A434 | `sw_vers` |
| CPU | arm64 | `uname -m` |
| Xcode | 27.1 / 27A9275 | `xcodebuild -version` |
| Swift | 6.4 | `xcrun swift --version` |
| Developer 디렉터리 | `/Applications/Xcode.app/Contents/Developer` | `xcode-select -p` |
| IntelliJ IDEA | 2026.2.2 / IU-262.10315.125 | 앱 Info.plist |
| IDEA 번들 런타임 | JetBrains Java 25.0.4 / aarch64 | 번들 JBR의 `release` |
| 별도 JDK | 17·21·23·25·26 설치 | `java_home -V` |
| 점검 시작 시 프로젝트 | README·M0 계획·스킬만 존재 | 최초 폴더와 파일 목록 |
| Git | 최초 전용 저장소 없음 → 프로젝트 안에 생성, `codex/m0-panel`에서 작업 | 저장소 루트·커밋 기록 |
| Notion 연결 | 초기 허브 404 이후 2026-10-24 재확인에서도 대상 워크스페이스 불일치, 외부 동기화 대기 | 부모의 `get_self` 재확인·이전 허브 fetch |

위 표는 초기 실측이다. 2026-10-28 일상용 IDEA는 IU-263.7307.44이며 공식 검증 대상은 IU-262.10315.125다. 263의 정식 지원을 확정한 것이 아니다. 설치된 버전은 지원 대상의 실측 후보이며 검증 완료된 지원표가 아니다. IDEA 2026.2에서 실행하는 플러그인의 Java 목표는 번들 JBR·SDK 요구사항에 맞춰 검증한다. 시스템 기본 JDK 26을 그대로 빌드 목표로 사용하지 않는다.

## 보충하는 준비

1. 프로젝트 디렉터리에 전용 Git 저장소를 생성하고 초기에 `codex/m0-panel`에서 작업했다. 갱신 snapshot의 루트는 원본·기존 refs를 보존한 `develop` `683a79f`이며 #32 문서는 별도 worktree에서 작성한다.
2. `apps/macos`의 SwiftPM과 `scripts/check.sh`, `scripts/package-dev.sh`를 준비했다. 첫 패널은 외부 패키지 없이 AppKit·SwiftUI로 구현했다.
3. 위치 계산의 경계 조건과 실제 AppKit의 포커스·표시/숨김·복구를 자동 테스트했다. 수동 검증과 최소 OS 검증은 별도 작업으로 남겼다.
4. Notion 문서 대신 사용할 근거를 명시한다. 2026-10-19 검증한 내보내기 파일과 기존 프로젝트 문서를 이번 계획의 기준으로 삼는다. 최신 Notion과의 대조·업데이트는 SideKick 워크스페이스 연결 후 수행한다.
5. M0 종료 전 API 라이브러리·지원 OS/IDE 범위·Gradle/JDK 조합을 실측해 고정한다. 배포 계정은 M3 의존성으로 분리한다.

## 첫 구현의 범위

64pt 비활성 패널, 메뉴 바에서 보이기·숨기기·기본 위치 복구·종료, 모니터 변경 시 위치 제한을 구현한다. 캐릭터는 임시 발바닥 표시이며 IDEA 미연결 상태를 명확히 알린다. 반복 타이머·로그인 실행·서버·토큰·테스트 감지는 이번 구현 범위에 없다.

M0의 기술 선택은 향후 최종 UI를 고정하는 결정이 아니다. 공개 제품명이나 자산을 확정하지 않고도 런타임 검증을 수행할 수 있다.

## 이전 통합·배포 준비 기록 (2026-10-29 snapshot)

PR #4/#5/#7에 이어 브리지 첫 단위 [PR #11](https://github.com/H1pal/Sidekick/pull/11), Gregorian 수정 [PR #17](https://github.com/H1pal/Sidekick/pull/17), Kotlin wire 계약 [PR #13](https://github.com/H1pal/Sidekick/pull/13)을 병합했다. 이 단계의 Swift 53개·57개와 Kotlin 47개 결과는 당시 근거로 [실행 기록](../tasks/execution-log.md)에 보존한다. SwiftNIO 2.104.0·swift-collections 1.2.1을 고정했고 최소 지원 OS의 실제 검증은 남아 있다.

[#14 세션·이벤트 API / PR #21](https://github.com/H1pal/Sidekick/pull/21)은 develop `d2a1360`으로 병합했다. 실제 TCP에서 등록 멱등성·heartbeat·snapshot·events, 연결별 소유권·원자적 갱신·중복·오류·재시작 410·토큰 폐기 401을 검증했다. 45초 stale 표시는 세션 만료와 구분하고 heartbeat로 복구한다. latest-finish 식별자는 서버 인스턴스별로 실제 수신·수용한 종료 순서를 유지한다. 공통 OpenAPI 3.1 문서·스키마 19개·fixture 10개 검사와 Swift 74개(Core 39+AppKit 3+Bridge 32)가 통과했다.

[#15 클라이언트 / PR #23](https://github.com/H1pal/Sidekick/pull/23)은 head `a925af8`의 push/PR CI 6개와 독립 리뷰 후 develop `db74784`로 병합했다. PasswordSafe·discovery 보안 검사, 프록시·redirect 없는 고정 loopback 전송, 64KiB 요청/응답 상한, 시간 제한·취소·재연결용 오류 분류를 구현했다. Kotlin 84개(기존 47+transport 34+공통 fixture 소비자 3)는 설치 SDK·공식 SDK에서 모두 실패/오류/skip 0이었다. Plugin Verifier는 Compatible(IU-262.10315.125)이다. 최종 fixture-only 변경 뒤 설치 SDK Verifier는 재실행했고, 공식 SDK Verifier는 제품 소스 6개 SHA·빌드 설정이 불변인 근거로 직전 결과를 사용했다. 모든 검사를 마지막 head에서 새로 실행했다고 표현하지 않는다.

당시 `db74784` 루트의 Swift 74개·Kotlin 84개·빌드/개발용 패키지·strict codesign 결과는 `root-client15-result.json`과 실행 기록에 이력으로 보존한다. 후속 #18/PR #26은 `21556ee`, #28/PR #30은 `4d7a6f4`, #22/PR #31은 `5dafc241`로 병합했고 갱신 snapshot(2026-10-29 07:42 KST)의 루트는 `develop` `683a79f` clean이다. 이 HEAD의 제품 검사를 새로 실행한 결과가 아니다. `root-swift28-result.json`은 `4d7a6f4`에서 96/96 완료를 기록한다. 실행 중이던 사용자 앱 번들은 보존했으며 이 루트 검사에서 새 패키지·번들 smoke를 실행한 것으로 기록하지 않는다.

#22 head `a19ddbd`의 로컬 Bridge 46개와 원격 Swift 6.1.2의 106/106 고유 테스트(UI 21+Core 39+Bridge 46), 100 cases·1 complete run을 확인했다. 제품 3개 파일은 동결 상태를 유지하고 스케줄 관측 테스트만 수정했다. 최종 push `40690562459`·PR `40690970161`은 각각 CI 3개 GREEN 후 병합했다. 원격 결과와 최신 루트에서 재실행한 결과를 구분한다.

#19/PR #33은 head `b110aa8f9b8300ecbab6c7659c19cc995174bb51`를 CI 통과 후 develop `683a79fa13043592c252e7c8dbf722f04d49707d`로 병합했다. 실제 E2E 기준 때문에 이슈 #19는 OPEN으로 유지한다. 공식 IU-262.10315.125에서 Kotlin 120/0/0/0과 Verifier Compatible을 확인했다. 제품 10개 파일은 불변이며 테스트 1개만 스케줄 관측을 수정했다. push `40691681318`은 3개 SUCCESS, PR `40691813312`도 마지막 plugin 완료 후 3개 SUCCESS를 확인했다. PR macOS 로그는 106/106·100 cases·1 run이며 원격 Kotlin test/buildPlugin 실행 확인과 공식 SDK 로컬 XML 120개 근거는 구분한다. #27은 native Pass 뒤 fixture SDK/VirtualFile 오류로 Fail 진입 전에 중단됐으며 이전 actualZero RED도 미해결이다. 후속 공개 VFS refresh·명시적 NO_LOCK 보완은 compile GREEN이며 handoff JSON을 확인했다. actual Zero·동시 실행·정확 탭은 재검증 전이다. 자동 검사·Verifier를 실제 JUnit GUI 6개·정확한 결과 복귀 완료로 해석하지 않는다.

#29는 SQLite·세션·TCP 후속 15개와 Core 2개 GREEN이다. 초기 선택 복원 RED 뒤 `lastState != nil` 좁은 수정을 거쳐 새 preference 5개·panel 2개가 통과했다. 그러나 같은 14개 filter는 기존 AppIntegration 포커스 테스트의 assertion 두 개가 실패해 전체 GREEN이 아니다. 옛 base `e691373`에 #28 async host가 없어 worker 쓰기를 동결하고 Git 담당이 최신 develop을 일반 merge한 뒤 재검증할 예정이다. 미동결·미병합 범위의 전체 저장·설정 복구 완료로 표시하지 않는다. 10월 28일 소실된 worktree의 Git registry/objects를 복원한 뒤 미커밋 #29 18개·#27 7개 파일을 성공한 rollout 쓰기 결과에서 제한된 AST 해석으로 데이터 복구했다. backup 파일 SHA는 모두 일치했고 과거 shell/Python 명령 전체를 실행하지 않았다. 상세 manifest·로그는 [실행 기록](../tasks/execution-log.md)에 둔다.

사용자가 배포 대상으로 H1pal/Sidekick을 지정했다. 부모가 샌드박스 밖에서 H1pal 인증 정상·기존 PRIVATE 저장소를 확인했다. 원격 기본 브랜치는 현재 `develop`이며 production 역할은 `main`으로 유지한다. 제한된 샌드박스에서 나온 초기 인증 실패는 실제 인증 장애로 취급하지 않는다. 비공개 설정과 원격 main의 기존 LICENSE를 유지한다. develop 통합은 시작했으며 정식 릴리스 게이트·게시 검증은 남아 있다.

샌드박스 밖의 `security find-identity` 재검증에서 유효 Apple Development 인증서 1개를 확인했다. Developer ID Application 인증서는 없으며 정식 배포용 Developer ID·공증 준비는 대기 상태다. 초기 0개 결과를 모든 Apple 인증서 부재로 해석하지 않는다. Sidekick 이름·자작 기본 캐릭터 사용 허용도 사용자 답변 대기다. 원격 `main`의 기존 MIT 라이선스는 보존한다. 이 확인과 독립적인 로컬 개발은 계속한다.

## 이후에 필요한 준비

- DEV-02: 병합된 플러그인의 실제 JUnit GUI 6개 시나리오·정확한 결과 복귀 검증
- DEV-03: 병합된 #18/#19/#22의 실제 JUnit·토큰 폐기·재연결·재동기화·명령 E2E 검증
- M1: #29 최신 develop 의존성 통합 후 포커스 경계 재검증·전체 검사·리뷰·CI·병합, 실제 연결·결과 명령 구현
- M2: 최소 지원 OS 테스트 장비, 다중 모니터·전체 화면·VoiceOver·장시간 사용 검증
- M3: GitHub 저장소/권한, Apple 인증서/공증 계정, 최종 ID·라이선스·게시 위치

스킬 설치는 구현·검증의 대체 증거가 아니다. 현재 프로젝트에 있는 SwiftUI·Swift 동시성·Swift Testing·SwiftPM 패키징 스킬은 필요한 작업에만 적용한다.
