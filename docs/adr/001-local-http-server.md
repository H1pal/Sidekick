# ADR-001: 로컬 HTTP 서버 후보 검증

최초 작성: 2026-10-21 · 갱신: 2026-10-22 · 상태: FlyingFox TCP 검증 탈락, SwiftNIO 대안 검증 중 · 대상: M0 DEV-03

## 맥락과 최초 후보

IDEA 플러그인과 macOS 앱은 인증된 loopback HTTP로 통신한다. 직접 HTTP 파서를 구현하지 않고, 작은 서버 범위와 Swift 동시성 모델에 맞는 라이브러리를 검증한다.

최초 후보는 FlyingFox 0.27.1, 태그 commit `4e246d3fb515bd2069e5c169abdc75808b90548f`였다. 실제 TCP 검사에서 조기 본문 거절 후 연결 종료 기준을 충족하지 못해 이번 후보에서 제외했다. 아래 초기 선정 이유는 결정 이력으로 보존한다. 현재 SwiftNIO 2.104.0을 후보로 검증 중이며 최종 채택과 제품 통합 검증은 확정 전이다.

## 초기 선정 이유와 대안

FlyingFox는 MIT 라이선스이며, 해당 Package.swift는 Swift 6·macOS 10.15 이상과 외부 패키지 의존성 없는 구성을 선언한다. 이는 라이브러리의 선언이며 Sidekick의 최소 지원 OS 검증 결과가 아니다. actor 기반 `HTTPServer(address: SocketAddress)`와 비동기 요청 처리, 포트 0 bind 후 `listeningAddress` 조회, streaming body와 graceful stop을 검토 대상으로 삼는다.

Hummingbird는 Apache-2.0·NIO 기반의 더 넓은 서버 기능을 제공하는 후보지만 현재의 작은 loopback 서버 범위보다 구성이 크다. SwiftNIO를 직접 사용하면 HTTP pipeline 구성을 추가로 담당해야 한다. FlyingFox의 TCP 검증 실패 이후 부모는 SwiftNIO의 NIOHTTP1·NIOPosix 대안 검증을 승인했다. 현재 후보 버전은 SwiftNIO 2.104.0이며 로컬 초기 검사 3개에 이어 브리지 로컬 테스트 13개가 통과했다. swift-collections는 CI Swift 6.1.2 호환 조건을 위해 1.2.1로 고정해 검증 중이다. 이는 전체 TCP 경계·인증·본문 제한·재연결·CI 검증 완료를 뜻하지 않는다. FlyingFox를 직접 fork하거나 HTTP 파서를 자체 구현하는 방향은 채택하지 않는다.

## TCP 검증 결과와 탈락 근거

2026-10-22 부모가 raw TCP 검사와 당시 재현 로그 `/private/tmp/sidekick-ff-probe.log`(후속 재개 시 임시 파일 소실 확인)를 직접 확인해 전달한 결과다. 문서 담당은 검사를 재실행하지 않았다.

1. `replaySize = 0`, `Content-Length: 1000000`인 요청에서 헤더만 보내면 `413`과 `Connection: close`를 수신했다.
2. 같은 연결에서 미소비 본문에 해당하는 바이트를 GET 요청 형태로 전송하자 서버가 두 번째 HTTP 413 응답(72 bytes)을 보냈다.
3. 조기 413 이후 서버가 연결을 종료하지 않고 남은 본문 바이트를 새 요청으로 해석한 것이다. 오류 응답 헤더만으로 실제 연결 종료가 보장되지 않았다.

부모의 공식 소스 확인에 따르면 해당 버전의 `HTTPServer.handleConnection`은 응답 송신 후 요청의 `shouldKeepAlive`를 기준으로 연결을 유지하며 응답의 `Connection: close`를 종료 조건으로 처리하지 않는다. 공개 API로 개별 연결을 닫을 수 없어 애플리케이션 수준에서 필요한 종료를 강제할 수 없었다.

판정 기준은 작은 로컬 서버라는 설명이나 API 존재 여부가 아니라, 초과 본문을 조기에 거절한 뒤 실제 연결이 종료되고 남은 바이트가 새 요청으로 처리되지 않는 것이다. 이 결과는 해당 버전·설정이 Sidekick 수용 기준을 충족하지 못했다는 판단이며 다른 버전이나 사용 범위 전체의 평가로 확대하지 않는다. NIOHTTP1·NIOPosix 대안도 같은 실제 TCP 경계 검사와 기존 인증·본문 제한·재시작 조건을 검증한 뒤 확정한다.

## 확정 전 검증

- [ ] loopback 주소로만 bind하고 실제 리스닝 주소·할당 포트를 확인
- [ ] 빈 토큰·무토큰·틀린 토큰 거절과 연결별 토큰 폐기 확인
- [ ] streaming body를 읽는 동안 64KiB 제한을 적용하고 초과 요청 거절
- [ ] 요청/배치 제한과 잘못된 JSON·계약 버전 오류 처리
- [ ] 정상 종료·앱 재시작·포트 변경·플러그인 재연결/재동기화 확인
- [ ] Swift 6 빌드·자동 테스트·실제 앱/플러그인 통합 결과 기록
- [ ] 라이선스 고지와 검증한 의존성 revision 기록

Keychain/PasswordSafe 저장과 토큰 수명주기는 별도 구현·검증이 필요하다. 라이브러리 선택만으로 인증·본문 제한·재연결을 제공한다고 간주하지 않는다.

## 공식 근거

- [FlyingFox 저장소·MIT 라이선스](https://github.com/swhitty/FlyingFox/tree/0.27.1)
- [0.27.1 Package.swift](https://raw.githubusercontent.com/swhitty/FlyingFox/0.27.1/Package.swift)
- [HTTPServer.swift](https://github.com/swhitty/FlyingFox/blob/0.27.1/FlyingFox/Sources/HTTPServer.swift)와 [HTTPRequest.swift](https://github.com/swhitty/FlyingFox/blob/0.27.1/FlyingFox/Sources/HTTPRequest.swift)
- [Hummingbird](https://github.com/hummingbird-project/hummingbird)·[SwiftNIO](https://github.com/apple/swift-nio)

후속 상태는 [연속 실행 계획](../../tasks/continuous-plan.md)과 [실행 기록](../../tasks/execution-log.md)에 남긴다.
