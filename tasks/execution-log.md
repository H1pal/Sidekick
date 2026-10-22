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
