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

## 2026-10-22 / 반복 02 / 재개와 리뷰 수정

사용자 재개 후 부모가 `ordinaryUsageAllowed = true`를 확인했다. 기존 사용 한도에 따른 일시중단 이후 작업을 이어간다. 목표 도구에 남은 `usageLimited`는 기존 일시중단 상태의 표시이며, 이 기록에서 새 목표 상태를 만들거나 변경하지 않았다. 아래 결과는 부모가 전달한 검증 근거이며 문서 담당이 제품 검사를 재실행한 것은 아니다.

| 작업 | 확인된 증거 | 현재 상태·소유권 |
| --- | --- | --- |
| #1 초기 구성 | [PR #4](https://github.com/H1pal/Sidekick/pull/4) → develop MERGED, `4716c16`; macOS 15·Xcode 16.4·Swift 6.1.2 CI 10개 테스트 통과 | 통합 완료. 원격 main은 LICENSE만 유지, PRIVATE 보존. M0 전체·정식 배포 완료는 아님 |
| #3 계약·상태 | `/private/tmp/sidekick-state`, `feature/#3-bridge-run-contract-state`, [Draft PR #5](https://github.com/H1pal/Sidekick/pull/5) 원래 head `fde0124`: Core 31개+AppKit 3개·빌드/린트, Schema 15개+fixture 7개+negative 12개 통과 | 독립 리뷰의 중요 사항 2개: Unicode 정규화에 따른 body 변경·중복 판정, Unicode 분수형 숫자 허용. dev_worker_state 수정 중. 수정 후 결과는 아직 기록하지 않음 |
| #2 IDEA 플러그인 | `/private/tmp/sidekick-plugin`, `feature/#2-idea-junit-result-navigation`, 미커밋. 기존 테스트 21개·빌드/구조 검사·Verifier Compatible(IU-262.10315.125)·샌드박스 플러그인 로딩 확인 | 완료 51개 이후 장기 실행 handle/snapshot이 사라지는 50개 제한 문제와 로컬 IDE 경로에 의존한 CI 제약을 dev_worker가 수정 중. 실제 JUnit GUI 6개·결과 복귀는 미검증 |

원본 `/Users/gmlvkf282/Desktop/Sidekick`의 미커밋 snapshot은 보존하며 위 worktree와 아직 동기화하지 않았다. 위 수치는 수정 전 검증 범위다. 후속 artifact·테스트 결과를 받기 전 새 통과 수나 완료 상태로 갱신하지 않는다.

다음 단위는 리뷰 수정 재검증과 API 브리지 통합 준비다. Apple 배포 준비·Sidekick 이름/캐릭터 질문은 답변 대기를 유지하며 중복 질문하지 않는다. Notion 동기화도 기존 대기 상태다.

## 2026-10-22 / 반복 03 / 계약 통합과 HTTP 후보 재검증

아래는 부모가 전달한 후속 근거다. 문서 담당은 제품 검사를 재실행하지 않았다.

| 작업 | 후속 검증·결과 | 상태 |
| --- | --- | --- |
| #3 계약·상태 | [PR #5](https://github.com/H1pal/Sidekick/pull/5) 최신 head `37d46c9`: Core 35개+AppKit 3개, 전체 린트·빌드·push/PR CI 모두 통과. 독립 리뷰 중요 사항 2개 수정 | develop 병합 완료 `70b9901`. 원본 작업 폴더의 state snapshot은 아직 미동기화 |
| #2 플러그인 | `/private/tmp/sidekick-plugin`: 테스트 25개(회귀 3개 RED→GREEN), 스크립트 probe 4개, 로컬 Verifier Compatible, 공식 SDK 실제 다운로드(`-PideaPath=`)로 빌드·테스트·구조 검사 통과. 부모 독립 리뷰 통과 | git_manager가 PR·Linux CI 준비 중. 실제 JUnit GUI 6개·결과 복귀 완료로 표시하지 않음 |
| #6 인증된 브리지 | [이슈 #6](https://github.com/H1pal/Sidekick/issues/6), `feature/#6-authenticated-loopback-bridge`, `/private/tmp/sidekick-bridge`, develop `70b9901` 기반 | 구현 중. 실제 통합·보안 경계 검사 대기 |

#2의 새 산출물은 35,562 bytes, SHA-256 `03ea29a0f12f9cdd4fb755d736aa79373b617cacd5b51187cc7c4c68703c1025`다. 위 결과는 이전 반복의 수정 전 21개 테스트 기록과 구분한다.

HTTP 서버 후보 FlyingFox 0.27.1은 실제 TCP 검사에서 탈락했다. `replaySize = 0`·Content-Length 1,000,000 헤더에 조기 413/Connection close를 응답한 뒤, 동일 연결의 미소비 본문에 해당하는 GET 바이트에 두 번째 413(72 bytes)을 응답했다. 부모가 당시 로그 `/private/tmp/sidekick-ff-probe.log`(현재 임시 파일 없음)를 직접 확인했고, 공식 소스의 요청 keep-alive 판단과 개별 연결 종료 공개 API 부재를 확인했다. [ADR-001](../docs/adr/001-local-http-server.md)에 판정 원칙·원인·재현 근거를 반영했다.

부모는 직접 fork·자체 HTTP 파서 대신 SwiftNIO의 NIOHTTP1·NIOPosix 대안 검증을 승인했다. 버전은 미확정이며 CI Swift 6.1.2 호환성과 실제 TCP·인증·본문 제한 검증 후 선택한다. main 출시·전체 M0·배포는 완료되지 않았고 Apple 준비 질문도 기존 답변 대기다.

## 2026-10-22 / 반복 04 / 플러그인 병합과 문서 상태 정리

부모가 전달한 최신 상태를 반영했다. 계약·상태 기반 PR #5는 `70b9901`로 develop에 병합됐으며 Core 35개+AppKit 3개와 리뷰 수정 재검증 근거는 반복 03에 남아 있다.

