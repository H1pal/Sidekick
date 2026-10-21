# Sidekick IDEA 개발 플러그인

DEV-02의 로컬 기술 검증용 플러그인이다. IDEA 자체 로컬 JUnit 실행만 관찰한다. Gradle 위임 실행과 원격 대상은 지원 범위 밖이다. 네트워크·서버·토큰 연결은 아직 구현하지 않았다.

검증 도구는 Gradle wrapper 9.4.1, IntelliJ Platform Gradle Plugin 2.19.0, Kotlin 2.3.20, JDK/JVM target 25다. 로컬 SDK는 `IDEA_HOME` 또는 `-PideaPath`로 선택하고 번들 JBR 25로 빌드한다. 경로가 없으면 macOS의 `/Applications/IntelliJ IDEA.app`을 자동 탐색한다. 로컬 SDK가 없는 CI에서는 공식 IDEA 2026.2.2 SDK를 내려받으며 `JAVA_HOME`에 JDK 25가 필요하다. `-PideaPath=`로 로컬 자동 탐색을 끄고 다운로드 경로를 명시적으로 검증할 수 있다. 이 개발 빌드의 선언 범위는 IU-262.10315.125부터 262.*이며 다른 빌드를 지원 검증했다는 의미는 아니다.

저장소 루트에서:

```sh
./scripts/check-plugin.sh
./scripts/check-plugin.sh verifyPlugin
# JAVA_HOME을 JDK 25로 설정한 뒤 공식 SDK 다운로드 경로 검사:
./scripts/check-plugin.sh -PideaPath=
```

샌드박스 실행은 이 폴더에서:

```sh
export IDEA_HOME="/Applications/IntelliJ IDEA.app"
JAVA_HOME="$IDEA_HOME/Contents/jbr/Contents/Home" ./gradlew runIde
```

일상 작업용 IDE에는 자동 설치하지 않는다. 플러그인 ZIP은 `build/distributions/`에 생성된다. 실제 JUnit 시나리오는 `../../samples/junit/README.md`를 따른다.

`ExecutionListener`의 시작/프로세스 종료와 `SMTRunnerEventsListener`의 테스트 트리 종료를 집계한다. 정상 종료 코드만으로 통과를 판정하지 않는다. IDEA의 `TERMINATION_REQUESTED`가 있는 중지는 취소로 분류한다. 종료 콜백과 테스트 트리 콜백은 프로젝트 EDT에서 직렬 처리하고 최대 1초를 기다린 뒤 불완전 결과를 확정한다. 자동 재실행·콘솔 본문 캡처·자동 결과 활성화는 없다.

프로젝트 UUID는 workspace 설정에 저장한다. 세션 UUID는 현재 프로젝트 관찰 서비스 수명에 한정하고 실행마다 새 UUID를 만든다. 실행 중인 모든 결과와 완료된 최근 50개 결과의 정확한 descriptor/process handler/execution ID를 메모리에 유지한다. 완료 보존 순서는 시작 시각이 아닌 완료 순서이며, 장시간 실행은 다른 실행의 완료로 정리되지 않는다. 복귀 시 프로젝트/세션/실행 UUID, descriptor 소유와 실행 ID를 모두 확인하며 닫힘/재사용/만료 시 다른 탭을 열지 않는다. 프로젝트 dispose 시 결과와 예약 작업을 해제한다.

후속 연결 인터페이스는 `ObservedRun(key, state, summary, reason)`, `snapshot()`, `openResult(RunKey): Boolean`이다. 현재 snapshot/openResult는 EDT 호출이 필요하며 HTTP에서는 비동기 EDT 디스패치가 필요하다. API 세션 생성/재연결 때 서버 session_id로 관찰 세션을 매핑하고 no_tests를 unknown/no_tests로 변환해야 한다. 프로젝트별 관찰 세션 UUID를 IDE 프로세스의 서버 세션 UUID로 오인하지 않는다. timestamps, display_name, sequence, event_id 및 counts의 완결 검증은 공통 계약 연동 단계에서 추가한다.

공식 근거: [Execution API](https://plugins.jetbrains.com/docs/intellij/execution.html), [Gradle 플러그인](https://plugins.jetbrains.com/docs/intellij/tools-intellij-platform-gradle-plugin.html), 설치된 SDK의 javap API 및 실행 순서 조사.
