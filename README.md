# Sidekick

macOS 화면 가장자리에 머무르며 개발 상태를 보여주고, 필요한 작업으로 돌아가도록 돕는 데스크톱 동반자 프로젝트.

기존 프로젝트 작업명은 **pr**이며, 현재 폴더와 제품 가칭은 **Sidekick**이다. 최종 공개 제품명은 아직 정하지 않았다.

## 현재 상태

2026-10-22 재개 기준, M0의 첫 macOS 패널 초기 구성을 구현하고 [PR #4](https://github.com/H1pal/Sidekick/pull/4)를 `develop`에 병합했다(`4716c16`). 64pt 패널, 메뉴 바의 숨김·표시·위치 복구·종료, 화면 변경 시 위치 제한이 동작한다. 위치 계산 7개와 실제 AppKit 창 동작 3개 테스트, 포맷 검사와 빌드가 통과했다. 개발용 앱 패키지도 실행했다.

계약·상태 기반 [PR #5](https://github.com/H1pal/Sidekick/pull/5)와 IDEA 플러그인 [PR #7](https://github.com/H1pal/Sidekick/pull/7)에 이어, 인증된 loopback 브리지 [PR #11](https://github.com/H1pal/Sidekick/pull/11)을 `develop`에 병합했다(`78be765`). 브리지는 health·Bearer 인증·Keychain·discovery의 라이브러리 구현이며 로컬과 원격 Swift 6.1.2에서 53개 테스트를 통과했다. 앱은 아직 브리지를 시작하지 않으며 세션·이벤트·결과 명령과 IDEA 네트워크 연결은 미구현이다.

[#8 Kotlin wire 계약](https://github.com/H1pal/Sidekick/issues/8)은 로컬 47개 테스트·Plugin Verifier·공식 IDEA SDK 검증 후 [PR #13](https://github.com/H1pal/Sidekick/pull/13)의 최신 원격 CI와 독립 리뷰를 통과해 `develop`에 병합했다(`debdbe3`). [#12 날짜 검증 수정](https://github.com/H1pal/Sidekick/issues/12)도 [PR #17](https://github.com/H1pal/Sidekick/pull/17)로 먼저 병합했다(`5c6a46e`). 양쪽은 같은 proleptic Gregorian 달력을 사용하며 통합 Swift Core 39개+AppKit 3개+Bridge 15개, 총 57개 검사를 통과했다. 원본 작업 폴더는 소스·Git·기존 refs를 영구 보존한 뒤 `develop` `debdbe3`까지 ff-only 동기화했다. 실제 루트에서도 Swift 57개·플러그인 47개·개발용 패키지와 서명 검증이 통과했다. [#14 세션 API](https://github.com/H1pal/Sidekick/issues/14)와 [#15 IDEA 클라이언트](https://github.com/H1pal/Sidekick/issues/15)는 별도 worktree에서 구현 중이며 상세 근거는 [실행 기록](tasks/execution-log.md)에 남긴다.

실제 JUnit GUI 6개 시나리오·정확한 결과 복귀, 드래그·전체 화면·물리 모니터 제거·VoiceOver 검증은 남아 있다. DEV-01 전체와 M0를 완료로 표시하지 않는다. 개발부터 실제 배포까지 [연속 실행 계획](tasks/continuous-plan.md)에 따라 이어가며 검증 근거와 질문을 [실행 기록](tasks/execution-log.md)에 남긴다.

## 핵심 경험

1. IntelliJ IDEA에서 연결할 프로젝트를 선택한다.
2. 로컬 JUnit 테스트를 실행하면 작은 캐릭터가 실행 상태를 표시한다.
3. 다른 앱을 사용하는 동안에도 테스트 종료 결과를 배지로 확인한다.
4. 결과를 클릭하면 해당 프로젝트의 정확한 실행 결과로 돌아간다.
5. 프로젝트 선반에서 문서와 로컬 개발 서버의 바로가기를 연다.

## 첫 MVP

- 기본 캐릭터 1개와 대기·실행·성공·실패 표현
- 취소·결과 미확정·연결 끊김을 구분하는 설명과 배지
- IDEA 자체 JUnit 실행 경로 1개와 실행별 결과 화면 복귀
- 프로젝트별 이벤트 구분 및 표시 프로젝트 선택
- 프로젝트별 HTTP/HTTPS 바로가기 최대 10개
- 위치·크기·숨기기·동작 줄이기와 로컬 설정 저장
- 연결 해제와 로컬 데이터 초기화

시작 시 실행은 P1 후속 개선이다. AI 대화, 임의 명령 실행, 클라우드 동기화, 공개 마켓, 원격 개발 및 Gradle 위임 실행은 첫 MVP 범위에 포함하지 않는다.

## 설계 기준

기존 명세는 macOS 앱, IntelliJ 플러그인, 인증된 로컬 통신으로 구성한다. 외형·연동·동작의 책임을 분리하며, 지원 버전과 세부 라이브러리는 기술 검증 후 확정한다.

사용자가 클릭하기 전에는 편집 포커스를 빼앗지 않는다. 취소·결과 누락을 성공으로 표시하지 않고, 프로젝트와 실행을 혼동하지 않는다. 코드·환경변수·전체 경로·원문 콘솔 로그는 수집하지 않는다.

## 문서

기획과 명세의 기준은 [Notion 프로젝트 문서 허브](https://app.notion.com/p/3fd925cab09c818180b8ebe4d8557495)다. 문서는 2026-10-19 FaFREa 계정의 SideKick 워크스페이스로 이전했다. 이 README는 v0.1의 요약이며 자동 동기화되지 않는다.

| 문서 | 내용 |
| --- | --- |
| [프로젝트 기획서](https://app.notion.com/p/3fd925cab09c81dc9497d934e405e416) | 사용자, MVP, 제품 가설 |
| [기능 명세서](https://app.notion.com/p/3fd925cab09c815ebca6ef6e433d5896) | F-01~10, 예외, 수용 기준 |
| [UX 명세](https://app.notion.com/p/3fd925cab09c812fa85fc867279a7276) | 화면, 인터랙션, 접근성 |
| [아키텍처·데이터·보안](https://app.notion.com/p/3fd925cab09c812095bbe5bf6b56315f) | 구성, 저장, 연결 수명주기 |
| [API·이벤트 계약](https://app.notion.com/p/3fd925cab09c81f880f5d6cc4ad750e2) | 로컬 통신, 이벤트, 명령 |
| [테스트·수용 기준](https://app.notion.com/p/3fd925cab09c8197a887d0995eb679db) | 기능 검증, 성능, 출시 조건 |
| [개발·배포 계획](https://app.notion.com/p/3fd925cab09c8124a33ed2ff2432382d) | M0~M3, 개발 의존성, 배포 |
| [결정·리스크·참고 자료](https://app.notion.com/p/3fd925cab09c81659da6ca4cbdd37908) | ADR, 미확정 사항, 참고 사례 |

현재 Notion 커넥터는 이전 계정에 연결되어 새 허브를 읽을 수 없다. 이번 로드맵·진행 상태는 로컬 문서에 반영했으며, Notion 갱신은 올바른 워크스페이스 연결 후 수행한다.

- [전체 로드맵](docs/roadmap.md) · [개발 준비 점검](docs/readiness.md)
- [M0 기술 검증 계획](docs/m0-plan.md) · [구현 계획](tasks/plan.md) · [작업 목록](tasks/todo.md)
- [연속 실행 계획](tasks/continuous-plan.md) · [실행 기록·질문](tasks/execution-log.md) · [과거 내보내기 기준](docs/reference/baseline.md)
- [첫 패널 검증 결과와 수동 체크리스트](docs/verification/m0-panel.md)
- [하위 에이전트 구성](docs/subagents.md) · [공통 운영 지침](AGENTS.md)

## 로컬 실행

Xcode와 Command Line Tools가 있는 macOS의 로그인된 데스크톱 세션에서 실행한다. AppKit 테스트는 실제 창을 잠깐 표시하므로 GUI 세션이 필요하다.

```sh
cd /Users/gmlvkf282/Desktop/Sidekick
./scripts/check.sh
./scripts/package-dev.sh
open -g "build/Sidekick Dev.app"
```

화면 오른쪽 아래의 발바닥은 임시 외형이다. 메뉴 막대의 발바닥에서 동반자 숨기기·보이기, 기본 위치로 복구, Sidekick 종료를 선택할 수 있다. 현재는 IDEA 미연결 상태만 표시한다. 위치와 숨김 상태는 아직 저장하지 않는다.

패키지는 로컬 개발용 ad-hoc 서명이며 공개 배포용 공증을 받지 않았다. 빌드 결과는 `apps/macos/.build`와 `build/`에 생성한다. 필요하면 `SIDEKICK_BUILD_PATH`로 Swift 빌드 경로를 지정할 수 있다.
