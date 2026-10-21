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
