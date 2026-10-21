# 프로젝트 하위 에이전트 구성

설정일: 2026-10-21 · 대상: 프로젝트 루트의 .codex/agents

| 이름 | 설정 파일 | 역할 |
| --- | --- | --- |
| dev_worker | [.codex/agents/dev_worker.toml](../.codex/agents/dev_worker.toml) | 앱·플러그인·계약 구현과 테스트 |
| docs_worker | [.codex/agents/docs_worker.toml](../.codex/agents/docs_worker.toml) | 기획·로드맵·명세·진행 상태·검증 기록 |
| git_manager | [.codex/agents/git_manager.toml](../.codex/agents/git_manager.toml) | 이슈·브랜치·개발 인계·리뷰·배정된 리뷰 수정·PR·병합 |

공통 운영 규칙은 [AGENTS.md](../AGENTS.md), 동시 하위 에이전트 한도 3은 [.codex/config.toml](../.codex/config.toml)에 있다. 역할을 등록하는 설정이며 세 개의 프로세스를 상시 실행하지 않는다. 모델과 추론 강도는 부모를 따른다. 권한은 현재 세션의 정책을 상속하며 이 파일들로 확대하지 않는다.

기본 순서는 부모의 범위 배정 → git_manager 이슈/브랜치·개발 인계 → dev_worker 구현/검증 → docs_worker 근거 반영 → git_manager 리뷰·필요 수정·CI 검증·PR·병합 → 부모 최종 보고다. 독립된 문서 초안은 코드 작업과 병렬 처리할 수 있지만 같은 파일 수정과 Git 상태 변경은 겹치지 않는다.

사용 예: “DEV-02를 dev_worker에게 맡기고, 결과를 docs_worker가 문서화한 뒤 git_manager가 로컬 커밋해줘.” 실제 제공된 도구가 사용자 정의 역할 선택을 지원하지 않으면 부모가 역할 파일의 지침을 위임 메시지에 넣어 사용한다.

[Git 작업 규칙](git-workflow.md)에 따라 main은 production, develop은 staging이다. git_manager의 직접 리뷰 수정은 명시 배정과 파일 소유권 인계 후 가능하다. 같은 체크아웃에 다른 담당자가 쓰는 동안 checkout·stage·commit·merge를 하지 않는다. 이번 사용자 지시의 통상적인 이슈·브랜치·PR·리뷰·병합은 승인되어 있으며 CI와 독립 리뷰 증거, main 출시 게이트를 유지한다.

## 설정 검증과 적용 조건

2026-10-21에 확인한 결과다.

| 검사 | 결과와 범위 |
| --- | --- |
| TOML 문법 | Python 3 `tomllib`로 프로젝트 설정 1개와 역할 설정 3개, 총 4개 파일 파싱 통과 |
| 역할 필드 | 세 역할 모두 `name`, `description`, `developer_instructions`를 포함하고 파일명과 `name`이 일치 |
| Codex 로더 | codex-cli 0.163.0의 `app-server --strict-config`에서 `config/read` 요청으로 세 역할 참조와 `enabled = true`, `max_concurrent_threads_per_session = 3` 인식 확인 |
| 프로젝트 자동 로딩 | 프로젝트가 신뢰 등록되지 않아 `disabledReason`이 반환됨. 자동 로딩 확인은 보류 |

로더 검사는 일회성 `-c agents.<역할>.config_file=<절대 경로>` 옵션으로 세 역할 파일을 지정해 수행했다. 이 결과는 해당 옵션으로 설정을 읽을 수 있다는 근거다. 사용자 전역 `~/.codex/config.toml`은 수정하지 않았다.

프로젝트 설정 파일 등록만으로 현재 대화의 선택 가능한 도구가 즉시 갱신되었다고 볼 수 없다. 현재 세션 도구에는 사용자 정의 역할을 선택하는 필드가 없어, 부모가 해당 TOML 지침을 읽고 역할과 작업 범위를 명시해 위임하는 방법을 사용했다.

다음 확인은 프로젝트를 신뢰로 등록한 뒤 새 세션에서 프로젝트 설정과 세 역할이 자동으로 로드되는지 검사하는 것이다. 이 확인 전에는 프로젝트 자동 로딩 완료로 표시하지 않는다.

공식 형식: [OpenAI Subagents 문서](https://learn.chatgpt.com/docs/agent-configuration/subagents), [설정 참조](https://learn.chatgpt.com/docs/config-file/config-reference). 프로젝트 역할 파일은 name, description, developer_instructions를 포함한다.
