# Sidekick 연속 실행 기록

이 기록은 [연속 실행 계획](continuous-plan.md)과 [작업 목록](todo.md)의 근거다. 구현·자동 검사·실제 앱/IDE 실행·수동 검증·배포를 구분한다. 검사하지 않은 기능은 완료로 표시하지 않는다.

## 2026-10-21 / 반복 01 / 장기 작업 착수

사용자 지시: 개발과 실제 배포가 끝날 때까지 작업을 반복하며·모호하거나 확인이 필요한 사항은 질문한다. 부모는 장기 목표를 활성 상태로 두고 독립된 개발 작업을 위임했다.

| 항목 | 상태와 근거 |
| --- | --- |
| DEV-01a/b | 기존 구현·자동 검증 완료. 위치 7개와 AppKit 3개·빌드/포맷·개발용 패키지 실행은 [패널 검증 기록](../docs/verification/m0-panel.md) 참고 |
| DEV-01c | 실제 메뉴·입력·드래그·전체 화면·모니터 제거·VoiceOver 검증 대기 |
| DEV-02 / RUN-01 | dev_worker에 IDEA 플러그인·JUnit 재현 프로젝트·검사 스크립트 작업 배정. 결과 수신 전이므로 진행 중 |
| DEV-03 선행 기반·DEV-04 일부 / RUN-02 | 상태 작업 담당에 Swift Core 모델/환원기·OpenAPI·공통 fixture 배정. 구현·테스트 결과 수신 전이므로 진행 중 |
| M0·M1 | 게이트 미통과. 선행 계약 작업 착수로 게이트를 완료 처리하지 않음 |
| Notion | 이전 계정 연결. 최신 허브 대조·외부 문서 갱신은 수행하지 않음 |

이 반복에서 문서 담당은 계획과 최초 상태를 기록했다. 두 개발 작업의 결과는 아직 이 기록에 완료 증거로 반영하지 않았다.

### 배포 준비에서 확인한 결과

아래 CLI·커넥터 결과는 부모 에이전트가 전달한 2026-10-21 실측이다. 문서 담당은 해당 계정 명령을 재실행하지 않았다.

