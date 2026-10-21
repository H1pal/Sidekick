# ADR-001: 로컬 HTTP 서버 임시 후보

날짜: 2026-10-21 · 상태: 제안, 구현·통합 검증 전 · 대상: M0 DEV-03

## 맥락과 임시 선택

IDEA 플러그인과 macOS 앱은 인증된 loopback HTTP로 통신한다. 직접 HTTP 파서를 구현하지 않고, 작은 서버 범위와 Swift 동시성 모델에 맞는 라이브러리를 검증한다.

부모의 공식 소스 조사에 따라 FlyingFox 0.27.1을 임시 후보로 둔다. 확인한 태그 commit은 `4e246d3fb515bd2069e5c169abdc75808b90548f`다. 실제 패키지 고정과 통합 검사 결과는 개발 담당 인계 후 기록한다. 이 ADR은 의존성 추가나 제품 동작 검증 완료의 증거가 아니다.

## 선택 이유와 대안

FlyingFox는 MIT 라이선스이며, 해당 Package.swift는 Swift 6·macOS 10.15 이상과 외부 패키지 의존성 없는 구성을 선언한다. 이는 라이브러리의 선언이며 Sidekick의 최소 지원 OS 검증 결과가 아니다. actor 기반 `HTTPServer(address: SocketAddress)`와 비동기 요청 처리, 포트 0 bind 후 `listeningAddress` 조회, streaming body와 graceful stop을 검토 대상으로 삼는다.

Hummingbird는 Apache-2.0·NIO 기반의 더 넓은 서버 기능을 제공하는 후보지만 현재의 작은 loopback 서버 범위보다 구성이 크다. SwiftNIO를 직접 사용하면 HTTP pipeline 구성을 추가로 담당해야 한다. 현재는 FlyingFox를 먼저 검증하되, 수용 기준을 충족하지 못하면 대안을 재평가한다.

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
