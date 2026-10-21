# 첫 macOS 패널 검증 기록

검증일: 2026-10-21 · 범위: M0 DEV-01a/b · DEV-01 전체와 M0는 진행 중

## 실행 환경

macOS 27.0.1 (26A434), arm64, Xcode 27.1 (27A9275), Swift 6.4. 컴파일 하한은 macOS 14로 지정했으나 실제 하위 OS 동작은 확인하지 않았다. 외부 Swift 패키지는 사용하지 않는다.

## 구현과 자동 검증

| 항목 | 직접 확인한 결과 |
| --- | --- |
| 위치 계산 | 7개 통과: 기본 위치, 음수 원점, 화면 밖, 기존 위치 보존, 화면보다 큰 패널, 좁은 화면, 제거된 보조 화면 좌표 |
| AppKit 실제 창 | 3개 통과: 표시 후 전면 앱 유지·키 창 미전환, 숨김 후 재표시, 화면 밖에서 복구 |
| TDD | 위치 계산·패널 각각 구현 전 미존재 심볼로 실패한 테스트를 확인하고 구현 후 통과 |
| 포맷·빌드 | swift-format strict lint와 SidekickApp 빌드 통과 |
| 셸·plist | bash 문법 검사와 plutil 검사 통과 |
| 앱 패키지 | arm64 실행 파일과 Info.plist 생성, ad-hoc 서명·strict 검증 통과 |
| 패키지 의존성 | otool 확인: 시스템 프레임워크·런타임 참조, 별도 개발 빌드 dylib 참조 없음 |
| 앱 실행 | open -g 실행 후 번들 내부 SidekickApp 프로세스 유지 확인 |

실행한 명령:

```sh
SIDEKICK_BUILD_PATH=/private/tmp/sidekick-m0-build ./scripts/check.sh
SIDEKICK_BUILD_PATH=/private/tmp/sidekick-m0-build ./scripts/package-dev.sh
bash -n scripts/check.sh scripts/package-dev.sh
plutil -lint apps/macos/Support/Info.plist
codesign --verify --strict "build/Sidekick Dev.app"
otool -L "build/Sidekick Dev.app/Contents/MacOS/SidekickApp"
open -g "build/Sidekick Dev.app"
```

Swift Testing 결과는 총 10개 통과다. AppKit 테스트는 로그인된 데스크톱 세션을 사용하고 실제 창을 잠깐 표시한다. 창의 존재·전면 앱·기하를 확인한 증거이며 사용자가 다른 앱에서 계속 타이핑하는 시연이나 실제 메뉴 클릭을 대신하지 않는다.

## 수동 확인할 항목

- [ ] 다른 앱에 연속 입력하며 패널 표시·복구 시 입력 유지
- [ ] 메뉴 막대에서 숨기기 → 보이기 → 기본 위치 복구 → 종료
- [ ] 마우스 드래그로 패널 이동, 클릭 시 불필요한 앱 활성화 없음
- [ ] 전체 화면·Space 전환에서 의도한 표시와 숨김 유지
- [ ] 물리 보조 모니터 연결 해제 후 남은 화면 안으로 복구
- [ ] VoiceOver에서 동반자 설명과 메뉴 탐색·종료 가능

## 이번 단계의 경계와 다음 작업

발바닥은 임시 외형이며 IDEA 미연결 상태다. 테스트 이벤트·네트워크·토큰·설정 저장은 아직 구현하지 않았다. 대기 CPU·메모리와 장시간 사용도 측정하지 않았다. 개발용 패키지는 공개 배포용 서명·공증을 받지 않았다.

다음 구현은 DEV-02의 IDE 샌드박스·JUnit 재현 프로젝트다. 시작·통과·실패·취소·0개·미확정 상태와 정확한 결과 탭 복귀를 증명한 뒤 인증된 로컬 연결을 구현한다. 공개 배포 전 지원 OS/IDE 표, Apple 계정·인증서, 최종 식별자·라이선스·게시 위치가 필요하다.

## 구현 결정과 리뷰

CoreGraphics를 명시적으로 import해 현재 SDK의 CGRect 편의 생성자를 사용한다. 실제 패널을 테스트할 수 있도록 SidekickUI 라이브러리와 앱 수명주기 실행 파일을 분리했다. 자동 테스트와 하드웨어·접근성 수동 검증을 구분한다. 독립 정적 리뷰에서 차단할 결함은 발견되지 않았다. 작은 후속 보강으로 숨김·위치 복구 테스트에도 전면 앱 유지 검사를 추가하도록 기록했다. 최초 표시의 포커스 검사는 존재하며 현재 구현의 포커스 탈취가 발견된 것은 아니다. 실제 드래그·전체 화면·물리 모니터 제거·VoiceOver·macOS 14는 검증 전이므로 통과 판정을 유보한다. 이 항목들은 해당 수동 검증과 지원 환경 검사에서 확인하며, 미확인 상태에서 배포하면 창 동작·접근성·하위 OS 호환 문제를 놓칠 수 있다.
