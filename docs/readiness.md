# 개발 준비 점검

점검일: 2026-10-21 · 재개 갱신: 2026-10-22 · 프로젝트: `/Users/gmlvkf282/Desktop/Sidekick`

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
| Notion 연결 | 이전 계정/워크스페이스 연결, 새 문서 404 | `get_self`·허브 fetch |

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

PR #4에 이어 계약·상태 기반 PR #5(`70b9901`, Core 35개+AppKit 3개)와 플러그인 PR #7(`78d97de`)이 develop에 병합됐다. PR #7 head `a7b8928`의 push/PR CI는 plugin·macOS·branch policy 총 6개가 SUCCESS였으며 독립 리뷰도 통과했다. #6은 `.worktrees/bridge`에서 SwiftNIO 2.104.0 후보의 health·인증·Keychain·discovery 미게시 소스를 복구해 새로 검증 중이다. 이전 로컬 테스트 13개 통과는 당시 기록이며 현재 복구본의 검증 증거로 사용하지 않는다. #8 Kotlin wire 계약도 별도 worktree에서 공통 fixture 소비자 검증에 착수했다. 세션·이벤트·앱 통합은 미구현이며 라이브러리 확정·전체 통합 검증은 남아 있다. 원본은 origin 미설정·`codex/m0-panel`의 미커밋 snapshot으로 보존하며 결과를 아직 동기화하지 않았다. 기존 자동 검사와 Verifier·플러그인 로딩 증거를 실제 JUnit GUI 6개·결과 복귀 검증 완료로 해석하지 않는다. [연속 실행 계획](../tasks/continuous-plan.md)과 [실행 기록](../tasks/execution-log.md)을 따른다.

사용자가 배포 대상으로 H1pal/Sidekick을 지정했다. 부모가 샌드박스 밖에서 H1pal 인증 정상·기존 PRIVATE 저장소·기본 브랜치 `main`을 확인했다. 제한된 샌드박스에서 나온 초기 인증 실패는 실제 인증 장애로 취급하지 않는다. 비공개 설정과 원격 main의 기존 LICENSE를 유지한다. develop 통합은 시작했으며 정식 릴리스 게이트·게시 검증은 남아 있다.

샌드박스 밖의 `security find-identity` 재검증에서 유효 Apple Development 인증서 1개를 확인했다. Developer ID Application 인증서는 없으며 정식 배포용 Developer ID·공증 준비는 대기 상태다. 초기 0개 결과를 모든 Apple 인증서 부재로 해석하지 않는다. Sidekick 이름·자작 기본 캐릭터 사용 허용도 사용자 답변 대기다. 원격 `main`의 기존 MIT 라이선스는 보존한다. 이 확인과 독립적인 로컬 개발은 계속한다.

## 이후에 필요한 준비

- DEV-02: 병합된 플러그인의 실제 JUnit GUI 6개 시나리오·정확한 결과 복귀 검증
- DEV-03: FlyingFox TCP 검사 탈락 후 SwiftNIO 후보 검증, Keychain/PasswordSafe·토큰·세션/이벤트·재연결 통합
- M1: 공통 OpenAPI와 fixture, Swift·Kotlin 계약 테스트, 저장 스키마·마이그레이션
- M2: 최소 지원 OS 테스트 장비, 다중 모니터·전체 화면·VoiceOver·장시간 사용 검증
- M3: GitHub 저장소/권한, Apple 인증서/공증 계정, 최종 ID·라이선스·게시 위치

스킬 설치는 구현·검증의 대체 증거가 아니다. 현재 프로젝트에 있는 SwiftUI·Swift 동시성·Swift Testing·SwiftPM 패키징 스킬은 필요한 작업에만 적용한다.
