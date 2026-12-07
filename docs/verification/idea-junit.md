# 실제 IDEA JUnit 통합 검사

공식 **IU-262.10315.125 (IDEA 2026.2.2)**와 **full JDK 25**를 사용한다.
로그인한 macOS GUI 세션에서 실행하며 일상용 IDEA·사용자 프로젝트를 대상으로 하지 않는다.
`integrationTest`는 Starter/Driver가 별도 IDE를 여는 JUnit 5 검사다.
기존 JUnit 4 단위검사·Plugin Verifier 통과는 이 실제 실행을 대신하지 않는다.

## 소유 실행 폴더 준비

명령은 검사할 체크아웃의 저장소 루트에서 실행한다. 먼저 검증된 테스트 소유 사본이 필요하다.
아래 `SIDEKICK_OWNED_SOURCE`에는 다음 구조의 기존 폴더를 지정한다.
일상용 앱을 이동하거나 사용자 JDK·IDE 설정을 수정하지 않는다.

```text
build/integration-owned/
  ide/IntelliJ IDEA.app/Contents/Resources/build.txt  # IU-262.10315.125
  jdk/Home/bin/java                               # Java 25
  jdk/Home/bin/javac                              # full JDK
```

Gradle의 `-Psidekick.integration.root` 기본값은 `plugins/intellij/build/integration-owned`다.
IDE·설정·system·plugins·temp·home·샘플은 이 소유 폴더 아래에 둔다.
`OwnedStarter`는 폴더 끝이 `build/integration-owned`인지, IDE build와 실경로가 맞는지 검사한다.
테스트 사본을 가리키는 심볼릭 링크로 소유권 검사를 우회하지 않는다.

2026-12-07에는 Desktop 아래 SDK 사본에서 `EPERM`·VFS 무효화를 관측했다.
아래는 기존 사본을 `/private/tmp`의 새 전용 폴더로 APFS 복제하는 대조 실행 방식이다.
이 경로 변경의 효과는 해당 실행의 TSV/XML로 확인하며 OS 권한·TCC 설정은 바꾸지 않는다.

```bash
set -euo pipefail
SIDEKICK_OWNED_SOURCE="$PWD/plugins/intellij/build/integration-owned"
test ! -L "$SIDEKICK_OWNED_SOURCE/ide/IntelliJ IDEA.app"
test ! -L "$SIDEKICK_OWNED_SOURCE/jdk/Home"
test "$(cat "$SIDEKICK_OWNED_SOURCE/ide/IntelliJ IDEA.app/Contents/Resources/build.txt")" = "IU-262.10315.125"
test -x "$SIDEKICK_OWNED_SOURCE/jdk/Home/bin/javac"
test "$("$SIDEKICK_OWNED_SOURCE/jdk/Home/bin/java" -XshowSettings:properties -version 2>&1 | awk '$1 == "java.specification.version" { print $3 }')" = 25
SIDEKICK_RUN_PARENT="$(mktemp -d /private/tmp/sidekick-owned-XXXXXX)"
SIDEKICK_RUN_ROOT="$SIDEKICK_RUN_PARENT/build/integration-owned"
mkdir -p "$SIDEKICK_RUN_ROOT/ide" "$SIDEKICK_RUN_ROOT/jdk"
cp -cR "$SIDEKICK_OWNED_SOURCE/ide/IntelliJ IDEA.app" "$SIDEKICK_RUN_ROOT/ide/IntelliJ IDEA.app"
cp -cR "$SIDEKICK_OWNED_SOURCE/jdk/Home" "$SIDEKICK_RUN_ROOT/jdk/Home"
cmp "$SIDEKICK_OWNED_SOURCE/ide/IntelliJ IDEA.app/Contents/Resources/build.txt" "$SIDEKICK_RUN_ROOT/ide/IntelliJ IDEA.app/Contents/Resources/build.txt"
cmp "$SIDEKICK_OWNED_SOURCE/jdk/Home/release" "$SIDEKICK_RUN_ROOT/jdk/Home/release"
```

새 전용 폴더를 실행마다 만들고 기존 실행 산출물을 덮어쓰지 않는다.
검증된 source 사본이 없다면 여기서 중단하고 공식 262/full JDK 25의 테스트 소유 사본부터 준비한다.
위 복제는 설치·다운로드를 대신하지 않으며 기존 사본을 삭제하지 않는다.

## 실행

