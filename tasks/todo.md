# Sidekick 작업 목록

## 2026-12-07 / #27 실행 식별 검증과 남은 Zero

- [x] active 부모 Sol 모델 확인, 기존 #27 소스 7개 checkpoint `7020ad7` 및 develop `77721c4` 일반 merge `de5f16c`
- [x] Sol harness 구현·공식 262/full Java 25 실제 실행: 15개 launch identity·12개 exact·두 프로젝트 각 3개/서로 다른 세션/혼합 0건·실제 closed/reused·정상 종료/IDE 오류 없음 검사 통과
- [x] ProcessError actual exit 17 → `FAILED/PROCESS_ERROR`, EarlyProtocolExit → `UNKNOWN`; 단위 131개 실패/오류/skip 0, 공식 262 Verifier Compatible
- [ ] #37 actual Zero — 기대 `NO_TESTS`, 현재 `UNKNOWN/INCOMPLETE_RESULTS`; 안전한 실행별 종료 신호는 설계·구현·sandbox 검증 필요
- [ ] W2/#27 전체 — 실제 journey 1 test/1 failure/0 error/0 skip(Zero만 불일치); 11월 27일·12월 4일 미달, 재목표 **2026-12-11 금요일 23:59 KST**, 기존 6개 상태·동시 실행·exact/closed/reused 수용 기준 유지
- [x] GPT-6 Astra 전체 8개 코드/설정 독립 리뷰 — 새 Critical/Required 0건, source SHA·검사/실제 실패/복원 근거 재확인
- 당시 게시 전 스냅샷: 새 Draft PR·CI 대기, W1 정식 독립 `Approve` 미확보. 현재 병합 조건에는 정식 승인을 포함하지 않는다.
- [ ] #29 저장/설정·W4 수동 검증 및 후속 일정 재계획; M0/MVP·출시 게이트 미완료 유지

[실행 가이드](../docs/verification/idea-junit.md)와 [12월 7일 실행 기록](execution-log.md)에 재현·부분 통과·실패를 구분한다. 아래 과거 기록은 보존한다. 과거의 정식 `Approve` 대기 상태는 당시 기록이며, 현재 병합 조건은 [Git 작업 규칙](../docs/git-workflow.md)을 따른다.

실제 구현·검증 증거가 있을 때만 완료 표시한다. 상세 범위와 의존성은 [로드맵](../docs/roadmap.md)을 따른다. 개발부터 실제 배포까지의 반복 순서는 [연속 실행 계획](continuous-plan.md), 근거와 질문 답변은 [실행 기록](execution-log.md)에 남긴다.

## 2026-11-14 재개: 현재 주간 작업

사용자 선택은 주 1개 핵심 작업이다. **매주 금요일 23:59 KST**, 첫 마감은 2026-11-20이다. 16주 목표·수용 기준·의존성·차단 대응은 [주간 계획](plan.md)을 따른다. 아래 전체 백로그와 과거 검사 기록은 보존하며 새 증거 없이 완료로 바꾸지 않는다.

- [ ] W1 / 11-20: #37 기존 종료 증거 수정 — 공식 262 검사·#41/#42 CI·11월 14일 코드/문서 병합 확인, 11월 16일 Astra 병합 후 리뷰 필수 수정 0건. 당시 W1의 정식 `Approve` 증거는 미확보였으며 현재 병합 차단 조건이 아님; actual Zero/#37 전체와 구분
- [ ] W2 / 11-27: #27 actual Zero의 종료 근거 포함 6개 모두 기대 상태 일치·두 프로젝트 각 3개 결과 혼합 0건·정확/닫힘/재사용 최종 assertion PASS — Zero 미해결이면 W2/#27도 미완료 유지

CHECK-M0는 주간 계획 W7의 앱→정확한 결과 E2E와 수동·재연결·지원 환경 기준을 모두 만족한 뒤 판정한다. #29 저장 기반 선행이나 W1 통합만으로 게이트를 완료하지 않는다.

## 개발 준비

