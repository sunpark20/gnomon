# Gnomon

MacBook 조도센서로 외장 모니터 밝기를 DDC로 조절하는 macOS 15+ 앱(Apple Silicon, SwiftUI + AppKit, Swift 6 strict concurrency). GitHub Release로 배포하고 Sparkle로 업데이트한다.

## 규칙

- 감마 방식 App Store판 Century Iris는 별도 저장소(`sunpark20/centuryiris`)다. 이 저장소를 감마 방식으로 바꾸지 않는다.
- 상태 관리는 `@MainActor`로 통일한다. `CSVLogger`만 actor로 격리한다.
- `project.yml`이 원본이다. 바꾼 뒤 `xcodegen generate`.
- 커밋은 conventional commits(feat:, fix:, docs:, refactor:)를 쓴다.

## 명령

```sh
xcodegen generate && xcodebuild -project Gnomon.xcodeproj -scheme Gnomon -configuration Debug -quiet build
xcodebuild -project Gnomon.xcodeproj -scheme Gnomon -configuration Debug -quiet test
./Scripts/gate.sh --skip-tests   # swiftlint(strict, force unwrap 금지) + swiftformat + build
```

설치된 Gnomon이 실행 중이면 단일 인스턴스 검사 때문에 테스트가 실패한다. 앱을 끄거나 `PRODUCT_BUNDLE_IDENTIFIER=com.sunguk.gnomon.GnomonTestHost`를 붙인다.

## 릴리스

- 버전을 올릴 때 `project.yml`의 `MARKETING_VERSION`, `shipping.yml`, `RELEASE_NOTES.md`(한국어·영어, GitHub Release 본문)를 함께 고친다.
- `shipping.yml`은 홈페이지(HOMEninja)가 읽는 앱 정보 원천이다. 지우거나 형식을 바꾸지 않는다.
- 배포는 `./Scripts/release.sh <version>`(서명·공증·DMG·Sparkle appcast·GitHub Release). 사용자가 요청할 때만 실행한다.