같은 셸에서 다음 명령을 실행한다. 빈 `-PideaPath=`는 설치된 일상용 IDEA 대신 공식 SDK를 선택한다.
Starter가 실제로 여는 IDE와 샘플 SDK는 위 실행 폴더의 사본이다.

```bash
JAVA_HOME="$SIDEKICK_RUN_ROOT/jdk/Home" ./plugins/intellij/gradlew \
  -p plugins/intellij -PideaPath= \
  "-Psidekick.integration.root=$SIDEKICK_RUN_ROOT" \
  compileIntegrationTestKotlin integrationTest \
  --tests '*JUnitJourneyIntegrationTest' --no-daemon
```

`compileIntegrationTestKotlin` 성공은 컴파일 근거다. 실제 실행 성공은 별도로 판정한다.
예외·IDE 오류·background 작업 실패·정상 종료 실패를 검사 실패로 유지한다.
실행 중 다른 작업이 같은 샌드박스나 GUI를 조작하지 않도록 소유권을 확보한다.

## 결과 판정과 보존

- `$SIDEKICK_RUN_ROOT/junit-journey-*.tsv`에서 실행 식별자·관측 상태·최종 assertion 도달 여부를 확인한다.
- `plugins/intellij/build/test-results/integrationTest/`의 XML에서 발견·완료·실패·skip 수와 실제 실행을 확인한다.
- 후속 실행은 이 XML을 덮어쓰므로 정상 실행 사본을 먼저 보존하고 mutation 결과와 분리한다.
- `plugins/intellij/build/reports/tests/integrationTest/`와 해당 IDE 로그를 함께 보존한다.
- 실행한 commit/source SHA, IDE build, Java 버전, 명령, TSV/XML, IDE 정상 종료 근거를 기록한다.
- 임시 폴더는 증거를 보존하고 소유 IDE·child 종료를 확인한 뒤 해당 실행의 폴더만 정리한다.

journey는 성공·실패·취소·테스트 없음·결과 미확정·프로세스 오류와 조기 종료를 구분한다.
두 프로젝트 각 3개 실행의 결과 혼합 0건과 정확 탭·닫힘·재사용 거절을 별도로 검사한다.
`ZeroScenario`의 기대값은 `NO_TESTS`이며 관측 `UNKNOWN`을 PASS로 바꾸지 않는다.
빈 tree·exit 0·SDK final만으로 정상 0개 완료를 인정하지 않는다.
actual Zero의 안전한 실행별 종료 신호는 [#37](https://github.com/H1pal/Sidekick/issues/37) 후속이며 이 harness가 제품 판정을 수정하지 않는다.

2026-12-07의 공식 262/Java 25.0.2 임시 소유 사본 실행 `f6f85f20`은 1 test/1 failure/0 error/0 skip이다.
15개 launch identity·12개 exact·두 프로젝트 각 3개/서로 다른 세션/혼합 0건·실제 closed/reused·정상 종료/IDE 오류 없음 검사는 통과했다.
actual exit 17의 `FAILED/PROCESS_ERROR`도 확인했으며 유일한 최종 불일치는 actual Zero의 `NO_TESTS` 대비 `UNKNOWN`이다.
이 실행에서는 SDK misconfigured·Desktop EPERM이 각각 0건이었다. 이전 Desktop 실행 실패도 별도 증거로 보존했다.
단위 131개 통과·공식 Verifier Compatible은 별도 결과이며 위 실제 journey 실패를 바꾸지 않는다.
별도 mutation `776f8124`는 stale key를 survivor key로 바꾸면 거절 assertion에서 실패함을 확인했다.
원본 6개 source SHA 복원·재컴파일을 확인했고 정상 결과는 보존한 `final-normal/xml/`을 사용한다.
GPT-6 Astra의 독립 코드 리뷰는 새 Critical/Required 0건이며 정식 GitHub `Approve`나 전체 E2E 통과를 뜻하지 않는다.

부분 assertion 통과나 smoke 성공은 [#27](https://github.com/H1pal/Sidekick/issues/27) 전체 완료가 아니다.
전체 수용 기준·이번 실행 결과·남은 의존성은 [주간 계획](../../tasks/plan.md)과 [실행 기록](../../tasks/execution-log.md)을 따른다.
물리 모니터·VoiceOver·최소 OS·성능·앱 클릭 E2E·서명/공증은 이 검사 범위 밖이다.