- [x] PREP-01: 옮긴 프로젝트 경로와 기존 파일 확인
- [x] PREP-02: OS·CPU·Xcode·Swift·IDEA·JDK 기록
- [x] PREP-03: 로드맵·지원 범위·출시 조건·불확실성 문서화
- [x] PREP-04: 프로젝트 전용 Git 저장소와 빌드·테스트·린트 명령 준비
- [x] PREP-05: dev_worker·docs_worker·git_manager 프로젝트 역할과 협업 규칙 구성 — TOML 4개와 일회성 옵션을 사용한 로더 검사 통과
- PREP-06: 기존 역할 설정의 자동 로딩 검증은 역할 설정 폐지로 범위에서 제외 — [공통 개발 지침](../AGENTS.md)
- [ ] DOC-01: Notion 연결을 SideKick으로 바꾼 뒤 최신 명세와 로컬 문서 대조·갱신

## M0 기술 검증

- [x] DEV-01a: 위치 복구 자동 테스트와 계산 구현 — 음수 원점·화면 밖·좁은 화면 검증
- [x] DEV-01b: 소형 패널·메뉴 구현·AppKit 자동 검사 — 전면 앱 유지·표시·숨김·위치 복구 확인
- [ ] DEV-01c: 실제 메뉴 클릭·드래그·전체 화면·모니터 제거·VoiceOver 수동 검증
- [ ] DEV-02: IDEA 자체 JUnit 6개 시나리오·정확한 실행 결과 복귀 — #27 실제 Pass/Fail/Stop·두 프로젝트 각 3 RUNNING/모두 CANCELLED 관측, descriptor 조회 중단·최종 E2E 미완료
- [ ] DEV-03: 인증된 로컬 연결·토큰 폐기·재연결 — #6/PR #11, #14/PR #21, #15/PR #23 라이브러리 병합. 앱 연결 #18 병합·IDE coordinator #19 구현 병합·실제 E2E 이슈 OPEN, 실제 재연결·재동기화 대기
- [x] #14: 등록·heartbeat·snapshot·events API — PR #21 `d2a1360`, Swift 74개·OpenAPI/공통 fixture 10개·실제 TCP·CI·독립 리뷰 통과
- [x] #15: IDEA 보안 discovery·PasswordSafe·HTTP 클라이언트 — PR #23 `db74784`, Kotlin 84개·SDK/Verifier·CI·독립 리뷰 통과
- [x] #18: 앱 시작·연결 관리·프로젝트 상태 표시 — PR #26 develop `21556ee` 병합
- [ ] #19: IDEA 프로젝트 opt-in·JUnit 이벤트 전송 coordinator — PR #33 head `b110aa8`, 공식 IU-262 120/0/0/0·Verifier Compatible, push/PR CI 후 develop `683a79f` 병합. 실제 E2E 기준 때문에 이슈 #19 OPEN 유지
- [x] #22: 서버 요청 deadline·동시 연결 상한 — PR #31 develop `5dafc241`, 원격 Swift 6.1.2 106/106·최신 push/PR 각 3 GREEN
- [x] #28: Swift 6.1 조기 종료 false green 방지 — PR #30 develop `4d7a6f4`, 루트 96/96 완료 기록
- [ ] #27: 실제 JUnit 6개·동시 실행·정확 탭 — 기존 진단은 Pass descriptor-by-name null로 FAIL·exact/closed/reused와 최종 assertion 미도달. 11월 16일 executionId/handler 식별·assertion 순서의 harness 후속 조사만 완료, 미구현·새 IDE E2E 미실행
- [ ] #29: SQLite·세션·앱 설정 복구 — head b9f744c에 develop 683a79f 일반 merge·dirty 21개 SHA 보존. unlocked 전체 검사 exit 1: Core 41/Bridge 64 PASS·UI 28 중 constructingSettings 포커스 1 FAIL. stop 경계 회귀 GREEN. metadata TEXT 두 cases RED 6 issues→corrupted 형식 검사 수정 뒤 후속 Core 41/Bridge 65 PASS·전체 UI/UUID bundle launch 미검증
- [x] #35: no_tests 표시 문구 — PR #36 ba112473 병합·이슈 CLOSED, 표시 한 줄+4회귀·원격 Swift 6.1.2 110/110 완료. 실제 Zero 판정 해결과 구분
- [ ] #37: JUnit 종료 증거 판정 — 무시/중단 중복 실패 집계 방지·빈 tree 완료 거절은 PR #42 `54c3cba` 병합. 11월 16일 OPEN 정정; actual Zero는 `UNKNOWN` 유지. 공개 runner callback 후보의 실행별 상관 신호·sandbox 검증과 실제 수용 기준 미완료
- [ ] CHECK-M0: 지원 OS/IDE/JDK·라이브러리·API 제약과 ADR 갱신

