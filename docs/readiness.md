# 개발 준비 점검

점검일: 2026-10-21 · 재개 갱신: 2026-10-24 · 프로젝트: `/Users/gmlvkf282/Desktop/Sidekick`

## 판단

M0 개발을 시작할 준비가 되어 있어 DEV-01의 첫 macOS 패널을 구현했다. 위치 계산 7개와 실제 AppKit 창 3개 테스트, 포맷 검사·빌드·개발용 앱 패키지 생성 및 실행이 통과했다. IDEA 연동과 정식 배포 준비는 후속 단계다. 패널의 수동 검증도 남아 있다. [검증 기록](verification/m0-panel.md)을 따른다.

## 직접 확인한 환경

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

설치된 버전은 지원 대상의 실측 후보이며 검증 완료된 지원표가 아니다. IDEA 2026.2에서 실행하는 플러그인의 Java 목표는 번들 JBR·SDK 요구사항에 맞춰 검증한다. 시스템 기본 JDK 26을 그대로 빌드 목표로 사용하지 않는다.

## 보충하는 준비

1. 프로젝트 디렉터리에 전용 Git 저장소를 생성했다. 변경은 `codex/m0-panel` 브랜치에 기록한다.
2. `apps/macos`의 SwiftPM과 `scripts/check.sh`, `scripts/package-dev.sh`를 준비했다. 첫 패널은 외부 패키지 없이 AppKit·SwiftUI로 구현했다.
3. 위치 계산의 경계 조건과 실제 AppKit의 포커스·표시/숨김·복구를 자동 테스트했다. 수동 검증과 최소 OS 검증은 별도 작업으로 남겼다.
4. Notion 문서 대신 사용할 근거를 명시한다. 2026-10-19 검증한 내보내기 파일과 기존 프로젝트 문서를 이번 계획의 기준으로 삼는다. 최신 Notion과의 대조·업데이트는 SideKick 워크스페이스 연결 후 수행한다.
5. M0 종료 전 API 라이브러리·지원 OS/IDE 범위·Gradle/JDK 조합을 실측해 고정한다. 배포 계정은 M3 의존성으로 분리한다.

## 첫 구현의 범위

64pt 비활성 패널, 메뉴 바에서 보이기·숨기기·기본 위치 복구·종료, 모니터 변경 시 위치 제한을 구현한다. 캐릭터는 임시 발바닥 표시이며 IDEA 미연결 상태를 명확히 알린다. 반복 타이머·로그인 실행·서버·토큰·테스트 감지는 이번 구현 범위에 없다.

M0의 기술 선택은 향후 최종 UI를 고정하는 결정이 아니다. 공개 제품명이나 자산을 확정하지 않고도 런타임 검증을 수행할 수 있다.

## 연속 실행과 배포 준비

PR #4/#5/#7에 이어 브리지 첫 단위 [PR #11](https://github.com/H1pal/Sidekick/pull/11), Gregorian 수정 [PR #17](https://github.com/H1pal/Sidekick/pull/17), Kotlin wire 계약 [PR #13](https://github.com/H1pal/Sidekick/pull/13)을 병합했다. 이 단계의 Swift 53개·57개와 Kotlin 47개 결과는 당시 근거로 [실행 기록](../tasks/execution-log.md)에 보존한다. SwiftNIO 2.104.0·swift-collections 1.2.1을 고정했고 최소 지원 OS의 실제 검증은 남아 있다.

