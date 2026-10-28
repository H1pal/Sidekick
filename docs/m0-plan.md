# M0 기술 검증 계획

작성일: 2026-10-18 · 갱신: 2026-10-29 · 상태: 앱 연결·서버 deadline/cap 병합, coordinator 병합·실제 E2E 이슈 OPEN. 실제 JUnit·저장/설정·수동 검증 진행 중

출처: [개발 로드맵](https://app.notion.com/p/3fd925cab09c8124a33ed2ff2432382d), [기능 명세](https://app.notion.com/p/3fd925cab09c815ebca6ef6e433d5896), [아키텍처](https://app.notion.com/p/3fd925cab09c812095bbe5bf6b56315f).

## 목표

“다른 앱에서 작업하는 동안 테스트 결과를 확인하고, 클릭해 정확한 IDEA 실행 결과로 돌아간다”는 핵심 흐름의 기술적 가능성을 확인한다.

첫 구현 단위는 DEV-01의 작은 macOS 패널이다. 이후 IDEA 결과 관찰과 복귀, 로컬 연결을 검증한다. 캐릭터 최종 디자인과 기능 확장은 이 흐름을 확인한 다음 진행한다.

## 시작 전 환경 확인

- [x] macOS 버전과 CPU 아키텍처 기록
- [x] Xcode·Command Line Tools·Swift 설치 및 버전 확인
- [x] IntelliJ IDEA 빌드·번들 JBR·설치 JDK 기록
- [x] IDE 샌드박스·Gradle/JDK·플러그인 SDK 구성 — PR #7의 빌드·Verifier·샌드박스 로딩 근거
- [x] IDEA 자체 실행기로 실행할 JUnit 재현 프로젝트 준비 — `samples/junit/`, 실제 GUI 실행은 별도 대기

macOS 14 이상·Apple Silicon 우선은 기존 기획의 제안이다. 실제 지원 범위는 위 확인과 실행 결과를 바탕으로 결정한다.

## 검증할 작업

| 작업 | 요구사항 | 구현 범위 | 완료 증거 |
| --- | --- | --- | --- |
| DEV-01 | F-01, F-08 | 소형 AppKit 패널, 메뉴 바 표시·숨기기·위치 복구 | 다른 앱에서 입력이 유지되고 메뉴로 패널을 복구하는 시연 |
| DEV-02 | F-04, F-06 | IDEA 로컬 JUnit 상태 관찰, 실행 식별자와 결과 탭 연결 | 시작·통과·실패·취소·0개 테스트·연결 손실 시나리오 기록 및 정확한 결과 복귀 증거 |
| DEV-03 | F-02 | loopback 통신, 연결 토큰, 앱 재시작 후 재연결 | 비인증 요청 거절, 토큰 폐기, 재연결 검증 결과 |

DEV-02의 여섯 시나리오는 기존 로드맵의 “6개 상태 시나리오”를 기능 명세에 맞춰 구체화한 검증안이다. 결과 누락·동시 실행·다른 프로젝트 혼동도 회귀 검증 대상으로 남긴다. 판정할 수 없는 결과는 `unknown`으로 표시하고, 취소나 연결 손실을 성공으로 취급하지 않는다.

## 구조 제안

`apps/macos`와 `scripts/check.sh`, `scripts/package-dev.sh`는 구현되어 있다. 플러그인·JUnit 재현 프로젝트와 계약·상태 기반은 PR #7/#5, 인증된 브리지 첫 단위는 PR #11로 develop에 병합됐다. 후속 PR #21은 등록·heartbeat·snapshot·events를, PR #23은 PasswordSafe·HTTP 클라이언트를 제공한다. 이후 #18/PR #26·#28/PR #30·#22/PR #31을 병합했고 갱신 snapshot의 루트는 develop `683a79f` clean이며 이 HEAD에서 새 제품 검사를 실행한 것은 아니다. #28의 루트 96/96과 #22의 원격 Swift 6.1.2 106/106 완료 근거는 [실행 기록](../tasks/execution-log.md)을 따른다. #19/PR #33은 공식 IU-262에서 120/0/0/0·Verifier Compatible 후 CI 통과 후 develop `683a79f`로 병합됐다. 이슈 #19는 실제 E2E 기준이 남아 OPEN이다. #27은 Pass 뒤 SDK/VirtualFile 오류로 중단됐고 Zero RED가 남아 있다. 후속 VFS refresh 보완 compile GREEN은 실제 실행 재검증과 구분한다. #29는 저장/TCP 15개+Core 2개 GREEN이며 선택 복원 수정 뒤 preference 5개·신규 panel 2개도 통과했다. 같은 14개 filter의 기존 focus assertion 두 개는 실패했고, 옛 base에 #28 async host가 없어 최신 develop 일반 merge 후 전체 재검증 전이다. 실제 JUnit GUI·정확한 결과 복귀·결과 명령·SQLite 저장은 남아 있다. `scripts/release/`는 후속 계획 경로다.

```text
apps/macos/             macOS 앱
plugins/intellij/      IDEA 플러그인
samples/junit/         IDEA 자체 실행기 검증용 JUnit 프로젝트
contracts/openapi.yaml 로컬 API 계약
contracts/fixtures/    공통 이벤트 예제
docs/adr/              기술 선택과 검증 근거
scripts/release/       배포 자동화
```

기존 아키텍처의 기술 후보는 macOS의 Swift·SwiftUI·AppKit과 IDEA의 Kotlin·IntelliJ Platform SDK다. 로컬 HTTP 서버의 최초 후보 FlyingFox 0.27.1은 TCP 검사에서 탈락했다. [SwiftNIO 2.104.0](adr/001-local-http-server.md)을 브리지 첫 단위에 채택해 PR #11로 병합했다. 로컬과 원격 Swift 6.1.2에서 Core 35개+AppKit 3개+Bridge 15개, 총 53개 테스트와 개발용 패키지 검증을 통과했다. 실제 앱/플러그인 통합과 최소 지원 OS 검증을 뜻하지 않는다.

## 현재 검증 결과

2026-10-28 #22의 최신 원격 결과는 106개 고유 테스트·100 parameterized cases·완료 run 1개다. 종료 코드 0뿐 아니라 발견·완료 수와 완료 run을 확인한다. 일상용 IDEA는 IU-263.7307.44이나 공식 검증은 IU-262.10315.125를 유지하며 263 지원 완료를 주장하지 않는다. #27의 실제 여섯 시나리오·동시 실행·정확 탭 복귀, #29 저장/설정 전체 검증은 미완료다.

위치 계산 7개와 실제 AppKit 창 3개 테스트가 통과했다. 전면 앱 유지, 숨김 후 재표시, 화면 밖 위치에서 복구를 자동 검증했고 개발용 앱 패키지를 생성·실행했다. 메뉴 항목은 구현했으며 실제 메뉴 클릭과 드래그·전체 화면·모니터 제거·VoiceOver는 수동 확인이 남아 있다. [검증 기록](verification/m0-panel.md)을 따른다.

## 통과 기준

- [ ] 명시적인 클릭 전에는 사용 중인 앱의 키보드 포커스 유지
- [ ] 메뉴에서 숨긴 패널과 화면 밖 위치 복구
- [ ] 테스트 취소·실행 0개·결과 누락을 성공으로 표시하지 않음
- [ ] 요청한 프로젝트·실행 결과로만 이동하고 없는 결과는 이유 표시
- [ ] 인증 실패와 연결 폐기 처리, 앱 재시작 후 상태 재동기화
- [x] 첫 패널의 OS·IDE·도구 버전, 재현 절차, 자동 검증 결과와 미검증 항목 기록

M0의 브리지 검증을 위해 DEV-04의 OpenAPI·공통 fixture 10개·Swift 상태 환원기·서버 snapshot/API와 Kotlin 클라이언트를 앞당겨 병합했다. 저장·보존 기간·실제 앱/IDE 연결이 남아 있어 M1 게이트나 DEV-04 전체를 완료로 표시하지 않는다. 이후 반복 단위는 [연속 실행 계획](../tasks/continuous-plan.md)에 기록한다.

M0 결과에 따라 API와 지원 범위를 조정하고 ADR에 근거를 남긴다. M0가 통과하면 M1에서 상태 처리·저장·플러그인·캐릭터 UI를 연결한다. M2에서 선반·접근성·성능을 검증하고 M3에서 서명·공증·설치 검증과 배포를 진행한다. 각 단계의 상태는 실제 증거를 확보한 뒤 갱신한다.