[PR #7](https://github.com/H1pal/Sidekick/pull/7)은 develop에 병합 완료됐다. 최신 head는 `a7b8928`, merge commit은 `78d97de9ad72930fd310a573d6aa3bafb7264d93`다. push/PR의 plugin·macOS·branch policy 6개 검사가 모두 SUCCESS였고 Linux plugin 실행은 각각 4분 07초·4분 44초였다. [독립 리뷰 기록](https://github.com/H1pal/Sidekick/pull/7#issuecomment-6329175601)도 확인 근거다. 플러그인 병합을 실제 JUnit GUI 6개·정확한 결과 복귀 완료로 해석하지 않는다.

[#6](https://github.com/H1pal/Sidekick/issues/6)은 `/private/tmp/sidekick-bridge`, `feature/#6-authenticated-loopback-bridge`에서 구현 중이다. FlyingFox TCP 기준 탈락 이후 SwiftNIO 2.104.0 후보의 로컬 초기 검사 3개가 통과했다. swift-collections 1.2.1을 CI Swift 6.1.2 호환 조건에 맞춰 고정해 검증 중이며 최종 채택·전체 CI·통합 완료는 아니다. 현재 health·인증·Keychain·discovery 첫 구현 단위이고 세션·이벤트·앱 통합은 미구현이다.

원본 `/Users/gmlvkf282/Desktop/Sidekick`은 origin 미설정·`codex/m0-panel`의 미커밋 snapshot으로 보존하며 위 검증 결과와 아직 동기화하지 않았다. 현재 상태 문서의 stale PR·HTTP 후보 표현을 정정했고, 초기 결정·당시 검사 결과는 이력으로 유지했다. Git 담당이 이 문서 변경을 별도 실제 이슈·PR로 통합한 후 배정된 보존 동기화를 진행할 예정이다. main 출시·전체 M0/M1·정식 배포는 완료되지 않았고 Apple 준비·이름/캐릭터·Notion 질문은 기존 대기 상태다.

### 반복 04 후속 인계

[#8 플러그인 wire 계약](https://github.com/H1pal/Sidekick/issues/8)은 실제 이슈와 `feature/#8-plugin-wire-contract`, `/private/tmp/sidekick-plugin-contract`를 구성해 base `78d97de`의 clean 상태에서 dev_worker_contract가 Kotlin wire codec·공통 fixture 7개 소비자 검증에 착수했다. 기존 관찰 결과의 wire 변환·네트워크·세션·실제 GUI는 미구현이다.

#6 브리지는 로컬 테스트 13개가 통과했고, UUID 서비스의 가짜 자격 증명으로 실제 Keychain add/read/revoke, 부분 헤더/본문 열린 상태의 stop 0.016초 이하·restart를 확인했다. 이는 부모가 전달한 로컬 검증 근거이며 최종 전체 검사·CI·세션/이벤트/앱 통합 완료는 아니다.


## 2026-10-22 / 원본 보존과 문서 통합 준비

[#9 문서 동기화](https://github.com/H1pal/Sidekick/issues/9)는 develop `78d97de` 기준 별도 `/private/tmp/sidekick-docs`에서 진행한다. 원본에서 허용 문서·역할 지침 18개를 비교했고 develop과 다른 10개만 통합했다. 역할 설정에는 지속 규칙을 남기고 PR·commit 현황은 이 문서와 Git 작업 규칙에 보존한다.

원본은 `/private/tmp/sidekick-root-backup-20261021T235623Z`에 보존했다. 소스 manifest 63개 항목의 SHA256·권한·symlink 정보, 변경 소스 47개 별도 복제, 전체 `.git` 625개 파일의 바이트·권한 대조가 통과했다. 백업 디렉터리 권한은 0700이며 manifest SHA256은 `9aca907f85205b91b98ac39f0709270273a7c21d7c0ed98d02f21075eee05b8d`다. 설치 스킬 `.agents`와 생성 캐시는 원위치에 보존했고 제품 코드·원본 refs를 변경하지 않았다. 백업은 로컬 임시 경로의 보존본이며 원격 업로드나 원본 동기화를 뜻하지 않는다. #6과 문서 PR 통합 후 별도 배정과 재대조를 거쳐 허용 경로만 동기화한다.

## 2026-10-22 / 임시 작업 공간 소실과 영구 복구

후속 재개에서 이전 `/private/tmp/sidekick-*` 작업 트리·검증 로그·백업 폴더가 존재하지 않음을 직접 확인했다. 이전 단락의 임시 백업 검증은 당시 실행 이력이며 현재 보존 상태의 증거로 사용하지 않는다. 원격 develop의 PR #4/#5/#7과 문서 PR #10의 `5a75aa2`는 남아 있었다. #6/#8 작업 브랜치는 원격에 게시되지 않았으므로 미게시 제품 코드가 복구되었다고 주장하지 않는다.

원본 파일과 refs를 변경하기 전에 프로젝트 내부 `.sidekick-backups/recovery-20261022T102326Z`에 새 보존본을 만들었다. source 63개 항목과 전체 `.git` 625개 항목의 SHA256·파일 권한·symlink를 복제 후 원본과 다시 대조해 일치했다. 백업 상위·디렉터리 권한은 0700이며 소스 manifest SHA256은 `2967f5a0bca34ebe3bf6032f82283e60192e5888b2f2bac3b1fd9afb38f58929`다. `.agents`와 생성 캐시는 원위치에 보존하고 `.env` 파일을 복사하지 않았다. 검증 후 `.git/info/exclude`에 `/.worktrees/`와 `/.sidekick-backups/`만 로컬 등록했다. 원본의 브랜치·소스 변경은 하지 않았다.

원격에서 `.worktrees/integration`을 복구하고 develop `78d97de`를 확인했다. `.worktrees/docs`는 기존 `feature/#9-workflow-docs-sync`의 PR #10 head, `.worktrees/bridge`와 `.worktrees/plugin-contract`는 같은 실제 이슈 #6/#8의 기존 이름을 사용한 develop 기반 clean 작업 트리다. 새 이슈를 중복 생성하지 않았다. 문서 리뷰에서 누락된 기존 CI 운영 설명과 2026-10-21 초기 통합 기록을 원문으로 복원했다. 원본을 최신 코드로 동기화하거나 M0·서명·공증·실제 배포를 완료한 것은 아니다.


## 2026-10-22 / 반복 05 / 영구 복구 검증과 브리지 병합

이 단락은 이전 임시 작업 공간의 결과를 대체할 새 실행 근거다. 앞선 실행 기록은 당시 이력으로 유지한다. `.worktrees/bridge`의 미게시 소스는 이전 에이전트 rollout에 남은 허용 파일의 heredoc·patch 텍스트를 데이터로 읽어 복구했다. 과거 쉘 명령을 통째로 재실행하지 않았고 의존성·원문 라이선스를 새로 대조했다.

| 작업 | 확인한 근거 | 현재 판정 |
| --- | --- | --- |
| #9 문서·역할 운영 | [PR #10](https://github.com/H1pal/Sidekick/pull/10), head `13e5002`의 push/PR/ready-for-review CI 9개 통과·독립 리뷰 | develop `a8e9c1469783649cab74d979eea0e0391053d2d3` 병합. 기존 CI 운영 설명과 초기 통합 실행 기록 보존 |
| #6 브리지 복구 | 로컬 Core 35+AppKit 3+Bridge 15=53개, 린트·빌드·ad-hoc 패키지 성공. 원격 Swift 6.1.2/macOS 15의 실제 53개 통과 로그 확인 | [PR #11](https://github.com/H1pal/Sidekick/pull/11), head `ce4bd8f`, develop merge `78be765c1972e87c2617f04969d78dacb7f014d4`. health·인증·Keychain·discovery 라이브러리 첫 단위 |
| #8 Kotlin wire 계약 | 공통 fixture 7개 직접 소비, 기존 25+계약 22=47개 테스트(실패/오류/skip 0), Plugin Verifier Compatible(IU-262.10315.125), 공식 SDK 모드 47개 통과 | [PR #13](https://github.com/H1pal/Sidekick/pull/13) head `89c91ae`, 원격 CI 대기. 실제 관찰→wire·네트워크·UI는 후속 |
| #12 Gregorian 날짜 수정 | 기존 Foundation 기반 구현의 RED 4개 테스트·14개 issue 재현 후 GREEN. 신규 4개 테스트에 78개 매개변수 사례, Core 39+AppKit 3=42개 후 최신 develop의 Bridge 15개를 포함한 57개 로컬 통과 | 실제 [이슈 #12](https://github.com/H1pal/Sidekick/issues/12), `fix/#12-gregorian-timestamp-validation`, [PR #17](https://github.com/H1pal/Sidekick/pull/17) head `31391db`. 원격 CI·병합 대기 |

#12는 UTC Z·AD 0001~9999의 proleptic Gregorian 달력을 양쪽에서 사용하고 분수초를 변환 없이 원문 보존한다. `1582-10-10`을 허용하고 `1500-02-29`를 거절한다. OpenAPI 스키마 15개·fixture 7개와 Timestamp 유효 13개/무효 26개를 검증했다. 날짜 정합성 수정은 서버 세션/API 구현을 뜻하지 않는다.

새 로컬 검증 증거는 다음 영구 경로에 둔다. 문서 담당은 로그·메타데이터를 읽었으며 제품 테스트를 재실행하지 않았다.

- 브리지: `.worktrees/bridge/build/proofs/recovery.md`, `check.log`, `package.log`, `source-manifest.json`; manifest SHA256 `4427d7db02ffd5ebf48765ed33fb8a06e49a60effe95dd2d7193f0d8311b3e52`
- 원격 브리지 CI: `.sidekick-backups/recovery-20261022T102326Z/pr11-macos-ci.log`
- Kotlin: `.worktrees/plugin-contract/build/proofs/contract-verification.json`과 RED/GREEN·최종 로컬·공식 SDK 로그
- 날짜 수정: `.worktrees/timestamp/build/proofs/timestamp-red.log`, `timestamp-green.log`, `check.log`, `schema.log`

원본 `/Users/gmlvkf282/Desktop/Sidekick`은 영구 백업의 source 63개 SHA/mode/symlink와 전체 Git을 보존·재대조한 뒤 develop `78be765`로 동기화했다. 충돌하는 untracked 39개는 `moved-source`로 이동하고, dirty tracked 8개를 포함한 47개는 `pre-sync-source`에도 이중 보존했다. 기존 `main=21d8d7b`, `codex/m0-panel=bb0edb9` refs와 MIT LICENSE·PRIVATE 설정을 유지했다. 캐시·`.agents`·`.env`·기타 파일은 동기화 대상으로 삼지 않았다.

루트에서 새로 `./scripts/check.sh`(Core 35+AppKit 3+Bridge 15=53개), `./scripts/check-plugin.sh`(25개), `./scripts/package-dev.sh`와 ad-hoc codesign 검증이 모두 성공했고 Git 상태가 clean임을 확인했다. 이는 #12/#8 추가 통합 전 develop 기준이며 후속 57개/47개 결과와 구분한다. 근거는 `.sidekick-backups/recovery-20261022T102326Z/root-sync-verification.md`, `root-sync-result.json`, `root-sync-source-review.json`, `root-check.log`, `root-plugin.log`, `root-package.log`다.

다음 실제 작업은 [#14 세션·이벤트 API](https://github.com/H1pal/Sidekick/issues/14), [#15 IDEA 브리지 클라이언트](https://github.com/H1pal/Sidekick/issues/15) 준비다. #16 문서 작업은 위 복구·검증·병합 상태를 반영한다. 앱의 서버 시작·토큰 복사 UI·명령, SQLite 저장, 실제 JUnit GUI 6개·결과 복귀·성능·수동 하드웨어 검증·정식 서명/공증·실제 배포는 완료되지 않았다. Q-02 Apple 배포 준비·Q-03 이름/자산·Q-04 Notion 연결 질문은 기존 답변 대기이며 추가 답변을 추정하지 않는다.


## 2026-10-22 / 반복 06 / 날짜·wire 계약 최종 통합

앞선 반복 05의 CI 대기 표는 당시 상태로 보존한다. #12 PR #17은 최신 head `31391db`의 push/PR/ready CI·독립 리뷰 후 develop `5c6a46e898739456001bf4843e4b5768e174beb3`로 먼저 병합했다. #8 PR #13은 이 develop을 일반 merge한 head `2757f72`에서 Swift 57개·Kotlin 47개(실패/오류/skip 0)·Verifier를 확인했고 최신 push/PR/ready CI와 독립 리뷰 후 `debdbe32a52eedeabaa9f7b7398a9f550a013af2`로 병합했다. 동결된 Kotlin 7개 source SHA는 통합 후에도 동일하다.

원본 루트도 `debdbe3`까지 ff-only 동기화했다. 실제 루트에서 `./scripts/check.sh`(Core39+AppKit3+Bridge15=57), `./scripts/check-plugin.sh`(47), `./scripts/package-dev.sh`, `codesign --verify --deep --strict`가 모두 성공했다. Git 상태 clean, 기존 `main=21d8d7b`/`codex/m0-panel=bb0edb9` refs와 MIT LICENSE는 유지했다. 초기 영구 backup/source63·전체Git625·moved-source39·pre-sync-source47은 보존한다. 최종 근거는 `.sidekick-backups/recovery-20261022T102326Z/root-post-integration-verification.md`, `root-post-integration-result.json`, `root-final-check.log`, `root-integrated-plugin.log`, `root-final-package.log`다. 원격 Swift 57개 로그는 같은 백업의 `pr17-macos-ci.log`와 `pr13-macos-ci.log`에 있다.

#14 세션 API와 #15 IDEA 클라이언트는 별도 영구 worktree에서 구현 중이다. #15는 #14 공통 OpenAPI/health·session fixture의 develop 통합 뒤 최종 소비자 검증을 수행한다. 후속 실제 이슈 #18 앱 연결·프로젝트 상태와 #19 IDEA JUnit 전송 coordinator를 구체적인 범위로 등록했으며, 아직 구현 worktree를 만들거나 완료로 표시하지 않았다. 앱/IDE 실제 연결·명령·저장·수동 검증·서명/공증·실제 배포와 기존 사용자 질문은 여전히 후속이다.


## 2026-10-24 / 반복 07 / 세션 API·IDEA 클라이언트 통합과 제품 연결 진행

앞선 기록의 당시 구현·검사·CI 대기 상태는 원문 그대로 보존한다. 이번 갱신은 문서 담당이 실제 Git 이력과 아래 영구 증거를 읽고 부모의 후속 검증·병합 보고를 대조한 결과다. 제품 테스트나 계정 명령을 문서 담당이 재실행한 것은 아니다.

| 작업 | 확인한 근거 | 현재 판정 |
| --- | --- | --- |
| #16 복구 상태 문서 | [PR #20](https://github.com/H1pal/Sidekick/pull/20), merge `1d01e17` | 기존 기록·CI 설명과 원본 보존 상태를 유지한 문서 통합 |
| #14 세션·이벤트 API | [PR #21](https://github.com/H1pal/Sidekick/pull/21), merge `d2a1360`. Swift Core 39+AppKit 3+Bridge 32=74개, OpenAPI 3.1·스키마 19개·공통 fixture 10개·실제 TCP·CI·독립 리뷰 | develop 병합. 인증된 등록·heartbeat·snapshot·events 라이브러리 API 완료, SQLite·제품 연결은 후속 |
| #15 IDEA 브리지 클라이언트 | [PR #23](https://github.com/H1pal/Sidekick/pull/23), head `a925af8`, merge `db74784567792eb4a354d52477bc1b93305dbfb4`. push/PR 6개 CI와 [독립 리뷰](https://github.com/H1pal/Sidekick/pull/23#issuecomment-6381247083) 통과 | develop 병합. Kotlin 84개(기존 47+transport 34+공통 fixture 소비자 3), 실패/오류/skip 0. PasswordSafe·discovery·HTTP 전송 라이브러리 완료 |
| 실제 원본 루트 | develop `db74784`까지 ff-only 동기화. Swift 74개·Kotlin 84개, 앱/플러그인 빌드·ZIP 구조 검사·개발용 패키지·strict codesign 통과, Git clean | 소스·Git·기존 refs·백업·MIT LICENSE·PRIVATE 유지. 정식 서명·공증·배포 증거는 아님 |
| #18 macOS 앱 연결·프로젝트 상태 | `.worktrees/app-integration`, 앱 수명주기·연결 UI·표시 모델 구현·테스트 중 | 미동결·미병합. 격리 TCP/AppKit 자동 검증 후 추가 포장·번들 수명주기 검증을 마무리하는 중이며 실제 JUnit E2E 완료를 뜻하지 않음 |
| #19 IDEA 연결·JUnit 전송 coordinator | `.worktrees/plugin-coordinator`, opt-in·관찰 결과 mapper·coordinator 구현과 첫 RED 검사 | 미동결·미병합. 실제 JUnit GUI·앱까지의 전송 검증 대기 |
| #22 서버 연결 보강 | [실제 이슈](https://github.com/H1pal/Sidekick/issues/22) 등록 | 서버 요청 deadline·동시 연결 상한은 구현·검증 대기 |

#14의 등록은 연결별 idempotency key와 알려진 필드의 바이트 동일성으로 재시도를 구분한다. 변경된 등록은 충돌하고 대체되거나 재시작 전의 세션은 410이다. 45초 heartbeat stale 표시는 만료와 다르며 같은 활성 세션의 heartbeat로 복구한다. 프로젝트/실행 소유권과 배치 상태 변경은 원자적이며, 마지막 수용된 종료의 run/event ID는 server instance를 epoch로 사용해 실제 수용 순서를 유지한다. 중복·무시 이벤트와 snapshot은 알림을 재발생시키지 않는다. 실제 TCP 검사는 두 연결 소유권·동시 재시도·중복/누락/충돌·재시작·토큰 폐기·UTF-8·64KiB 경계·204 framing을 포함한다.

#15는 PasswordSafe를 IO dispatcher에서 접근하고 안전한 소유권/권한·symlink 검사로 discovery를 읽는다. 검증된 고정 loopback만 사용하며 프록시·redirect를 사용하지 않는다. 요청·응답 64KiB 상한, 취소·deadline, 인증/재등록/재동기화/일시 오류 분류를 제공한다. 사용자의 실제 PasswordSafe 자격 증명을 조회하지 않고 격리 backend를 사용했다. 최종 84개 검사는 설치 SDK와 공식 SDK 양쪽에서 통과했다. 설치 SDK Plugin Verifier는 fixture 통합 뒤 재실행해 Compatible(IU-262.10315.125)을 확인했다. 공식 SDK Verifier는 제품 소스 6개 SHA와 빌드 설정이 불변이고 마지막 변경이 테스트뿐인 근거로 앞서 확인한 Compatible 결과를 재사용했다. fixture-only 변경 뒤 공식 SDK Verifier를 새로 실행한 것으로 기록하지 않는다.

이번에 읽은 로컬 증거는 Git에 포함하지 않는 영구 경로에 있으며 PR·commit과 함께 추적한다.

- #14: `.worktrees/session-api/build/proofs/verification.md`, `source-manifest.json`, `check.log`, `schema.log`, `package.log`와 RED/GREEN 로그
- #15: `.worktrees/plugin-client/build/proofs/client-fixture-manifest.json`, `client-fixture-local-sdk.log`, `client-fixture-official-sdk.log`, `client-official-sdk.log`. 공통 fixture는 루트 10개를 직접 소비하며 복제하지 않음
- 실제 루트: `.sidekick-backups/recovery-20261022T102326Z/root-client15-result.json`, `root-client15-verification.md`, `root-client15-check.log`, `root-client15-plugin.log`, `root-client15-package.log`
- PR #23 최신 CI: [push 실행](https://github.com/H1pal/Sidekick/actions/runs/40072564333), [PR 실행](https://github.com/H1pal/Sidekick/actions/runs/40072561111)

`root-client15-result.json`에서 source 63개·Git 파일 625개의 SHA/권한 보존 대조와 기존 `main=21d8d7b`, `codex/m0-panel=bb0edb9` refs 보존을 확인했다. MIT LICENSE SHA256은 `1a01832b24346aae8021a65ea8f929fb82f2466033c3c573aa68f9c9f204a9ca`다. 원본 루트의 병합 완료 상태와 #18/#19의 작성 중인 변경을 구분한다. 단일 TCP 지연 표본은 p95 500ms·2시간 사용·CPU/메모리 목표의 달성 근거가 아니다.

2026-10-24 부모가 Notion `get_self`로 재확인한 연결은 승인된 SideKick 워크스페이스와 달랐다. 외부 쓰기는 하지 않았으며 최신 Notion을 직접 열람·동기화했다고 표시하지 않는다. Q-04 연결 전환과 Q-02 Apple Developer ID/공증 준비·Q-03 최종 이름/자산 질문은 답변 대기를 유지한다. 사용자 개인정보는 이 기록에 복사하지 않는다.

다음 단위는 #18/#19의 전체 검사·독립 리뷰·CI·병합과 실제 JUnit→앱 상태 E2E다. 정확한 결과 명령·SQLite와 보존 기간·링크/선반·최종 자산·메뉴/드래그/전체 화면/물리 모니터/VoiceOver·최소 지원 OS·성능과 2시간 사용·Developer ID 서명/공증·실제 공개 URL/태그/체크섬/설치/롤백은 여전히 미완료다. 기존 출시 게이트를 유지하고 M0/MVP 전체나 실제 배포를 완료로 표시하지 않는다.


## 2026-10-28 / 반복 08 / worktree 복구·검사 완료 판정과 통합 상태

기존 기록은 byte prefix 그대로 보존한다. #32 문서는 `feature/#32-recovery-status-docs`, `.worktrees/recovery-status-docs`의 base `4d7a6f4`에서 작성했다. 문서 담당은 아래 파일·로그·manifest·XML을 실제로 읽고 SHA를 대조했으며 제품 검사·계정 명령·Notion 조회나 외부 쓰기를 재실행하지 않았다. 현재 루트 HEAD·병합과 CI 종합 상태는 부모/Git 담당의 확인을 구분해 반영한다.

| 작업 | 새로 확인한 근거 | 현재 판정 |
| --- | --- | --- |
| #18 앱 연결 | [PR #26](https://github.com/H1pal/Sidekick/pull/26), merge `21556ee` | develop 병합. 앱의 브리지 시작·연결 관리·프로젝트 상태 표시 구현이며 실제 JUnit E2E 전체 완료는 아님 |
| #28 Swift 검사 완료 판정 | [PR #30](https://github.com/H1pal/Sidekick/pull/30), merge `4d7a6f4`; `root-swift28-result.json`의 head `4d7a6f4b0763a021b826b0e1651c15c90a1bdddb`, exit 0·발견 96/완료 96 | Swift 6.1 조기 종료의 코드 0을 성공으로 오인하던 문제를 바로잡은 후 완료 수·완료 run을 대조. 루트 패키지나 사용자 번들 smoke를 새로 실행한 결과는 아님 |
| #22 deadline·동시 연결 상한 | [PR #31](https://github.com/H1pal/Sidekick/pull/31), head `a19ddbd49dae18d4856ee8795b8ba62c091be7e8`; 로컬 Bridge 46개. 원격 Swift 6.1.2 UI 21+Core 39+Bridge 46=106/106 고유 테스트·100 cases·완료 run 1개. 최종 push `40690562459`·PR `40690970161` 각각 3 GREEN | develop merge `5dafc24120b8ee70553f72bd16f4d95b62f9957c`. 제품 3개 파일 동결 불변, 테스트 스케줄 관측만 수정. 원격 106개를 최신 루트 재실행 결과로 바꾸어 쓰지 않음 |
| #19 IDEA coordinator | [PR #33](https://github.com/H1pal/Sidekick/pull/33), head `b110aa8f9b8300ecbab6c7659c19cc995174bb51`; 공식 IU-262.10315.125 XML 120 tests/0 failures/0 errors/0 skipped, Verifier Compatible. 제품 10개 불변, 승인된 테스트 1개 SHA `33a07db578a92b0e880628e34b5ab4ac3df155b701093eb0ca8695a4aa096411` | 미병합·병합 대기. 부모가 push `40691681318`·PR `40691813312`의 마지막 plugin까지 각 3 SUCCESS를 확인. PR macOS raw 로그는 106/106·100 cases·1 run, 원격 Kotlin test/buildPlugin 실제 실행도 확인. 공식 SDK 로컬 XML 120개 근거와 원격 task 실행 근거를 구분 |
| #27 실제 JUnit | source 7개 복구. 실제 native Pass 뒤 두 번째 Fail 전에 owned fixture SDK/VirtualFile invalid로 중단한 integration XML·실패 로그 확인 | 미병합. 이전 actualZero가 UNKNOWN으로 나온 RED도 미해결. 6개 시나리오·동시 실행·정확한 결과 탭 복귀 완료가 아님 |
| #29 저장·설정 | source 18개 복구. `recovered-boundary-green.log`에서 SQLite/세션/TCP 13개(실제 hot rollback journal 포함), 후속 `product-storage-green.log`에서 15개·Core 2개 GREEN. `preferences-ui-red.log`에서 UI 3개 중 1개 실패 | 미동결·미병합. UI 제품 설정 연결 중이며 전체 검사·영구 저장/복구·앱 E2E 완료가 아님 |

#22 최종 원격 로그의 `SWIFT_TEST_COMPLETION_JSON`을 실제 읽어 발견/완료 106과 완료 run 1개·100 cases를 확인했다. `remote-runs.json`은 PR `40690970161`을 in_progress로 기록한 이전 snapshot이다. 최종 판단은 이후 저장한 해당 PR macOS 로그·완료 기록과 부모의 최신 3 GREEN 확인에 근거하며, 이전 JSON을 최종 결과로 오해하지 않는다.

### 복구 방법과 무결성

2026-10-28 `.worktrees` 디렉터리의 실제 소실을 확인한 뒤 Git registry/index/objects로 추적 파일을 복구했다. 초기 `recovery-manifest.json`의 “unstaged 복구 근거 없음”은 당시 단계의 기록이다. 이후 #29/#27의 미커밋 소스는 각 agent rollout의 성공한 쓰기 output을 제한된 AST로 문자열 데이터만 해석해 복원했다. 과거 shell/Python 전체나 임의 명령을 재실행하지 않았다.

- `.sidekick-backups/worktree-recovery-20261028T083735Z/recovery-manifest.json`: registry 기반 4개 tree 초기 복구 기록.
- `.sidekick-backups/recovery-20261028T084023Z/durable-app-state/manifest.json`: 복구 source 18개, 성공한 쓰기 결과 17개, 과거 명령 재실행 0. manifest의 최초 `reconstructed-unverified` 상태와 후속 제품 검사를 구분한다.
- `.sidekick-backups/recovery-20261028-junit27-source/recovery-source-manifest.json`: source 7개와 성공한 쓰기 output 16개. source 복원은 제품 검증 완료가 아님.
- 위 두 backup의 18개+7개 파일 SHA를 문서 담당이 직접 대조해 불일치 0개를 확인했다. 부모의 독립 대조 결과와도 일치한다.
- `.sidekick-backups/worktree-recovery-20261028T083735Z/reviewed22-a19ddbd/source-and-evidence-manifest.json`: test source·검사 증거 8개 SHA 일치. 같은 경로 `final-ci/manifest.json`의 최종 CI 로그 3개 SHA도 일치.
- `.sidekick-backups/worktree-recovery-20261028T083735Z/reviewed19-tests33a07d/source-and-evidence-manifest.json`: 이전 검토본 head와 공식 262 검사 결과를 보존. 부모는 현재 동결 source 16개 중 불변 15개와 승인 테스트 1개 SHA를 별도로 대조했다.

현재 루트는 부모/Git 담당 확인 기준 `develop` `5dafc241` clean이다. 문서 tree는 그보다 앞선 `4d7a6f4` base이므로 문서 편집이 root 제품 소스를 동기화하거나 Git 상태를 변경했다고 표현하지 않는다. 원본 source/Git backup·기존 refs·사용자 실행 번들·MIT LICENSE·PRIVATE를 보존한다. 원격 기본 브랜치는 현재 `develop`이며 production `main` 역할은 유지한다.

### 실제 읽은 검사 증거

- `.sidekick-backups/recovery-20261022T102326Z/root-swift28-result.json`: 루트 96/96, 기존 source 63/Git 625 보존 대조·refs·실행 번들 불변 기록.
- `.worktrees/bridge-limits/build/proofs/recovery-20261028/bridge-completion.json`, `ci-push-40690562459-macos.log`, `ci-pr-40690970161-macos.log`, `remote-runs.json`과 위 reviewed22 최종 CI backup.
- `.worktrees/plugin-coordinator/build/proofs/recovery-20261028/coordinator-official262.log`, `coordinator-runtime-test-change.json`, `plugins/intellij/build/test-results/test/*.xml`, 공식 IU-262 Verifier `verification-verdict.txt`.
- `.worktrees/junit-ide-integration-tests/build/proofs/junit27-separated-sdk-native-journey.log`와 `plugins/intellij/build/test-results/integrationTest/TEST-dev.sidekick.integration.JUnitJourneyIntegrationTest.xml`.
- `.worktrees/durable-app-state/build/proofs/recovered-boundary-green.log`, `product-storage-green.log`, `preferences-ui-red.log`.

일상용 IDEA는 IU-263.7307.44로 바뀌었지만 공식 검증 target은 IU-262.10315.125다. 263에 대한 지원 범위·실제 JUnit E2E를 확정하지 않는다. F-01~09 전 범위, 명령 API·링크 CRUD·reset/recovery·최종 자산/상태 애니메이션·48/64/80pt·접근성·최소 macOS 실기·성능/2시간 사용·Developer ID/공증·실제 배포가 남아 있다. #19의 최종 병합과 #27/#29 후속 검증은 결과가 생기면 별도 append한다.

Q-02 Apple 배포 준비·Q-03 이름/자산·Q-04 Notion 연결 질문은 답변 대기를 유지하고 답변을 추정하지 않는다. Notion은 이번에 재조회하지 않았고 외부 쓰기도 하지 않았다. 과거 10월 24일의 대상 workspace 불일치 확인만 이력으로 둔다.

부모의 최종 후속 보고: #27은 VFS refresh 보완 뒤 compile GREEN까지 진행했으나 actual IDE 실행은 재검증 전이다. 앞서 기록한 실제 SDK 오류와 actualZero RED를 해결 완료로 바꾸지 않는다. #19는 최종 6개 CI와 source SHA·원격 106/106 확인 후 Git 담당에게 병합 승인을 인계했으며 이 문서 동결 시점에는 병합 보고 대기다.


## 2026-10-29 / 반복 09 / coordinator 병합과 저장 UI 검사 범위 정정

이 갱신의 상태 snapshot은 2026-10-29 07:42 KST(2026-10-28 22:42 UTC)다. 부모/Git 담당 확인으로 [PR #33](https://github.com/H1pal/Sidekick/pull/33)이 `683a79fa13043592c252e7c8dbf722f04d49707d`로 병합됐고 루트도 해당 develop으로 ff-only 동기화·clean이다. 이 HEAD에서 제품 검사를 새로 실행했다고 주장하지 않는다. 실제 E2E 완료 기준 때문에 [이슈 #19는 OPEN 유지](https://github.com/H1pal/Sidekick/issues/19#issuecomment-6471061372)다. 앞선 반복 08의 CI 통과·병합 대기는 당시 상태다.

#29의 기존 SQLite/세션/TCP 15개+Core 2개 GREEN 뒤 선택 복원 RED를 `lastState != nil`의 좁은 수정으로 보완했다. 새 preference 5개와 panel 2개는 PASS다. 그러나 문서 담당이 실제 읽은 `.worktrees/durable-app-state/build/proofs/preferences-ui-green.log`는 전체 14개 filter의 GREEN이 아니다. `explicitSettingsActionFocusesOnlyTheSettingsWindow` 한 테스트에서 `settings.window.isKeyWindow`와 전면 앱 PID assertion 두 개가 실패했고 전체 run은 2 issues로 종료됐다. 새 검사 통과를 전체 앱/저장/포커스 검증 완료로 확대하지 않는다.

#29 base `e691373`에는 #28 async host가 없음을 확인해 worker 쓰기를 잠시 동결했다. Git 담당이 최신 develop을 일반 merge한 뒤 의존성이 같은 상태에서 재검증할 예정이다. 이 문서 snapshot에는 merge·재검증 결과가 없으며 #29는 미병합이다. 문서 작업자는 의존성 merge나 제품 코드를 변경하지 않았다.

#27은 `.worktrees/junit-ide-integration-tests/build/proofs/junit27-handoff-20261028.json`을 실제 읽었다. 공개 `LocalFileSystem.refreshAndFindFileByPath`·DEFAULT dispatcher·명시적 NO_LOCK과 before/refresh/after 진단 보완은 `junit27-owned-sdk-no-lock-compile.log`의 compile GREEN 근거다. handoff는 actual GUI 미실행을 명시하고 GUI lease를 #29에 넘겼다. native Pass 후 두 번째 실행의 VFS 오류가 실제 재검증에서 해결됐다고 판단하지 않으며 actualZero·동시 실행·정확 탭은 여전히 미검증/RED 범위다.

기존 base 실행 기록 31,816 bytes를 그대로 보존하고 후속 근거만 추가했다. 추가 root 변동은 이 snapshot을 덮어쓰지 않고 다음 결과가 배정되면 별도 기록한다. M0/M1·전체 F-01~09·정식 배포와 기존 Q-02/Q-03/Q-04 답변 대기 상태는 그대로다. 계정·Notion 재조회나 외부 쓰기를 수행하지 않았다.


## 2026-10-30 / 반복 10 / 실제 JUnit 관측·잠금 해제 후 검증 범위

직접 조회한 clock은 2026-10-29 18:27:53 UTC, 사용자 현지는 2026-10-30 03:27:53 KST다. 이 시각을 이번 근거 snapshot 기준으로 삼는다. #38은 `feature/#38-verification-followup-docs`, `.worktrees/verification-followup-docs` base `ba11247373cfe8b93817250aaea4efcb245f213c`에서 세 문서만 수정한다. 기존 실행 기록 42,355 bytes·SHA256 `b3ffea7273ecc13f788633c71267f37715a4aa7b2de9a89df2ab8e3a7518abaf`는 원문 그대로 보존한다. 문서 담당은 아래 증거를 읽었으며 제품 검사·GUI·계정·외부 문서 쓰기·Git 변경은 수행하지 않았다.

| 작업 | 새 증거와 실제 범위 | 판정 |
| --- | --- | --- |
| #35 no_tests 표시 | [PR #36](https://github.com/H1pal/Sidekick/pull/36) → develop `ba112473`, 이슈 #35 CLOSED. head `ffd8b14`의 CI `40784061340`·`40784154635` 각각 plugin/macOS/branch-policy 3 SUCCESS. Swift 6.1.2 발견=완료=고유 함수 110, parameterized cases 107, 완료 run 1개, Bridge 46+Core 39+UI 25 | 표시 한 줄·회귀 4개 범위의 병합. 실제 Zero를 NO_TESTS로 올바르게 판정한다는 증거가 아님 |
| #27 실제 JUnit 진단 | 복구 source 7개와 공개 VFS refresh가 유효했고 정상 IDE shutdown·소유 프로세스 0 확인. Pass=PASSED/1passed, Fail=FAILED/1failed, Stop=CANCELLED. 두 프로젝트에 각 3 RUNNING·서로 다른 run ID 6개를 확인한 뒤 모두 native Stop→CANCELLED | 과거 “compile만 통과·실제 재실행 전” 상태를 갱신. 단일 integration test는 이전 Pass descriptor-by-name 조회가 null이라 FAIL. exact/closed/reused target assertion과 마지막 semantic assertAll은 미도달, 실제 E2E 완료가 아님 |
| #29 의존성 통합·전체 검사 | head `b9f744c`, develop `683a79f` 일반 merge·dirty source 21개 SHA 보존·#28 async host 포함 후 재검증. 실제 잠금 확인→사용자 unlock 답변→fresh unlocked 확인 뒤 `durable-full-check-unlocked.log`는 exit 1, Core 41·Bridge 64 PASS, UI 28개 중 1개 FAIL | 실패는 `constructingSettingsAndUpdatingPanelNeverStealsFocusAndCloseDiscardsToken`, AppIntegrationTests.swift:29의 전면 앱 PID assertion. `explicitSettingsActionFocusesOnlyTheSettingsWindow`는 0.456초 PASS. 예전 focus assertion 두 개가 계속 실패한다고 쓰지 않으며 잠금만이 유일 원인이라는 설명도 사용하지 않음 |
| #29 stop/storage 경계 | 준비·커밋 실패 500, 정상 stop 뒤 410, 이미 폐기된 연결의 401 우선순위 수정. 회귀 3개가 RED 6 issues 뒤 non-GUI Core 41·Bridge 64 GREEN | 이 GREEN은 UI 전체 검사·최신 수정 전체 검증 완료가 아님. metadata TEXT를 nil처럼 처리하던 추가 경계는 후속 RED/fix 진행 중 |

#27 TSV와 진단 summary에서 아래 네 종료 관측을 직접 확인했다. 네 개의 독립 테스트 실패로 세지 않는다. descriptor 조회에서 단일 integration test가 중단돼 마지막 semantic assertAll을 실행하지 못했기 때문이다.

- Zero: UNKNOWN/INCOMPLETE_RESULTS·0 counts, reporter=true. 기대 NO_TESTS와 불일치.
- Ignored: FAILED/TEST_FAILURE, started 1·failed 1·ignored 1로 실패/무시가 중복 집계됨.
- Missing: FAILED/TEST_FAILURE, complete=false·interrupted root. interrupted leaf의 isDefect 해석을 검토 중.
- EarlyProtocolExit: NO_TESTS·0 counts·reporter=false. reporter가 없는 조기 종료의 상태 판정 검토 필요.

이 종료 증거는 별도 [#37](https://github.com/H1pal/Sidekick/issues/37), `fix/#37-junit-terminal-evidence`에서 수정 중이다. 정확한 descriptor가 사라진 이유를 자동 content 재사용/제거로 확정하지 않는다. 그 설명은 source·descriptor trace로 확인할 가설이다. 진단은 잠긴 세션에서 수행되어 visible/focus/최종 수용 PASS 증거로도 사용하지 않는다.

#29의 실제 UUID bundle probe는 부모 보고상 컴파일 PASS지만 실행은 미검증이다. 이번에 읽은 `metadata-type-red.log`는 state/preferences 두 parameterized cases에서 6 issues를 남겼다. source가 계속 바뀌는 작업이므로 위 head·로그별 결과를 최신 전체 GREEN으로 합치지 않는다.

### 실제 읽은 증거와 보존

- `.sidekick-backups/issue38-docs-handoff/handoff.json`, `execution-log.prefix.md`: prefix 원문·길이·SHA를 직접 대조.
- `.sidekick-backups/no-tests35-reviewed-20261028T225913Z/final-ci-ffd8b14/`: 두 실행의 summary JSON과 macOS 원문에서 110/110·107 cases·1 run 확인. manifest의 로그/summary 6개 SHA가 모두 일치.
- `.worktrees/junit-ide-integration-tests/plugins/intellij/build/integration-owned/junit-journey-2a17d426.tsv`와 `.sidekick-backups/recovery-20261028-junit27-source/locked-session-diagnostic/diagnostic-summary.json`: 단일 진단의 관측·미도달 assertion·실패·정상 종료 범위를 구분.
- `.worktrees/durable-app-state/build/proofs/durable-full-check-unlocked.log`, `persistent-stop-red.log`, `persistent-stop-nongui-green.log`, `metadata-type-red.log`: 잠금 해제 후 UI 실패 1개와 경계별 RED/GREEN을 직접 읽음.

부모는 2026-10-29 Notion get_self에서 FaFREa용으로 명시한 연결을 선택해 다시 확인했으나 workspace는 “인공지능 우수 활용 사례 공모전”으로 승인된 SideKick과 달랐다. 외부 쓰기는 0회다. 과거 “데이터크리에이터캠프” 등 이전 계정/워크스페이스 관측은 당시 사실로 보존하며 현재 결과로 덮어쓰지 않는다. 이메일·link_id·user ID는 이 문서에 복사하지 않는다. Q-02 Developer ID/공증·Q-03 이름/자산·Q-04 Notion 질문은 답변 대기를 유지하고 중복 질문하지 않는다.

#19 구현 PR 병합과 이슈의 실제 E2E OPEN을 구분한다. 정확한 결과 명령·링크 CRUD·reset/recovery·최종 자산/상태 애니메이션·48/64/80pt·접근성·최소 OS 실기·성능/2시간 사용·정식 서명/공증·F-01~09 전 범위·실제 배포는 미완료다. 이번 snapshot 이후 source·root·검사 결과는 별도 후속 근거가 배정되면 추가한다.

### 반복 10 후속: metadata 형식 경계의 좁은 수정

부모 독립 리뷰에서 metadata의 TEXT 형식 손상을 nil/기본값으로 취급해 원본을 덮어쓸 위험을 발견했다. 앞서 읽은 RED는 state/preferences 두 cases·6 issues다. blob 형식이 아니면 corrupted로 거절하는 좁은 수정 뒤, 문서 담당이 `metadata-type-nongui-green.log`를 직접 읽어 해당 두 cases와 Core 41·Bridge 65 PASS를 확인했다. 이는 후속 non-GUI 버전 결과이며 이전 unlocked 전체 검사의 Core 41·Bridge 64 PASS/UI 28 중 1 FAIL 기록을 대체하거나 전체 UI 통과로 만들지 않는다. UUID bundle probe는 여전히 컴파일 exit 0만 확인했고 실제 launch는 미완료다. #37의 종료 증거 helper도 magnitude FAILED/ERROR 선별·빈 tree의 완료 거절을 개발 중인 단계로, 최종 GREEN이나 배포를 추정하지 않는다.

## 2026-11-14 / 반복 11 / 주간 계획과 기존 작업 보존

사용자는 개발 재개와 주간 마감 계획에 따른 실행을 요청했고, 비동기 질문에 **주 1개 핵심 작업**을 선택했다. 부모는 첫 마감 2026-11-20부터 매주 금요일 23:59 KST로 정했다. [계획 이슈 #40](https://github.com/H1pal/Sidekick/issues/40)의 `feature/#40-weekly-development-plan`에서 [주간 계획](plan.md)을 작성한다. 아래는 재개 조사와 계획 근거이며 제품 검사 완료 보고가 아니다.

- Git 담당 확인으로 재개 전 루트는 `develop d3f89e8` clean이다. #27 7개·#29 21개·#37 2개, 총 30개 기존 미커밋 소스를 `.sidekick-backups/resume-20261114/manifest.json`에 백업·SHA 대조했다. 문서 담당은 해당 manifest와 현재 계획 브랜치를 조회했으며 제품 소스·Git 상태를 변경하지 않았다.
- `.worktrees/junit-terminal-evidence/build/proofs/terminal37-final-public-api/full-green-checkpoint.json`을 직접 읽었다. 과거 완료 시각 `2026-10-30T03:38:26Z`의 131 tests/실패·오류·skip 0·IU-262.10315.125 Compatible을 기록한다. `JUnitObserver.kt`·`SMResultSummaryTest.kt`의 SHA는 재개 backup manifest와 같다. 이는 새로 실행한 검사나 actual Zero 해결 증거가 아니다.
- W1은 기존 공개 API 기반의 무시/중단 실패 중복 집계 방지·빈 tree 완료 거절 수정을 재검증·독립 리뷰·CI·통합하는 범위다. actual Zero는 여전히 미해결이며 #37 전체 완료로 처리하지 않는다. W2는 Zero의 종료 근거 포함 6개 모두 기대 상태 일치·두 프로젝트 각 3개 결과 혼합 0건·정확/닫힘/재사용 최종 assertion PASS가 필요하다. Zero 미해결이면 W2/#27도 미완료로 유지한다.
- #29는 손상/원자성 회귀와 포커스·전체 검사 후속이 남아 있다. CHECK-M0는 W7 앱→정확한 결과 E2E와 기존 수동·재연결·지원 환경까지 모두 통과한 뒤 판정한다.
- 2027-03-05 게시 목표는 출시 게이트와 계정·자산·장비 준비 조건부다. Q-02/03/04는 기존 답변 대기를 유지하며 새 답변을 추정하지 않는다. Notion 재조회·외부 문서 쓰기·서명/배포·새 GUI/제품 검사는 문서 담당이 수행하지 않았다.

다음 인계는 #37 새 공식 SDK 검사·source SHA·독립 리뷰/CI/통합 결과다. 결과 수신 후 로그별 실행 범위와 남은 actual Zero 과제를 분리해 추가한다.

### 반복 11 후속: #37 새 공식 SDK 검사와 정식 승인 차단

문서 담당은 `.worktrees/junit-terminal-evidence/build/proofs/resume-20261114/`의 `focused-summary.json`, `plugin-result.json`, `full-xml-summary.json`, `full-check-verifier.log`, `verification-verdict.txt`, `independent-review.md`를 직접 읽었다. XML을 다시 합산해 focused 12개·전체 131개 모두 실패/오류/skip 0임을 확인했고 현재 두 source SHA도 새 `plugin-result.json`과 일치한다.

Java 25의 `./scripts/check-plugin.sh -PideaPath= verifyPlugin --rerun-tasks`는 exit 0·21 tasks 실제 실행·buildPlugin/구조 검사·IU-262.10315.125 Verifier Compatible이다. 새 결과 시각은 `2026-11-14T06:29:29Z`이며 제품 source는 검사 중 불변이다. 이는 실제 native JUnit 6개·actual Zero·정확/닫힘/재사용 결과 탭 수용 통과를 뜻하지 않는다. 부모 보고상 Swift 전체 검사는 TestingMacros가 CLT 매크로를 찾지 못해 컴파일 단계에서 중단됐고 개발 담당이 환경 원인을 조사 중이다. 제품 코드나 주간 계획의 결함으로 확정하지 않으며 전체 통과로 기록하지 않는다.

두 파일의 독립 에이전트 리뷰는 차단 결함 없음이며 정식 GitHub `Approve`와 구분한다. 부모/Git 담당의 새 원격 조사상 협업자와 인증 계정은 H1pal뿐이라 독립 계정의 정식 승인을 아직 확보하지 못했다. 적용 PR 지침에 따라 self-approval로 우회하지 않으며 **2026-11-20까지 독립 계정 리뷰어/정식 Approve 확보를 권장**한다. 없으면 CI와 독립 에이전트 리뷰를 완료해도 Draft PR로 대기하고 병합하지 않는다. 따라서 W1 통합·#37 전체는 미완료다.

### 반복 11 후속: 문서 PR과 로컬 Swift 툴체인 검증 한계

Git 담당 인계로 주간 계획 7개 문서를 commit `5643679`로 push하고 [Draft PR #41](https://github.com/H1pal/Sidekick/pull/41)을 생성했다. 현재 CI 대기이며 병합하지 않았다. 문서 담당은 이후 소유권을 인계받은 `plan.md`·`readiness.md`·이 기록만 갱신한다.

문서 담당은 `.worktrees/junit-terminal-evidence/build/proofs/resume-20261114/summary.json`과 `swift-source-equivalence.json`을 직접 읽었다. 새 공식 IU-262 focused 12개·전체 131개/실패·오류·skip 0·Verifier Compatible과 제품 source 불변을 확인했다. 별도의 Swift 검사 완료 판정용 Python 18개는 실패 0·exit 0이며 Swift 제품 테스트 실행 수와 합치지 않는다.

로컬은 Xcode 앱 미설치·선택 CLT·Apple Swift 6.4다. 기본 `./scripts/check.sh`는 TestingMacros 플러그인 누락, `./scripts/package-dev.sh`는 SwiftUIMacros 플러그인 누락으로 각각 exit 1·컴파일 단계에서 실패했다. Swift 테스트·개발 앱 실행은 0회이며 패키지 생성/실행 통과로 표시하지 않는다. native discovery는 Testing 모듈을 찾지 못했고 공개 경로를 명시한 후속 실험도 SwiftUIMacros 누락으로 실패해 우회를 중단했다. 코드 #37의 Kotlin 검사 성공과 이 로컬 Swift 환경 실패를 구분한다.

`swift-source-equivalence.json`은 #37 base `ba112473`와 재개 루트 `d3f89e8`의 `apps/macos`·`contracts`·`scripts`·`.github/workflows` tree 객체가 모두 같고 비교 경로의 미커밋 변경이 없음을 기록한다. 지원된 원격 Xcode 16.4/Swift 6.1.2 검사를 PR #41에서 실행 중이며, 실제 통과 후에만 이 바이트 동일성에 근거해 #37 검증으로 재사용할 예정이다. 아직 원격 Swift 통과나 로컬 툴체인 복구 완료가 아니다. 로컬 Xcode/지원 툴체인 복구 권장 기한은 2026-11-20이며 #29·향후 Swift 전체/GUI 검사·패키지 개발의 준비 항목으로 추가했다.

### 반복 11 최종 인계: 지원 Xcode 원격 검사와 두 Draft PR

이 후속은 앞선 CI 대기 이후 수신한 결과다. 문서 담당은 `resume-20261114/plan40-push-macos-job132362876658.log`와 `swift-ci-source-equivalence.json`을 읽고 원문 SHA를 대조했다. [PR #41 push macOS job](https://github.com/H1pal/Sidekick/actions/runs/43566988621/job/132362876658)은 Xcode 16.4/Swift 6.1.2에서 SUCCESS다. 원문 `SWIFT_TEST_COMPLETION_JSON`은 발견=완료=고유 함수 110개·107 cases·완료 run 1개(Bridge 46+Core 39+UI 25)를 기록하며 `./scripts/check.sh`·`./scripts/package-dev.sh`와 strict ad-hoc 서명 검증이 통과했다. 로컬 CLT 실패나 물리 장비·실제 IDEA E2E·정식 공증을 대체하는 증거는 아니다.

Git의 `ls-tree`를 직접 대조해 #37 base `ba112473`와 CI head `5643679`의 apps/plugins/contracts/scripts/.github 99개 tracked 기록이 모드·객체까지 바이트 동일함을 확인했다. 수정한 Kotlin 두 파일은 별도의 focused 12개·전체 131개/Verifier 근거로 검증했고, 변경 없는 Swift/계약/검증 경로에는 위 원격 성공을 재사용한다. 원문 SHA256은 `fdecb4da66eae8707b16e38bf96b135e2c05359ea755d4616751ae5ce08a3f39`이며 동일성 proof에 CI head·run·job·검사 수와 source SHA를 함께 보존했다.

Git 담당 인계로 #37의 두 파일은 commit `f4eec3b1a17f7467337222dc18ca2a7675273b9a`·[Draft PR #42](https://github.com/H1pal/Sidekick/pull/42)에 보존했고 worktree clean·두 SHA 불변이다. 이 시점 #41/#42 전체 push/PR CI는 추적 중이며 정식 `Approve`도 미확보다. Draft로 유지하고 병합하지 않는다. actual Zero·#27 실제 6개 기대 상태/혼합 0건/최종 assertion PASS와 #37 전체 완료는 남아 있다. 문서 담당의 최종 변경은 세 문서만이며 제품 소스·Git 상태·외부 문서를 수정하지 않았다.


## 2026-11-16 / 반복 12 / W1 실제 병합 상태와 후속 조사

문서 작업은 [#43](https://github.com/H1pal/Sidekick/issues/43)의 `feature/#43-w1-verification-status`, 원격 develop `4ad0ed4bcbe28f14b06efcedc2befd2066607e29` 기준이다. README·readiness·plan·todo·이 기록 5개만 갱신한다. 기존 실행 기록 57,724 bytes·SHA256 `045ca0910f5defcd32d4a585b08c9c812d1081f8ff84f8c49ae69b12c8c22491`는 byte 동일하게 보존한다. 앞선 반복 11의 Draft·CI 대기는 당시 snapshot이며 다음은 오늘 확인한 상태다.

### 원격 병합·CI와 정식 승인 근거

문서 담당은 `build/proofs/today-20261116/`의 handoff·remote-summary·두 PR REST/files/reviews·9개 jobs JSON을 직접 읽었다. `proof-sha256.json`의 29개 원문 SHA는 모두 일치했다.

| PR | head → merge | 이미 병합된 시각 (KST) | 최신 push / PR CI |
| --- | --- | --- | --- |
| [#41 주간 계획](https://github.com/H1pal/Sidekick/pull/41) | `9849450` → `4ad0ed4` | 2026-11-14 15:56:29 | [43567546105](https://github.com/H1pal/Sidekick/actions/runs/43567546105) / [43568384622](https://github.com/H1pal/Sidekick/actions/runs/43568384622), 각각 branch-policy·plugin·macos 3 SUCCESS |
| [#42 종료 증거 수정](https://github.com/H1pal/Sidekick/pull/42) | `f4eec3b` → `54c3cba` | 2026-11-14 15:55:31 | [43567274176](https://github.com/H1pal/Sidekick/actions/runs/43567274176) / [43568630034](https://github.com/H1pal/Sidekick/actions/runs/43568630034), 각각 branch-policy·plugin·macos 3 SUCCESS |

이 병합은 오늘 세션에서 수행한 것이 아니다. #41은 문서 7개, #42는 `JUnitObserver.kt`·`SMResultSummaryTest.kt` 두 파일의 변경이다. 중간 취소된 CI도 원문에 보존했으며 최신 성공과 합쳐 전부 성공했다고 쓰지 않는다. 오늘 조회한 두 PR의 `reviews` 배열은 `[]`다. 정식 독립 `Approve` 증거를 확보하지 못했다는 판정이며, 과거 승인이 전혀 없었다고 단정하지 않는다.

Git 담당은 CLOSED로 발견한 [#37을 OPEN으로 정정하고 부분 병합·남은 범위를 기록](https://github.com/H1pal/Sidekick/issues/37#issuecomment-6906391886)했다. [#42의 승인 표기도 정정하고 오늘 Astra 결과를 댓글로 남겼다](https://github.com/H1pal/Sidekick/pull/42#issuecomment-6906402829). 원격 REST·issue snapshot에는 정정 전 상태가 포함되므로 후속 handoff·댓글과 구분한다. 코드 병합 사실과 별개로 W1 정식 승인 게이트는 미완료다. 새 문서 PR은 정식 `Approve` 전 Draft·미병합으로 두며 main 출시 게이트를 유지한다.

### Astra 병합 후 독립 리뷰와 기존 검사 재사용

`build/proofs/astra-review-20261116/review.md`·`evidence.json`을 직접 읽었다. GPT-6 Astra는 #42 head `f4eec3b`와 두 source의 호출·상태 판정 경로를 읽기 전용으로 검토했고 필수 수정은 0건이다. 원격 develop의 두 blob은 head와 같으며 문서 담당도 현재 source SHA256 두 개가 evidence와 같음을 확인했다. 오늘 리뷰는 병합 후 수행한 것으로 정식 `Approve`를 대체하거나 소급 승인 근거가 되지 않는다.

Astra는 11월 14일 보존된 XML을 재합산해 focused 12개·전체 131개, 실패/오류/skip 모두 0을 확인하고 동일 source의 공식 IU-262.10315.125 Plugin Verifier Compatible·mutation RED/GREEN 근거를 재사용했다. 오늘 새 전체 검사·Verifier·GUI 수용 검사는 아니다. 원격 지원 Xcode 16.4/Swift 6.1.2의 110/110·107 cases·1 run과 개발용 패키지/ad-hoc 서명은 반복 11의 기존 근거이며 오늘 실행 결과로 바꾸지 않는다.

### Sol의 actual Zero·정확 탭 후속 준비 조사

문서 담당은 `build/proofs/sol-investigation-20261116/`의 `findings.md`, `ZeroProbe.java`, Zero/Missing raw runner 로그, `check-probe.py`, `probe-assert-summary.json`, `preservation-check.json`을 읽었다. GPT-6.1 Sol의 공식 262 `JUnit4IdeaTestRunner`·Java 25 직접 child 실행에서 Zero는 native start/finish callback과 정상 runner 반환을, `halt(0)` Missing fixture는 start만 있고 finish·정상 runner 반환이 없는 패턴을 남겼다. 보존된 로그의 외부 6조건 assert 결과는 PASS다. 이 로그 검사만으로 Missing process exit code를 독립 재확인할 수 없으며 실제 IDE sandbox·EP 등록·GUI E2E 검사가 아니다.

SDK source 추적상 `processTerminated`도 `finishTesting`을 호출하므로 `onTestingFinished`만으로 정상 완료를 증명하지 못한다. direct-runner의 빈 discovery suite가 runtime suite-finished를 보내지 않는 관측과 SDK의 미완료 child→root terminated 경로는 기존 Zero `UNKNOWN`을 설명하지만 실제 IDE 내부 전이를 오늘 관측한 것은 아니다. reporter·빈 tree·exit 0·SDK final만으로 성공/`NO_TESTS`를 만들지 않는다. 후보 공개 `IDEAJUnitListenerEx.testRunFinished`는 child JVM에서 name만 전달하며 project/session/run/executionId/handler 상관 정보가 없다. 안전한 실행별 child→IDE 종료 신호와 sandbox 주입은 미검증이어서 제품 판정을 변경하지 않았다.

정확 탭 harness는 내부 API `getRunConfigurationName`의 이름 조회와 후속 실행 뒤로 미뤄진 positive assertion을 사용한다. 탭 재사용은 SDK상 가능한 경로이나 과거 null 조회의 실제 원인으로 확정하지 않는다. 최소 후속 후보는 `JUnitJourneyIntegrationTest.kt`·`IdeRemotes.kt` 두 파일에서 기존 production handler/executionId 식별을 재사용하고 positive exact assertion을 다음 실행 전에 수행하는 것이다. 아직 수정하지 않았으며 실제 descriptor trace·두 프로젝트 각 3개·closed/reused 거절과 최종 assertion은 계속 필요하다. completion 신호 구현은 별도 설계·소유권·검증 범위가 필요한 조사 후속이다.

Astra의 `build/proofs/astra-review-20261116/followup-investigation.md`도 직접 읽었다. SDK·로그 범위의 결론을 지지했고 callback assert 근거 누락 지적은 외부 검사 파일·SHA·한계 추가로 해소됐다. 최종 미해결 필수 문구 수정은 0건이며 실제 Zero 수용·안전한 실행 상관 검증은 계속 미완료다.

### 로컬 툴체인·보존·남은 게이트

Sol은 오늘 선택 툴체인이 CLT Apple Swift 6.4이며 Xcode 앱이 없음을 읽기 전용으로 재확인했다. CLT의 `libTestingMacros.dylib`는 존재하므로 과거 TestingMacros 오류를 파일 부재로 확정하지 않고 discovery/load 실패로 구분한다. SwiftUIMacros는 확인한 CLT tree에 없다. 오늘 새 Swift 빌드·테스트·개발 패키지·앱 실행은 없으며 과거 컴파일 단계 실패를 제품 회귀로 확정하지 않는다. 로컬 지원 툴체인 복구 권장일 11월 20일과 원격 지원 Xcode 근거를 구분한다.

worktree snapshot은 11개이며 dirty source는 #27 7개·#29 21개다. `backup-verification.json`의 기존 source 30/30은 backup·현재 SHA가 모두 일치하고 Sol의 #27/#37 9개 보존 확인도 전부 일치한다. 기존 파일·refs·원격 MIT LICENSE·PRIVATE 설정을 보존한다. 문서 담당은 제품/테스트/계약·Git 상태·계정/Notion·외부 문서를 수정하지 않았다.

W1의 검사·CI·기존 코드 병합·오늘 Astra 리뷰는 개별 완료로 표시하고 정식 승인 게이트는 미완료로 둔다. actual Zero·#37 전체·#27 실제 시나리오/동시 실행/정확 탭·#29 포커스/전체 검사·CHECK-M0/M1·물리 장비/최소 OS·최종 자산·성능/2시간 사용·정식 서명/공증·실제 배포는 남아 있다. 주 1개 핵심 작업·첫 마감 2026-11-20 금요일 23:59 KST·조건부 출시 일정은 유지한다. Q-02/03/04는 기존 답변 대기이며 Notion은 오늘 재조회·외부 쓰기 없이 올바른 SideKick 연결 후 동기화 대기다.

문서 검증: 허용된 5개 파일만 변경했으며 로컬 Markdown 링크 48개 누락 0, `git diff --check` 통과, 기존 실행 기록 prefix의 길이·SHA·byte 동일 보존과 W1/#27/#37 미완료 표시를 확인했다. 원격 링크 재접속·제품 검사·GUI 실행은 이 문서 검증에 포함하지 않는다. 커밋·PR 처리는 Git 담당에게 인계한다.

## 2026-11-23 / 반복 13 / W2 읽기 전용 준비와 상태 정정

문서 작업은 [#45](https://github.com/H1pal/Sidekick/issues/45)의 `feature/#45-w2-preparation-status`, 최신 develop `77721c414f2418d8ab2038ab525f88eae3d9cb74` 기준이다. 현재 clock 조회는 **2026-11-23 09:00:49 KST (00:00:49 UTC)**다. 허용 범위는 plan·todo·readiness·이 기록 4개이며 기존 실행 기록 **66,079 bytes·SHA256 `1e603c162fb569141f2bead8c4a1dea642c153bc15faf19ad6d4197be383e9f5`**를 prefix로 보존한다. 앞선 Draft·CI 대기는 당시 snapshot이며 아래 최신 확인과 구분한다.

### 원격 병합·CI 분류

문서 담당은 `build/proofs/weekly-20261123/`의 `remote-snapshots.json`, `source-preservation.json`, `sol-prep.md`, `git-handoff.md`와 `ci44-macos.log`·`ci44-plugin.log`를 직접 읽었다. [PR #44](https://github.com/H1pal/Sidekick/pull/44)는 head `a4ada791aff12edffc2f026c734db74e55ff6af7` → merge `77721c4`로 **2026-11-16 12:44:27 KST**에 이미 병합됐다. 오늘 새 병합이 아니다. 조회한 `reviews=[]`로 정식 독립 `Approve` 증거를 확보하지 못했다. 과거 승인 부재를 단정하거나 병합 사실을 승인 근거로 쓰지 않는다. 부모/Git 담당 인계상 #27/#37은 OPEN, #43은 CLOSED다.

| 원격 run | 확인 결과 | 해석 범위 |
| --- | --- | --- |
| [PR #44 최신 43799910540](https://github.com/H1pal/Sidekick/actions/runs/43799910540) | branch-policy SUCCESS; macos/plugin checkout FAILURE, 두 로그 각각 `Repository not found` 3회·git exit 128 | checkout/access 인프라 실패. compile/test/package skipped·두 job의 제품 검사 실행 0회이며 검사 실패 2건이나 실패 0건 통과로 세지 않음 |
| [develop push 43799950074](https://github.com/H1pal/Sidekick/actions/runs/43799950074) | branch-policy·macos·plugin 각 SUCCESS | 별도 push의 원격 성공이며 위 PR run 실패를 PASS로 바꾸지 않음 |

두 실패 로그의 fetch 대상은 `refs/remotes/pull/44/merge`이며 제품 checkout 완료 전 중단됐다. Sol의 독립 로그 검토도 동일하게 분류했다. 정확한 자격 증명·권한·가시성 원인은 이 오류만으로 확정할 수 없으며 설정/인증을 변경하지 않았다. 보존된 성공 run은 새 로컬 제품 검사나 #27 실제 JUnit 수용 검사를 뜻하지 않는다.

### Sol 준비 결과와 다음 구현 의존성

GPT-6.1 Sol이 읽기 전용 준비를 수행했다. 부모 세션을 GPT-6.1 Sol로 지정·전환할 도구가 없어 사용자 모델 조건 충족을 보장할 수 없으므로 명시된 fallback 규칙에 따라 준비만 진행했다. Sol/Astra 하위 모델 자체의 사용 가능 여부와 구분한다. **이번 제품 구현 0건·새 제품 검사 0회·Astra 코드 리뷰 미실행**이며 개발 완료로 표시하지 않는다. SDK/Java 설치 확인은 빌드·호환성 검증이 아니고 과거 focused 12·전체 131·Verifier/runner 근거를 새 실행으로 바꾸지 않는다.

#27 worktree의 base `3998684`에는 병합된 #37 수정이 없다. dirty 7개 보존 후 Git 담당이 최신 develop 의존성을 통합해야 한다. 그 뒤 첫 구현 단위는 integration harness의 `JUnitJourneyIntegrationTest.kt`·`IdeRemotes.kt` 두 파일이다. 이름 조회를 실행별 executionId/handler 연계로 바꾸고 Pass/Fail positive exact assertion을 다음 실행 전에 배치하되 실제 descriptor trace·closed/reused 거절과 선택 불변 검사를 유지한다. IU-262 바이너리에서 일부 builder/ID 메서드 서명은 확인했으나 source 수준의 ID 부여·재할당 lifecycle과 API annotation은 미확인이다. 실행 전 ID의 안정성·nonzero를 보장할 수 없어 구현 전에 source/lifecycle을 검증한다. production 결과 탐색·Swift·계약 변경은 이번 준비에서 배정하지 않았다.

둘째 단위인 actual Zero 종료 신호는 별도 설계·소유권·검증이 필요하다. test-only sandbox EP 주입과 안전한 실행별 child→IDE 상관 신호를 먼저 실험한다. name만 전달하는 callback·빈 tree·exit 0·SDK final만으로 `NO_TESTS`를 만들지 않으며 현재 제품 `UNKNOWN`을 유지한다. 실제 integrationTest·공식 Java 25 focused/full·build/Verifier·정상 IDE 종료/소유 프로세스 정리 검증은 남아 있다.

### 보존·마감·남은 검증

현재 Git worktree 조회는 11개다. `source-preservation.json`의 기존 source 30/30은 backup/current SHA 대조가 모두 일치하며 Sol도 #27 7/7·#29 21/21 dirty source의 보존 일치를 확인했다. 이 문서 작업은 해당 파일·refs·MIT LICENSE·PRIVATE 설정을 변경하지 않는다. Sol의 준비에서는 과거 131개 검사 XML의 source provenance를 새로 재계산하지 않았으므로 새 동일성 인증을 주장하지 않는다.

W1 정식 `Approve` 증거 미확보·#37 전체·actual Zero·W2/#27은 미완료다. W2 마감은 **2026-11-27 금요일 23:59 KST**, 수용 기준은 Zero 종료 근거 포함 6개 기대 상태 일치·두 프로젝트 각 3개 결과 혼합 0건·exact/closed/reused 최종 assertion PASS로 유지한다. 승인·최신 의존성 통합·Zero 신호·실제 E2E가 남아 마감 위험이 있다. 수용 기준을 낮추거나 일정을 자동 순연하지 않는다. #29 포커스/전체 검사·M0/MVP·수동 장비·최소 OS·정식 서명/공증·실제 배포도 완료로 바꾸지 않는다.

Q-02/03/04는 기존 답변 대기다. 오늘 Notion 재조회·외부 쓰기는 없고 올바른 SideKick 연결 후 동기화 대기를 유지한다. 문서 검증은 로컬 링크·diff·기존 기록 prefix 보존으로 한정하며 제품 빌드/테스트·GUI·실제 IDE·원격 링크 재접속은 수행하지 않는다. 검증 결과와 파일 소유권은 부모/Git 담당에게 인계한다.

SDK 후속 근거: `sol-prep.md` appendix의 공식 IU-262/Java 25 `javap` 조회로 `build()`·`build(callback)`·`buildAndExecute()`·`assignNewExecutionId()`·`getExecutionId()` 서명을 확인했으나 source/src archive 525개에 관련 source가 없어 lifecycle/API annotation은 미검증이며 새 제품 검사·실제 IDE 실행은 없다.

문서 검증 결과: 허용된 4개 파일만 변경, 로컬 Markdown 링크 35개 누락 0, `git diff --check` 통과다. plan·todo·readiness에서 신규 절을 제외한 과거 본문은 byte 동일하며 실행 기록의 기존 66,079-byte prefix·위 SHA256도 일치한다. source 보존 proof의 30/30 일치 값을 확인했으며 제품 파일을 새로 해시·검사한 결과와 구분한다. 문서 쓰기를 종료하고 부모/Git 담당에게 소유권을 반환한다.

## 2026-11-30 / 반복 14 / 실행 ID 수명주기 근거와 지연 #27 우선

기존 [#45](https://github.com/H1pal/Sidekick/issues/45)·`feature/#45-w2-preparation-status`·[Draft PR #46](https://github.com/H1pal/Sidekick/pull/46)을 재사용한다. clock 확인은 **2026-11-30 08:58:42 KST (2026-11-29 23:58:42 UTC)**다. 문서 담당은 `build/proofs/weekly-20261130/sol-lifecycle-prep.md`·`git-state.md`·`remote-snapshots.json`·`source-preservation.json`을 읽었다. Sol의 공식 IU-262.10315.125/Java 25.0.2 `javap` 조사에서 기본 fallback `build(callback)`의 ID 0·실행 시 ID 부여/재할당과 새 handler 전 재사용 descriptor의 ID 갱신을 확인했다. 새 ID와 이전 handler가 공존할 수 있어 실행 전 ID·ID 단독 조회는 안전하지 않다. descriptor에 실제 ID를 설정한 뒤 callback이 호출되지만 null descriptor도 가능하며, 별도 `ExecutionListener.processStarted`가 실제 env/새 handler를 전달한다. callback Driver 전달·원격 proxy 동일성·root ID·전체 extension/copy/restart·공식 source/지원 계약은 미검증이다. `getRunConfigurationName`의 Internal annotation은 확인했으나 다른 메서드의 annotation 부재를 지원 보증으로 쓰지 않는다. 다음 범위는 dirty 7개 보존·최신 develop/#37 통합 후 두 harness 파일의 실제 실행 후 ID+fresh handler+현재 membership/root ID 검증과 positive exact 순서·실질 closed/reused·nonnull 선택 불변이다. remote 경로로 정확한 연계를 증명하지 못하면 별도 test-only recorder 소유권 배정이 필요하다.

부모를 GPT-6.1 Sol로 지정·확인할 도구가 없어 자동화의 fallback대로 준비만 수행했다. Sol/Astra 하위 모델 사용 가능 여부와 구분하며 **제품 구현 0건·새 제품 검사 0회·Astra 제품 코드 리뷰 미실행**이다. 준비 근거/문서 검토는 별도로 기록한다. actual Zero는 `UNKNOWN`이며 실행별 완료 신호·sandbox 검증이 별도로 필요하다. 빈 tree·exit 0·callback/ID 조사로 `NO_TESTS`를 허용하지 않는다. W2/#27의 **2026-11-27 금요일 23:59 KST 마감은 미달**이다. 지연 결과를 우선해 재목표 마감은 **2026-12-04 금요일 23:59 KST**, 수용 기준은 Zero 종료 근거 포함 6개 기대 상태·두 프로젝트 각 3개 혼합 0건·exact/closed/reused 최종 PASS로 유지한다. 원래 W3/#29는 보류·지연 위험이고 후속 일정은 재계획이 필요하다. 역사적 표를 일괄 순연하거나 W1 승인·#27/#37·M0/MVP·출시 게이트를 완료로 바꾸지 않는다. 모델 조건·정식 승인·의존성 통합·Zero·실제 E2E가 남아 새 목표일도 위험하다.

오늘 08:57:32 KST 원격 조회는 develop `77721c414f2418d8ab2038ab525f88eae3d9cb74`, PR #46 OPEN·Draft=true·head `11207b6`·target develop·`reviews=[]`, #27/#37/#45 OPEN이다. #41/#42/#44는 과거 병합이며 현재 빈 reviews로 과거 승인 부재를 단정하지 않는다. collaborator는 H1pal뿐으로 정식 독립 `Approve` 근거는 미확보다. 기존 [push 45086825396](https://github.com/H1pal/Sidekick/actions/runs/45086825396)·[PR 45086873782](https://github.com/H1pal/Sidekick/actions/runs/45086873782)의 각 3 SUCCESS는 11월 23일 결과이며 오늘 새 검사가 아니다. 허용된 read-only network 조회가 성공해 sandbox gh 오류를 토큰 불량으로 확정하지 않았고 인증 설정은 바꾸지 않았다. 11개 worktree·#27 dirty 7개·#29 dirty 21개, manifest source 30/30 backup·현재 SHA 일치를 확인했으며 제품 파일·MIT LICENSE·PRIVATE·기존 refs/이력을 보존한다. codex/codex-automation label은 없어 만들지 않았다. 기존 실행 기록 **72,814 bytes·SHA256 `67b0f93d8f6191fa22c554b23898457f1c691ff2e67cd0dacd1dffca71fdeca4`**는 prefix로 보존한다. 문서 검사 후 Git 담당이 허용 4개만 기존 Draft PR에 반영하고 정식 승인 전 병합하지 않는다. 빌드·단위검사·Verifier·IDE/GUI E2E·물리 장비·VoiceOver·최소 OS·성능은 미실행이다. Q-02/03/04는 답변 대기이며 Notion은 재조회·외부 쓰기 없이 올바른 SideKick 연결 후 동기화 대기다. 문서 검증은 로컬 링크·diff·이전 본문/기록 보존으로 한정한다.

Astra 준비 근거·문서 독립 검토는 필수 수정 0건이며 제품 코드 리뷰·정식 `Approve`가 아니다. 문서 검증은 허용 4개 파일·로컬 링크 38개 누락 0·`git diff --check` 통과와 기존 본문/실행 기록 prefix의 byte 동일 보존을 확인했다. 문서 쓰기를 종료하고 부모/Git 담당에게 소유권을 반환한다.
