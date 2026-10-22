# ADR-001: 로컬 HTTP 서버 후보 검증

최초 작성: 2026-10-21 · 갱신: 2026-10-22 · 상태: FlyingFox TCP 검증 탈락, SwiftNIO 브리지 첫 단위 채택·PR #11 병합 · 대상: M0 DEV-03

## 맥락과 최초 후보

IDEA 플러그인과 macOS 앱은 인증된 loopback HTTP로 통신한다. 직접 HTTP 파서를 구현하지 않고, 작은 서버 범위와 Swift 동시성 모델에 맞는 라이브러리를 검증한다.

최초 후보는 FlyingFox 0.27.1, 태그 commit `4e246d3fb515bd2069e5c169abdc75808b90548f`였다. 실제 TCP 검사에서 조기 본문 거절 후 연결 종료 기준을 충족하지 못해 이번 후보에서 제외했다. 아래 초기 선정 이유는 결정 이력으로 보존한다. SwiftNIO 2.104.0은 아래 보안·TCP·CI 검증을 통과해 브리지 첫 단위에 채택했다. 제품 전체 통합과 지원 OS 검증은 별도다.

## 초기 선정 이유와 대안

FlyingFox는 MIT 라이선스이며, 해당 Package.swift는 Swift 6·macOS 10.15 이상과 외부 패키지 의존성 없는 구성을 선언한다. 이는 라이브러리의 선언이며 Sidekick의 최소 지원 OS 검증 결과가 아니다. actor 기반 `HTTPServer(address: SocketAddress)`와 비동기 요청 처리, 포트 0 bind 후 `listeningAddress` 조회, streaming body와 graceful stop을 검토 대상으로 삼는다.

Hummingbird는 Apache-2.0·NIO 기반의 더 넓은 서버 기능을 제공하는 후보지만 현재의 작은 loopback 서버 범위보다 구성이 크다. SwiftNIO를 직접 사용하면 HTTP pipeline 구성을 추가로 담당해야 한다. FlyingFox의 TCP 검증 실패 이후 부모는 SwiftNIO의 NIOHTTP1·NIOPosix 대안 검증을 승인했다. 당시 SwiftNIO 2.104.0 후보의 초기 3개·브리지 13개 테스트 기록은 과거 이력이다. 임시 작업 공간 소실 후 소스를 복구하고 아래의 53개 전체 검사와 원격 CI를 새로 실행했다. swift-collections는 CI Swift 6.1.2 호환 조건을 위해 1.2.1로 고정했다. FlyingFox를 직접 fork하거나 HTTP 파서를 자체 구현하는 방향은 채택하지 않는다.

## TCP 검증 결과와 탈락 근거

2026-10-22 부모가 raw TCP 검사와 당시 재현 로그 `/private/tmp/sidekick-ff-probe.log`(후속 재개 시 임시 파일 소실 확인)를 직접 확인해 전달한 결과다. 문서 담당은 검사를 재실행하지 않았다.

1. `replaySize = 0`, `Content-Length: 1000000`인 요청에서 헤더만 보내면 `413`과 `Connection: close`를 수신했다.
2. 같은 연결에서 미소비 본문에 해당하는 바이트를 GET 요청 형태로 전송하자 서버가 두 번째 HTTP 413 응답(72 bytes)을 보냈다.
3. 조기 413 이후 서버가 연결을 종료하지 않고 남은 본문 바이트를 새 요청으로 해석한 것이다. 오류 응답 헤더만으로 실제 연결 종료가 보장되지 않았다.

부모의 공식 소스 확인에 따르면 해당 버전의 `HTTPServer.handleConnection`은 응답 송신 후 요청의 `shouldKeepAlive`를 기준으로 연결을 유지하며 응답의 `Connection: close`를 종료 조건으로 처리하지 않는다. 공개 API로 개별 연결을 닫을 수 없어 애플리케이션 수준에서 필요한 종료를 강제할 수 없었다.

판정 기준은 작은 로컬 서버라는 설명이나 API 존재 여부가 아니라, 초과 본문을 조기에 거절한 뒤 실제 연결이 종료되고 남은 바이트가 새 요청으로 처리되지 않는 것이다. 이 결과는 해당 버전·설정이 Sidekick 수용 기준을 충족하지 못했다는 판단이며 다른 버전이나 사용 범위 전체의 평가로 확대하지 않는다. NIOHTTP1·NIOPosix 대안도 같은 실제 TCP 경계 검사와 기존 인증·본문 제한·재시작 조건으로 검증했으며 아래에 결과를 기록한다.

## 채택한 첫 구현 단위와 근거