[#14 세션·이벤트 API / PR #21](https://github.com/H1pal/Sidekick/pull/21)은 develop `d2a1360`으로 병합했다. 실제 TCP에서 등록 멱등성·heartbeat·snapshot·events, 연결별 소유권·원자적 갱신·중복·오류·재시작 410·토큰 폐기 401을 검증했다. 45초 stale 표시는 세션 만료와 구분하고 heartbeat로 복구한다. latest-finish 식별자는 서버 인스턴스별로 실제 수신·수용한 종료 순서를 유지한다. 공통 OpenAPI 3.1 문서·스키마 19개·fixture 10개 검사와 Swift 74개(Core 39+AppKit 3+Bridge 32)가 통과했다.

[#15 클라이언트 / PR #23](https://github.com/H1pal/Sidekick/pull/23)은 head `a925af8`의 push/PR CI 6개와 독립 리뷰 후 develop `db74784`로 병합했다. PasswordSafe·discovery 보안 검사, 프록시·redirect 없는 고정 loopback 전송, 64KiB 요청/응답 상한, 시간 제한·취소·재연결용 오류 분류를 구현했다. Kotlin 84개(기존 47+transport 34+공통 fixture 소비자 3)는 설치 SDK·공식 SDK에서 모두 실패/오류/skip 0이었다. Plugin Verifier는 Compatible(IU-262.10315.125)이다. 최종 fixture-only 변경 뒤 설치 SDK Verifier는 재실행했고, 공식 SDK Verifier는 제품 소스 6개 SHA·빌드 설정이 불변인 근거로 직전 결과를 사용했다. 모든 검사를 마지막 head에서 새로 실행했다고 표현하지 않는다.

원본 소스·Git과 기존 main/codex 브랜치·영구 백업을 보존한 뒤 루트를 `develop` `db74784`까지 ff-only 동기화했다. 실제 루트의 Swift 74개·Kotlin 84개·앱/플러그인 빌드·개발용 패키지·strict codesign과 clean 상태를 확인했다. 증거는 `.sidekick-backups/recovery-20261022T102326Z/root-client15-result.json`과 `root-client15-verification.md`다. 앱 연결·프로젝트 상태 [#18](https://github.com/H1pal/Sidekick/issues/18), IDEA 연결 설정·JUnit 전송 coordinator [#19](https://github.com/H1pal/Sidekick/issues/19)는 별도 worktree에서 구현·검증 중이며 미동결·미병합이다. 기존 자동 검사·Verifier·플러그인 로딩을 실제 JUnit GUI 6개·결과 복귀 완료로 해석하지 않는다.

사용자가 배포 대상으로 H1pal/Sidekick을 지정했다. 부모가 샌드박스 밖에서 H1pal 인증 정상·기존 PRIVATE 저장소·기본 브랜치 `main`을 확인했다. 제한된 샌드박스에서 나온 초기 인증 실패는 실제 인증 장애로 취급하지 않는다. 비공개 설정과 원격 main의 기존 LICENSE를 유지한다. develop 통합은 시작했으며 정식 릴리스 게이트·게시 검증은 남아 있다.

샌드박스 밖의 `security find-identity` 재검증에서 유효 Apple Development 인증서 1개를 확인했다. Developer ID Application 인증서는 없으며 정식 배포용 Developer ID·공증 준비는 대기 상태다. 초기 0개 결과를 모든 Apple 인증서 부재로 해석하지 않는다. Sidekick 이름·자작 기본 캐릭터 사용 허용도 사용자 답변 대기다. 원격 `main`의 기존 MIT 라이선스는 보존한다. 이 확인과 독립적인 로컬 개발은 계속한다.

## 이후에 필요한 준비

- DEV-02: 병합된 플러그인의 실제 JUnit GUI 6개 시나리오·정확한 결과 복귀 검증
- DEV-03: 병합된 세션 API·IDEA 클라이언트를 앱/IDE에 연결(#18/#19), 실제 토큰 폐기·재연결·재동기화 검증. 서버 요청 시간 제한·동시 연결 상한(#22)과 명령은 후속
- M1: 병합된 OpenAPI·fixture·Swift/Kotlin 계약과 서버 snapshot을 실제 연결에 통합, SQLite 저장·보존 기간·마이그레이션·결과 명령 구현
- M2: 최소 지원 OS 테스트 장비, 다중 모니터·전체 화면·VoiceOver·장시간 사용 검증
- M3: GitHub 저장소/권한, Apple 인증서/공증 계정, 최종 ID·라이선스·게시 위치

스킬 설치는 구현·검증의 대체 증거가 아니다. 현재 프로젝트에 있는 SwiftUI·Swift 동시성·Swift Testing·SwiftPM 패키징 스킬은 필요한 작업에만 적용한다.