DEV-01a/b 증거는 [첫 패널 검증 기록](../docs/verification/m0-panel.md)에 있다. [PR #4](https://github.com/H1pal/Sidekick/pull/4)는 develop에 병합됐지만 DEV-01 전체는 DEV-01c 이후 완료한다. 2026-10-30 검증 후속 현황은 [최신 실행 기록](execution-log.md)을 따른다.

DEV-01b는 DEV-01a에 의존한다. DEV-03 통합은 DEV-01/02 결과를 사용한다. M0 브리지 검증을 위해 DEV-04의 계약·fixture·상태 환원기 일부를 앞당겨 진행한다. M1 진입은 CHECK-M0 이후이며 선행 작업 착수로 게이트를 완료 표시하지 않는다.

## M1 핵심 흐름

- [ ] DEV-04: OpenAPI·fixture·상태·저장·스냅샷 — PR #5/#17/#13/#21/#23 병합, 공통 fixture 10개·서버 snapshot/API·Swift 74개·Kotlin 84개 검증. SQLite·보존 기간·설정 복구는 #29 부분 검사 중. 앱/IDE E2E·마이그레이션 전체 검증은 후속
- [ ] DEV-05: 프로젝트 선택·이벤트·결과 명령 — 실제 JUnit→앱→해당 결과 탭 E2E
- [ ] DEV-06: 캐릭터 4개 표현·보조 배지·결과 카드 — 동시 실행과 미확정 표현 검사
- [ ] CHECK-M1: 핵심 흐름 E2E, 프로젝트/실행 혼합 0건

DEV-05/06은 공통 계약을 확정한 DEV-04에 의존한다.

## M2 사용성과 안정화

- [ ] DEV-07: 선반 CRUD·저장·데이터 초기화 — T-07/T-09
- [ ] DEV-08: 크기·위치·접근성·동작 줄이기 — T-08, 로그인 실행 P1 포함 여부 명시
- [ ] DEV-09: 재연결·동시 실행·성능·2시간 사용 — N-01~05, 측정 환경·결함 기록
- [ ] CHECK-M2: P0 수용 기준·출시 결함·최소 지원 환경 검증

DEV-07은 DEV-04, DEV-08은 DEV-06, DEV-09는 DEV-04~08 결과에 의존한다.

## M3 출시

- [ ] DEV-10: CI·지원표·설치·개인정보·라이선스·릴리스 패키지
- [ ] DEV-11: Apple 서명·공증·설치/제거와 플러그인 배포 검증
- [ ] DEV-12: 개인 파일럿→소규모 사용자→공개 URL·태그·체크섬·롤백 기록
- [ ] CHECK-RELEASE: 정식 배포 증거 확인, 사용자에게 실제 공개 결과 보고

DEV-10은 CHECK-M2, DEV-11은 인증서·계정·최종 ID와 DEV-10, DEV-12는 DEV-11에 의존한다.

현재 배포 대상은 사용자 지정 비공개 저장소 [H1pal/Sidekick](https://github.com/H1pal/Sidekick)이다. H1pal 인증과 PRIVATE 저장소를 확인했으며 원격 기본 브랜치는 현재 `develop`, production은 `main`이다. 원격 develop에는 PR #4/#5/#7/#10/#11/#17/#13/#20/#21/#23을 병합했다. 10월 29일 snapshot은 PR #26/#30/#31/#33 병합 뒤 develop `683a79f` clean이었다. 후속 PR #36은 `ba112473`로 병합됐다. #33을 병합했고 이 HEAD의 새 제품 검사 결과를 주장하지 않는다. 과거 Swift 74/Kotlin 84·개발용 패키지 결과와 #28 루트 96/96·#22 원격 106/106 결과를 구분한다. main 출시·릴리스 게시는 미완료다. Apple 준비와 이름·기본 캐릭터 질문은 [실행 기록](execution-log.md)에서 추적한다.
