# IDEA 자체 JUnit 재현 프로젝트

Maven은 JUnit 의존성 가져오기와 컴파일에만 쓴다. 실제 DEV-02 검증에서는 아래 클래스를 IDEA **JUnit** 실행 구성으로 각각 실행한다. Maven/Gradle 실행으로 대체하지 않는다.

1. 플러그인 경로에서 `JAVA_HOME="$IDEA_HOME/Contents/jbr/Contents/Home" ./gradlew runIde`로 별도 샌드박스를 연다. `IDEA_HOME`은 설치된 IDEA 앱 번들 경로다.
2. 샌드박스에서 이 폴더의 `pom.xml`을 프로젝트로 열고 JDK 25를 선택한다.
3. 각 클래스의 실행 아이콘에서 Run을 선택한다. 실행 구성 종류가 JUnit인지 확인한다.
4. Tools → **Sidekick Dev: JUnit Results**에서 UUID와 상태를 확인하고 해당 실행을 선택해 정확한 결과 탭으로 돌아가는지 확인한다.

| 클래스/동작 | 기대 관찰 |
| --- | --- |
| `CancelScenario` 실행 직후 | `running` |
| `PassScenario` | `passed`, passed 1 |
| `FailScenario` | `failed`, test_failure |
| `CancelScenario`에서 IDEA Stop 버튼 | `cancelled`, user_cancel |
| `ZeroScenario` | `no_tests` (향후 API에서는 unknown/no_tests) |
| `MissingResultScenario` | `unknown`, incomplete_results |
| `IgnoredScenario` | `no_tests`, passed 0, ignored 1 |

실행 오류는 `failed/process_error`다. 외부에서 강제 종료한 경우에는 사용자 취소로 단정하지 않는다. 결과 집계가 늦으면 프로세스 종료 뒤 최대 1초를 기다린다.

다른 클래스 두 개를 동시에 실행하고 각 UUID로 이동한다. 같은 구성을 다시 실행해 새 UUID가 생기고, 재사용되거나 닫힌 예전 탭을 선택하면 다른 결과를 열지 않는지 확인한다. 프로젝트 두 개를 열어 결과와 project UUID가 섞이지 않는지도 확인한다.

`MissingResultScenario`는 **테스트 자식 JVM만 즉시 종료**한다. 샘플 실행을 전체 패키지 테스트로 묶지 말고 클래스별로 실행한다. 샘플에는 의도적인 실패가 포함된다.

이 문서는 재현 절차이며 실제 IDE 시나리오의 통과 기록이 아니다. 현재 서버/토큰/앱 연결은 없다.