[PR #11](https://github.com/H1pal/Sidekick/pull/11) head `ce4bd8f`를 검증하고 develop `78be765c1972e87c2617f04969d78dacb7f014d4`로 병합했다. 로컬 Swift 6.4와 원격 Swift 6.1.2/macOS 15에서 Core 35개+AppKit 3개+Bridge 15개, 총 53개 테스트·린트·앱 빌드·개발용 ad-hoc 패키지 검증이 통과했다. 문서 담당은 제품 검사를 재실행하지 않고 영구 로그와 부모의 병합 결과를 확인했다.

- 실제 bind는 `127.0.0.1:0`이며 할당 주소·포트를 검증한 뒤 discovery를 게시한다.
- 정상 파싱된 모든 경로에서 Bearer 인증을 먼저 확인한다. 빈/누락/오류 토큰과 폐기 중이던 조회도 거절한다. Host는 실제 loopback 주소·포트와 같아야 하며 Origin과 OPTIONS를 거절한다.
- 256-bit 난수 토큰은 Keychain actor에 저장하고 해시 속성의 match-one 조회 후 값을 비교한다. 격리된 UUID 테스트 서비스에서 가짜 자격 증명의 add/read/revoke를 확인했으며 기존 사용자 자격 증명을 읽지 않았다.
- 64KiB 스트리밍 상한, 큰 Content-Length 헤더와 미완성 초과 chunked 본문에서 조기 413 후 실제 소켓 종료를 확인했다. 비인증 큰 요청은 본문을 기다리지 않고 401로 종료한다.
- 연결별 초당 20개·burst 40 제한을 주입한 monotonic clock과 실제 HTTP 429/Retry-After·회복으로 검증했다.
- discovery는 symlink 경로를 거절하고 소유 디렉터리 0700·파일 0600·원자적 게시를 적용한다. 파일에는 port/server_instance_id/protocol_version만 쓴다. 종료 시 다른 서버 소유 파일을 보존한다.
- 부분 헤더·본문 연결의 종료와 새 server instance/port로 재시작을 검증했다.

소스·검사 근거는 프로젝트의 `.worktrees/bridge/build/proofs/recovery.md`, `check.log`, `package.log`, `source-manifest.json`에 보존한다. 원격 Swift 6.1.2의 53개 통과 로그는 `.sidekick-backups/recovery-20261022T102326Z/pr11-macos-ci.log`다. 이 파일들은 Git에 포함하지 않는 로컬 증거이며 PR·commit을 병행해 기록한다.

| 의존성 | 고정 버전 | 검증한 revision |
| --- | --- | --- |
| swift-nio | 2.104.0 | `6db9d9abd92ad7399b8a564cafbb87d3507245fa` |
| swift-collections | 1.2.1 | `8c0c0a8b49e080e54e5e328cc552821ff07cd341` |
| swift-atomics | 1.3.1 | `0442cb5a3f98ab802acb777929fdb446bda11a34` |
| swift-system | 1.8.1 | `869129b7bf4ecc57b97d0193ad29690ca2134750` |

정확한 의존성은 `apps/macos/Package.resolved`, 원문 라이선스와 고지는 루트 `THIRD_PARTY_NOTICES.md`에 포함한다. 앱이 실제 브리지를 링크하는 단계에서 배포 번들에도 고지를 포함해야 한다.

## 남은 통합·보강 검증

첫 단위의 유일한 엔드포인트는 인증된 GET `/v1/health`다. 기존 앱은 아직 `SidekickBridge`를 링크하거나 시작하지 않는다.

- [ ] #14: 세션·heartbeat·snapshot·event API, 소유권·등록 멱등성·stale 표시와 세션 만료 구분·원자적 배치·재시작 410 검증
- [ ] #15: IDEA PasswordSafe·loopback 클라이언트·응답 제한·오류 분류 검증
- [ ] 요청 시간 제한·동시 연결 상한 보강
- [ ] 앱 시작·명시적 토큰 복사/연결 UI·명령·실제 IDEA 재연결/재동기화
- [ ] 최소 지원 macOS와 실제 앱/IDE E2E·라이선스 번들 포함

Keychain 검증과 서버 라이브러리 채택을 PasswordSafe·세션/이벤트·앱 통합 완료로 해석하지 않는다. 개발용 ad-hoc 패키지는 정식 서명·공증·배포가 아니다.

## 공식 근거

- [FlyingFox 저장소·MIT 라이선스](https://github.com/swhitty/FlyingFox/tree/0.27.1)
- [0.27.1 Package.swift](https://raw.githubusercontent.com/swhitty/FlyingFox/0.27.1/Package.swift)
- [HTTPServer.swift](https://github.com/swhitty/FlyingFox/blob/0.27.1/FlyingFox/Sources/HTTPServer.swift)와 [HTTPRequest.swift](https://github.com/swhitty/FlyingFox/blob/0.27.1/FlyingFox/Sources/HTTPRequest.swift)
- [Hummingbird](https://github.com/hummingbird-project/hummingbird)·[SwiftNIO](https://github.com/apple/swift-nio)

후속 상태는 [연속 실행 계획](../../tasks/continuous-plan.md)과 [실행 기록](../../tasks/execution-log.md)에 남긴다.
