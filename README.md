# 산타의 선물 박자

캐럴의 음표가 금빛 판정선에 닿을 때 누르고, 음표의 뒤끝이 판정선에 닿을 때 떼면 산타가 선물을 배달합니다. 반 박자부터 네 박자까지 누르는 길이를 직접 연주하고, 양쪽을 덮는 쉼표에서는 손을 뗀 채 다음 박자를 기다립니다.

## 실행

1. Godot 4에서 루트의 **project.godot**를 엽니다.
2. **F6**으로 메인 장면 또는 **F5**로 프로젝트를 실행합니다.
3. **징글벨 연주**는 약 1분 26초입니다. 짧은 후렴으로 시작해 1절과 마지막 후렴을 연주합니다. **첫 배달 연습**은 8박자, **아름답게 장식하세**는 약 38초입니다.

| 조작 | 입력 |
| --- | --- |
| 왼쪽 · 오른쪽 음표 | 휴대폰은 아래의 큰 버튼이나 해당 레인을 터치, PC는 **A · D** 또는 **← · →** |
| 음표 끝 | 처음 눌렀던 손가락이나 키를 뗍니다 |
| 일시정지 · 이어 연주 | 화면 위 **Ⅱ** 버튼 또는 **Esc** |

좌우 레인은 각각 판정합니다. 너무 늦게 떼면 시간이 끝난 음의 선물은 눈밭에 한 번만 떨어지고, 다른 레인의 입력은 이어집니다. 앱 전환이나 일시정지 후에는 해당 마디를 한 마디 예고 뒤 다시 연주합니다.

징글벨에서는 반주 위에 직접 멜로디를 연주합니다. 맞는 레인의 음표를 누르면 해당 음이 울리고 손을 떼면 멈춥니다. 조금 일찍 또는 늦게 누른 음은 작게 들립니다. 쉼표나 놓친 음에서는 반주만 흐르고, 길게 누르고 있어도 음표 끝에서 소리가 멈춥니다.

## 개발과 확인

- Godot **Compatibility** 렌더러를 사용합니다. Web 내보내기에는 설치한 Godot 버전과 일치하는 내보내기 템플릿이 필요합니다. **Web** 프리셋은 음표 JSON을 함께 포함합니다. 모바일 웹에서는 시작 버튼을 누른 뒤 오디오를 시작합니다.
- 특정 출력 장치와 휴대폰의 체감 지연은 실기기에서 확인합니다. 문서의 45 ms와 100 ms는 프로토타입 초깃값이고, 짧은 음에서는 허용 범위를 줄입니다.
- 재생 시계와 입력 판정은 한 기준을 씁니다. 박자선·음표·쉼표는 같은 원근 계산으로 그리고, 배달할 집과 굴뚝은 3D 공간의 배달 대상에 고정합니다.

```sh
godot --headless --editor --import --quit
godot --headless --script res://tests/rhythm_smoke.gd
```

[Godot 오디오 동기화](https://docs.godotengine.org/en/stable/tutorials/audio/sync_with_audio.html) · [Godot 웹 내보내기](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

## 에셋

- **음악** — 〈징글벨〉의 전통 멜로디를 바탕으로 게임용 반주와 연주용 종소리를 합성했습니다. [미국 의회도서관의 악보 기록](https://www.loc.gov/collections/american-sheet-music-1820-to-1860/articles-and-essays/greatest-hits-1820-60-variety-music-cavalcade/1850-to-1860/)
- **음악** — 전통 웨일스 곡 *Nos Galan*의 멜로디를 바탕으로 이 게임의 〈아름답게 장식하세〉 음원과 음표 길이를 만들었습니다. [전통 멜로디 참고](https://abcnotation.com/tunePage?a=trillian.mit.edu/~jc/music/abc/mirror/granis.net/rlwalker/abc/deckthehalls/0000) · 프로젝트 음원은 도구로 직접 합성했습니다. 재생성은 Python, NumPy, FFmpeg가 설치된 환경에서 `python tools/make_music.py`를 실행합니다.
- **그림** — 프로젝트의 도안을 참고해 제작한 눈 덮인 밤 배경과 산타 썰매 스프라이트를 사용했습니다.
- **글꼴** — Noto Sans CJK KR을 서브셋으로 만든 Snowfield UI와 Noto Music을 사용합니다. [OFL 1.1](assets/fonts/OFL.txt)
