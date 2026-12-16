# Gnomon 디자인 기준

메인 창 왼쪽에는 현재 조도를, 오른쪽에는 밝기와 대비 조작을 둔다. 색상은 Gnomon/Views/Theme.swift의 Theme에서 가져온다. 배경은 background, 카드는 cardBackground, 측정값은 textPrimary, 보조 문구는 textSecondary를 사용한다.

## 센서와 시작 설정

2026-12-16 기준으로 측정값이 세 번 연속 없거나 0이면 Mac Sensor 아래에 Theme.gold 경고 아이콘과 No light reading을 함께 표시한다. 아래쪽 순환 문구를 밝기 유지 안내로 교체한다. 외장 화면 연결 상태는 별도로 표시한다. 정상 수치가 돌아오면 경고를 지운다.

설정의 Startup & Updates에 로그인 실행과 시작 시 업데이트 확인을 같은 크기의 토글로 배치한다. 시스템 승인이 필요할 때만 로그인 항목으로 이동하는 버튼을 보인다.

## 밝기 보정

2026-12-16부터 Auto가 꺼지면 Brightness 카드 위쪽, Sync Now 자리에 Auto paused 문구와 Remember 버튼을 둔다. 버튼은 Theme.gold 강조 스타일이고 현재 밝기와 조도를 함께 적는다. 설정 Brightness Range 아래 Calibration 그래프는 곡선을 textSecondary, 저장한 기준점을 gold, 현재 위치를 textPrimary로 그린다.

design-check-allow: Gnomon/Views/Theme.swift
메뉴 막대 활성 아이콘은 Theme.activeMenuIcon을 사용한다.
