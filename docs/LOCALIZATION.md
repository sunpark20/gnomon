# Gnomon 언어와 용어

영어(en)를 원문과 기본 언어로 사용한다. macOS의 앱별 언어와 선호 언어 순서를 따르며 한국어(ko), 일본어(ja), 중국어 간체(zh-Hans)를 지원한다. 이번 범위는 이 네 언어다. 별도 언어 설정은 저장하지 않는다.

| en | ko | ja | zh-Hans |
| --- | --- | --- | --- |
| Brightness | 밝기 | 明るさ | 亮度 |
| Contrast | 대비 | コントラスト | 对比度 |
| Ambient light sensor | 조도 센서 | 環境光センサー | 环境光传感器 |
| Lux | 조도 | 照度 | 照度 |
| Auto | 자동 | 自動 | 自动 |
| Manual | 수동 | 手動 | 手动 |
| Calibration | 보정 | 調整 | 校准 |
| Remember | 저장 | 記録 | 记住 |
| Brightness Range | 밝기 범위 | 明るさの範囲 | 亮度范围 |
| Sync | 동기화 | 同期 | 同步 |
| Hotkeys | 단축키 | ショートカット | 快捷键 |
| External monitor | 외장 모니터 | 外部モニター | 外接显示器 |
| Support Development | 개발 후원하기 | 開発を支援 | 支持开发 |
| Bug Report | 문제 신고 | 問題の報告 | 问题反馈 |

버튼은 동작을 짧게 쓰고, 안내는 정중한 문장으로 쓴다. 센서 카드의 순환 문구는 게임과 판타지의 농담을 살린다. 브랜드 Gnomon과 단위 lx, DDC는 그대로 쓴다. Debug의 이름은 모든 언어에서 Gnomon Test다.

카탈로그는 Gnomon/Resources에 둔다. CSV 열, 진단 로그, 설정 키와 저장값, 창 ID는 번역하지 않는다. Sparkle의 업데이트 창은 Sparkle 번들을 따른다.

## 화면 확인

`xcodegen generate` 후 아래 명령을 프로젝트 루트에서 실행한다. 기존 모니터 설정과 충돌하지 않도록 별도 시험 호스트에서 가상 모니터만 사용한다. 화면에 창을 띄우지 않고 NSHostingView의 내용을 저장한다. 결과는 `.build/shots/`에서 확인한다.

```sh
set -o pipefail
mkdir -p .build/shots
for lang in en ko ja zh-Hans; do
    TEST_RUNNER_GNOMON_SHOTS="$PWD/.build/shots" xcodebuild \
        -project Gnomon.xcodeproj -scheme Gnomon -configuration Debug \
        -derivedDataPath "$PWD/DerivedData" -destination 'platform=macOS,arch=arm64' \
        PRODUCT_BUNDLE_IDENTIFIER=com.sunguk.gnomon.GnomonTestHost \
        -parallel-testing-enabled NO -testLanguage "$lang" \
        -only-testing:GnomonTests/LocalizationTests \
        -only-testing:GnomonTests/AutoLoopControllerTests/testLocalizedScreens \
        -quiet test 2>&1 | tail -n 40 || break
done
```
