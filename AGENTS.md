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

Debug 빌드는 `Gnomon Test`(`com.sunguk.gnomon.Gnomon.test`, 노란 TEST 아이콘 `AppIconTest`)로 만들어져 배포판과 이름·아이콘·번들 ID·설정이 분리된다. 로컬 테스트 앱은 DerivedData의 Debug 빌드 하나만 둔다. 둘 다 같은 모니터에 DDC를 쓰므로 Test를 실행할 때는 배포판을 종료한다.

설치된 Gnomon이 실행 중이면 단일 인스턴스 검사 때문에 테스트가 실패한다. 앱을 끄거나 `PRODUCT_BUNDLE_IDENTIFIER=com.sunguk.gnomon.GnomonTestHost`를 붙인다.

## 릴리스

- [ ] GitHub Sponsors 가입 승인 전에는 후원 링크가 포함된 버전을 출시하지 않는다. 승인 후 https://github.com/sponsors/sunpark20 에서 후원 화면이 열리는지 확인한다.
- 버전을 올릴 때 `project.yml`의 `MARKETING_VERSION`, `shipping.yml`, `RELEASE_NOTES.md`(한국어·영어, GitHub Release 본문)를 함께 고친다.
- `shipping.yml`은 홈페이지(HOMEninja)가 읽는 앱 정보 원천이다. 지우거나 형식을 바꾸지 않는다.
- 배포는 `./Scripts/release.sh <version>`(서명·공증·DMG·Sparkle appcast·GitHub Release). 사용자가 요청할 때만 실행한다.
