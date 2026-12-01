# Gnomon

MacBook 조도센서로 외장 모니터 밝기를 DDC로 조절하는 macOS 15+ 앱(Apple Silicon, SwiftUI + AppKit, Swift 6 strict concurrency). GitHub Release로 배포하고 Sparkle로 업데이트한다.

## 규칙

- 감마 방식 Century Iris는 별도 저장소다. 이 저장소를 전환하지 않는다. `docs/`, `phases/`, `research/`, `appstore/`, `NEXT_SESSION.md`의 Century Iris 전환 계획과 하네스(`Scripts/execute.py`)를 실행하거나 따르지 않는다.
- 상태 관리는 `@MainActor`로 통일한다. `CSVLogger`만 actor로 격리한다.
- `project.yml`이 원본이다. 바꾼 뒤 `xcodegen generate`.
- force unwrap은 금지다. 나머지 기준은 `.swiftlint.yml`, `.swiftformat`을 따른다.
- 커밋은 conventional commits(feat:, fix:, docs:, refactor:)를 쓴다.

## 명령

```sh
xcodegen generate && xcodebuild -project Gnomon.xcodeproj -scheme Gnomon -configuration Debug -quiet build
xcodebuild -project Gnomon.xcodeproj -scheme Gnomon -configuration Debug -quiet test
./Scripts/gate.sh --skip-tests   # lint + format + build
```

설치된 Gnomon이 실행 중이면 단일 인스턴스 검사 때문에 테스트가 실패한다. 앱을 끄거나 `PRODUCT_BUNDLE_IDENTIFIER=com.sunguk.gnomon.GnomonTestHost`를 붙인다.
