# 인수인계 · 리듬 산타

다른 AI나 개발자가 이 저장소를 이어받을 때 처음 읽는 문서다. 2026-12-09 기준이며, 작업 규칙은 [AGENTS.md](AGENTS.md), 기능별 세부 규격은 아래 링크를 따른다.

## 30초 요약

- **무엇인가.** Godot 4.7.2로 만든 웹 리듬 게임 **리듬 산타**. 공개 게임은 **선물 배달**(리듬)과 **선물펀치**(30초 두드리기) 두 개다.
- **어디서 도나.** 저장소 [LUCKYBRIDGE/santa-rhythm](https://github.com/LUCKYBRIDGE/santa-rhythm)의 `main` 브랜치. 공개 사이트는 [luckybridge.github.io/santa-rhythm](https://luckybridge.github.io/santa-rhythm/)이며 `main`의 `docs/` 폴더를 GitHub Pages가 그대로 보여 준다.
- **지금 만드는 것.** 두 게임에서 모은 선물을 237개 국가·지역 어린이에게 보내는 **세계 배달**. 현재는 Godot 게임과 연결되지 않은 **독립 HTML 시안**(`planning/world/`)이다. 공개 사이트에는 들어가 있지 않다.
- **마지막 상태.** 작업 트리 깨끗함, `main` = `origin/main`. `make check`와 `node --test tests/*.mjs`(27개) 모두 통과.

## 처음 30분 안에 할 일

```sh
make doctor          # Python 3.9+와 Godot 4.7.2 확인 (.local/toolchain/Godot.app을 자동으로 찾음)
make check           # 에셋 가져오기, 두 게임 스모크 테스트, 세계 배달 설계 예시 검사
make world-check     # 세계 배달 설계 예시 + node 테스트
make world-serve     # http://127.0.0.1:8182/planning/world/dispatch-preview.html
make web-build && make web-serve   # 현재 소스의 공개 게임을 http://127.0.0.1:8080/ 에서 확인
```

시안 URL 끝에 `?show=gift-rain`(대한민국 10만 개 준비)이나 `?show=world-route`(3개국 경로)를 붙이면 연출을 바로 볼 수 있다. Godot가 없으면 `make check`는 실패하지만 `make world-check`와 시안은 Node와 Python만으로 돈다.

## 폴더 지도

| 경로 | 내용 | 주의 |
| --- | --- | --- |
| `main.tscn`, `scripts/` | 선물 배달 게임 | 판정 기준은 오디오 재생 시각 |
| `modes/gift_punch/` | 선물펀치. `DESIGN.md`, `IMPLEMENTATION.md`부터 읽기 | |
| `modes/mode_select.tscn`, `web/shell.html` | 네이티브·웹 첫 화면(게임 선택) | 웹 메뉴는 엔진을 불러오기 전에 뜬다 |
| `web/site-footer.js·css`, `web/info.html` | 공용 하단(문의하기·개인정보처리방침·출처·© 놀퀴즈)과 안내 페이지 | 웹 첫 화면과 세계지도 시안이 함께 쓴다 |
| `tools/export_web.py` | 웹 빌드. `--preview`는 `build/web-preview/`, 옵션 없으면 `docs/` | `docs/`는 배포할 때만 갱신 |
| `docs/` | GitHub Pages 산출물 | 직접 수정하지 않는다 |
| `planning/world-delivery.md` | 세계 배달의 결정 사항과 단계별 진행표 | |
| `planning/world/` | 세계 배달 규격 문서, 시안 코드, 자료 | 아래 표 참고 |
| `tools/world_boundary_data.py`, `tools/world_region_data.py` | 지도 경계와 237개 지역 통계 생성기 | 원본은 `.local/`(Git 제외) |
| `tests/*.gd`, `tests/world-*.test.mjs` | Godot 스모크, 세계 배달 Node 테스트 | |
| `.local/` | Godot 실행 파일, 자료 원본, 로그 | Git 제외. 새 환경에는 없다 |

### 세계 배달 시안의 모듈

| 파일 | 역할 |
| --- | --- |
| `dispatch-preview.html·css·mjs` | 화면, 목적지 목록(검색·정렬·순위 이동), 보내기 폼, 영수증, 경로, 접기·크게 보기 연결 |
| `dispatch-map.mjs` | 캔버스 지도: 투영(Equal Earth), 카메라·확대, 영토 메달색, 착지점, 분쟁지역 클릭·반짝임, 집 핀 표시 |
| `dispatch-map-effects.mjs` | 썰매 비행과 영토 가로지르기, 수량별 선물 폭격(`showerSize`), 착지·흔들림, 달성 불꽃·꽃가루 |
| `dispatch-receive.mjs`, `dispatch-receive-plan.mjs` | 아이들이 선물을 받는 장면(스프라이트 `art/gift-receivers.webp`)과 인원 계획 |
| `dispatch-boundaries.mjs` | 경계선·중립·분쟁지역 그리기, 분쟁 메달 규칙(`disputeMedal`), 반짝임 효과 |
| `dispatch-rules.mjs` | 수량 검증, 10·50·100% 단계, 메달(동·은·금), 퍼센트 표기 |
| `dispatch-regions.mjs` | 6가지 정렬과 수치 표기. 자료 없는 곳은 항상 맨 아래 |
| `dispatch-batch.mjs` | 여러 나라 경로 주문과 순서 |
| `dispatch-layout.mjs` | 화면 접기 설정 저장(`localStorage`의 `santa-world-layout-v1`) |
| `data/*.mjs` | 생성된 지도·지역 자료. 직접 고치지 말고 생성기를 다시 돌린다 |

## 확정된 결정 (바꾸려면 사용자에게 먼저 묻기)

- **영토 기준.** 대한민국 정부 관점을 먼저, 유엔 세계지도를 다음으로 따른다(Natural Earth 1:10m 대한민국 관점판). 국가로 승인되지 않았어도 고유한 문화·제도를 갖춘 지역(대만·코소보·서사하라 등)은 별도 목적지로 둔다. **독도는 무조건 대한민국이며 분쟁지역으로 칠하지 않는다.** 한반도 군사분계선은 점선.
- **분쟁지역.** 기본은 빨간 사선. 관련 나라·지역이 모두 은색이면 은색, 모두 금색이면 금색. 화면의 `분쟁지역` 설정으로 항상 빨간색·항상 반짝임을 고를 수 있고, 누르면 관련 나라들이 반짝인다.
- **진입 팝업.** 지도를 열 때 기준 자료, 국가가 아닌 지역 포함, 국가 영역을 정하는 지도가 아니라는 점, “화면 아래 문의하기”를 안내한다. 연락처는 팝업에 넣지 않는다.
- **문의·저작권.** 문의 메일 `lucky20220528@gmail.com`(사용자가 공개 표기를 요청함), 문의 종류에 기재 오류 문의 포함. 저작권 표기 `© 2026 놀퀴즈`. 개인정보처리방침은 `web/info.html`.
- **지역 정렬.** 인구·어린이 인구(UN 2026 추계), 면적(세계은행 최신), 가나다, 총 GDP·1인당 GDP(세계은행 2025). 오름·내림 모두, 자료 없는 곳은 맨 아래.
- **화면.** 집 핀은 기본 꺼짐. 고정 화면이라 A2UI 런타임 메시지는 쓰지 않고 부품 목록을 [experience.md](planning/world/experience.md#화면-구성-요소와-접기)에 표로 관리한다.
- **선물 단위.** 플레이 1묶음 = 선물 1만 개, 지도에서는 1개 단위. 첫 대상은 어린이(만 0~17세). 나머지 결정은 [세계 배달 기록](planning/world-delivery.md#지금까지-정한-내용).

## 최근 작업 기록

| 커밋 | 내용 |
| --- | --- |
| `8ab680a` 이전 | Codex가 세계 배달 UX·정산 계약·인수 조건과 4개 지역 조작 시안을 작성 |
| `dd497fd` | 로컬 개발 환경(`Makefile`), `AGENTS.md`, 스킬 2개 |
| `9f68692` | 대한민국 관점 지도로 교체, 237개 지역 자료·정렬·검색, 분쟁지역 표기, 진입 팝업 |
| `66be184` · `806395d` | 웹 공용 하단(문의·개인정보처리방침·출처·저작권)과 공개 사이트 배포 |
| `3591edc` | 선물 폭격·영토 번짐·메달 동전·불꽃, 받는 장면 개선, 낙하 카메라, 크게 보기·접기, 분쟁지역 반짝임, 순위 이동 |

## 다음에 할 일 (우선순위 순)

1. **공용 저장과 두 게임 연결.** IndexedDB 지갑, 최초 500만 개 지급, 완주 정산, 무료 연습, 두 탭 동시 쓰기. 기준은 [contract.md](planning/world/contract.md)와 [acceptance.md](planning/world/acceptance.md)의 1단계·E01~E04.
2. **세계지도를 실제 게임에 넣기.** 시안을 웹 빌드에 포함하고(`tools/export_web.py`가 복사할 파일 추가), 메인과 결과 화면에서 진입. 지금 시안은 새로고침하면 기록이 사라지는 연습판이다.
3. **연령대 해금, 백업·복원, 선택 로그인.** [world-delivery.md](planning/world-delivery.md#이어서-구현할-순서와-완료-기준) 진행표 순서.
4. **실기기 검수.** 휴대폰에서 220상자 폭격의 프레임, 아래 시트 패널, 터치로 분쟁지역 누르기. 아직 브라우저 모사로만 확인했다.

## 알려진 문제와 남은 확인

- **개인정보처리방침은 초안이다.** 문의 메일 보관 기간, 보호책임자 표기, 시행일(2026-12-09)을 사용자가 아직 검토하지 않았다.
- **GDP는 2025년 값.** 사용자는 2026년 우선을 원했지만 IMF 전망 API가 자동 수집을 막아(403) 세계은행 2025년을 썼다. 자료 없음: GDP 51곳(대만·북한 등), 면적 22곳.
- **세계은행 응답은 바뀔 수 있다.** `tools/world_region_data.py`는 원본 SHA-256을 고정해 두어 새로 받은 파일이 다르면 멈춘다. 갱신할 때는 해시와 결과를 함께 바꾸고 테스트 기대값(`tests/world-regions.test.mjs`)을 확인한다.
- **자료 원본은 `.local/`에만 있다.** 경계 생성기는 `--source-dir` 없이 실행하면 고정된 Natural Earth 커밋에서 직접 받는다. 지역 생성기는 다운로드하지 않으므로 `SOURCES`에 적힌 UN·세계은행 URL의 파일을 `.local/region-source/`에 같은 이름으로 넣어야 한다. 순서는 경계 생성기 → 지역 생성기.
- **시안 이미지가 낡았다.** `planning/world/dispatch-preview.png`는 이전 화면이다.
- **브라우저 모사의 한계.** 연출 확인은 데스크톱 브라우저 창 크기 조절로 했다. 소리, 진동, 실제 터치 감각, 저사양 기기 성능은 확인하지 않았다.

## 작업 방식

- 설명과 커밋 메시지는 한국어, 커밋은 Conventional Commits(`feat:`, `fix:`, `chore:` …). 사용자가 요청할 때만 커밋·푸시한다.
- Codex도 같은 파일(특히 `planning/world/`)을 수정해 왔다. 편집 전에 `git status`와 파일 수정 시각을 확인하고, 남의 미커밋 변경을 덮어쓰지 않는다.
- 게임·에셋을 바꾸면 `make check`, 세계 배달을 바꾸면 `make world-check`, 화면을 바꾸면 브라우저로 실제 상태를 보고 보고한다. 웹·입력은 [플레이 검수 스킬](skills/santa-rhythm-playtest/SKILL.md), 세계 배달은 [세계 배달 스킬](skills/santa-rhythm-world-delivery/SKILL.md).
- 공개 배포는 `python3 tools/export_web.py --godot .local/toolchain/Godot.app/Contents/MacOS/Godot`로 `docs/`를 만든 뒤 로컬에서 열어 보고 커밋·푸시한다. Pages 빌드는 `gh api repos/LUCKYBRIDGE/santa-rhythm/pages/builds/latest`로 확인한다.
- 작업을 마치면 이 문서의 “마지막 상태”, “최근 작업 기록”, “다음에 할 일”을 갱신한다.