| 확인 | 결과 | 해석과 후속 |
| --- | --- | --- |
| 제한된 샌드박스의 `gh auth status` | 초기 invalid token 결과 | 샌드박스 밖 재검증 결과로 정정. 실제 인증 장애로 취급하지 않음 |
| 샌드박스 밖의 `gh auth status` | H1pal keyring 로그인 정상 | GitHub 인증 확인 |
| GitHub 커넥터 `get_profile` | H1pal 정상 | 연결 계정 확인 |
| `gh repo view H1pal/Sidekick` | 기존 PRIVATE 저장소·기본 브랜치 `main`·[저장소](https://github.com/H1pal/Sidekick) | 사용자 지정 대상 확인. 비공개 설정 유지 |
| 로컬 원격 설정 최초 조회 | 원격 없음 | 배포 대상으로 지정된 저장소와 연결하는 작업은 Git 담당의 후속 상태 변경이며·연결/게시 완료로 기록하지 않음 |
| 제한된 샌드박스의 `security find-identity` | 초기 유효 identity 0개 | 샌드박스 밖 재검증 결과로 정정. 모든 Apple 인증서가 없다고 해석하지 않음 |
| 샌드박스 밖의 `security find-identity` | 유효 Apple Development 인증서 1개, Developer ID Application 없음 | 개발용 인증서는 확인. 외부 배포용 Developer ID·공증 준비 대기 |
| 원격 `main` 트리·라이선스 조회 | 기존 파일은 `LICENSE`, MIT License·Copyright (c) 2026 H1pal | 기존 라이선스 보존. 로컬 이력 연결은 Git 담당 후속 |

초기 조회에서 나온 인증 오류와 정정 결과를 함께 남겨 이후 작업에서 같은 오류를 실제 계정 장애로 오해하지 않도록 한다. 토큰·인증서 비밀값은 기록하지 않는다.

### 질문과 결정 기록

| ID | 확인할 사항 | 현재 답변/상태 | 의존 작업 |
| --- | --- | --- | --- |
| Q-01 | 배포 저장소 | 사용자 지정: H1pal/Sidekick. 기존 비공개 저장소 확인·비공개 유지 | DEV-10~12 |
| Q-02 | Apple Developer 계정·Developer ID 인증서·공증 준비 여부 | 사용자 답변 대기. Apple Development 1개 확인, 배포용 Developer ID Application은 없음 | DEV-11·로컬 개발은 계속 |
| Q-03 | 공개 제품명 Sidekick과 자작 기본 캐릭터 사용 허용 | 부모가 사용자에게 비동기 질문한 상태·답변 대기. 현재는 가칭·임시 외형 | DEV-06/10의 이름·자산 확정 |
| Q-04 | Notion SideKick 워크스페이스로 연결 전환 | 미수행·외부 동기화 대기 | DOC-01·로컬 문서 작업은 계속 |

사용자 답변은 받은 시점과 내용을 이 표에 반영한다. 기존 저장소의 공개 범위는 추가 질문이나 임의 변경 대상으로 만들지 않는다.

### 문서와 기준 자료

[내보내기 기준 기록](../docs/reference/baseline.md)에 과거 Notion 내보내기 ZIP의 출처·문서 수·확인 범위를 남겼다. 이 파일은 역사적 기준이며 최신 Notion과 동일하다고 확인한 것이 아니다. API 인증 헤더 예시의 누락된 토큰 표기는 내보내기 결함으로 구분하며·인증 생략의 근거로 쓰지 않는다.

### 로컬 HTTP 서버 후보

부모가 공식 소스를 조사해 FlyingFox 0.27.1을 DEV-03의 임시 후보로 지정했다. [ADR-001](../docs/adr/001-local-http-server.md)에 비교 이유와 검증 전 상태를 기록했다. 실제 loopback bind·인증·본문 제한·종료/재시작 검사가 완료되기 전에는 최종 선택이나 통합 검증 통과로 표시하지 않는다.

### 다음 인계

1. RUN-01/02 담당 결과에서 변경 파일·검사 명령·결과·실제 실행 여부와 미검증 항목을 수신한다.
2. 공통 식별자·상태·계약 차이를 조정하고 RUN-03의 인증된 연결을 좁혀 구현한다.
3. 배포 준비 질문 답변과 Developer ID·공증 준비 결과를 반영한다. 준비된 GitHub 대상 연결은 Git 담당이 순차 수행한다.
4. 완료 증거가 있는 항목만 작업 목록에 반영하고·검토·커밋 후 다음 단위를 이어간다.

## 이후 반복의 기록 항목

다음 기록에는 날짜/작업 ID·목표와 의존성·변경 파일·자동 검사 명령·결과·실제 실행/수동 검증·미검증과 질문·관련 커밋·다음 단위를 남긴다. 배포 단계에서는 실제 URL·태그·commit·체크섬·다운로드/설치·롤백 근거를 추가한다.

## 2026-10-21 / 브랜치 규칙 채택

사용자가 main=production, develop=staging과 이슈 1:1 작업 브랜치·PR·리뷰·필요 수정·검증·병합 흐름을 지정했다. [Git 작업 규칙](../docs/git-workflow.md)과 AGENTS·git_manager 역할에 반영했다. 통상적인 해당 흐름은 승인되어 있으며 CI 통과·독립 리뷰·main 출시 게이트는 유지한다.

실제 이슈 [#1](https://github.com/H1pal/Sidekick/issues/1), [#2](https://github.com/H1pal/Sidekick/issues/2), [#3](https://github.com/H1pal/Sidekick/issues/3)은 생성 완료다. 대응 브랜치는 `feature/#1-m0-panel-bootstrap`, `feature/#2-idea-junit-result-navigation`, `feature/#3-bridge-run-contract-state`이며 아직 생성하지 않았다. release는 semver 이름과 실제 이슈의 1:1 문서 매핑 예외를 둔다.

현재 쓰기 중인 체크아웃에서는 checkout·stage·commit·merge를 금지한다. 후속 Git 배정안은 깨끗한 별도 통합 체크아웃에서 원격 main 기준 develop/#1 구성, 기존 로컬 커밋 이력의 일반 merge 보존, 이후 #2/#3 파일 범위 분리다. 이 기록은 실행 완료 증거가 아니다. 기존 MIT LICENSE·PRIVATE 설정을 보존하고 보호 설정은 변경하지 않는다.

## 2026-10-21 / 이슈 #1 초기 통합 준비

공유 개발 체크아웃은 수정하지 않고 별도 통합 clone을 만들었다. 원격 `main`의 초기 커밋 `cb201cda`에서 `develop`을 생성·게시하고 `feature/#1-m0-panel-bootstrap`을 만들었다. 일반 merge `761f8e8`로 기존 로컬 `bb0edb9`까지의 네 커밋을 연결했다. 양쪽 초기 이력의 ancestry와 원격 MIT LICENSE의 바이트 동일성을 확인했다. `main`과 PRIVATE·보호 설정은 변경하지 않았다.

이 clone에서 위치 7개·실제 AppKit 3개, 포맷·앱 빌드와 개발용 패키지 검사가 통과했다. TOML 4개, 로컬 문서 링크, workflow YAML, 유효·무효 브랜치/PR 대상 17개 조합을 확인했다. 브랜치·CI 운영은 [Git 작업 규칙](../docs/git-workflow.md)을 따른다. 원격 CI와 독립 리뷰·PR 병합은 후속 증거가 필요하다.

#2의 IDEA 플러그인·샘플과 #3의 계약·상태 처리 미커밋 파일은 이 통합에 복사하지 않았다. 담당자의 개발과 검증 결과 인계 후 각각의 브랜치에 반영한다. 이 초기 통합은 M0 또는 실제 배포 완료가 아니다.
