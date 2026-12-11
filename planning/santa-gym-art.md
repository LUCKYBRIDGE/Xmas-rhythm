# 산타 체육관 그림 만들기 · Codex 작업 지시서

2026-12-11 작성. [산타 체육관 설계](santa-gym.md)의 3절(체형), 4절(자세), 5절(방), 6절(썰매), 7절(그림 목록)에 필요한 그림을 Codex의 이미지 만들기(ImageGen)로 만든다. 이 문서는 Codex가 처음부터 끝까지 그대로 따라 하는 순서와 규칙이다.

## 가장 중요한 규칙: 한 장은 통째로 한 번에

**완성 그림 한 장 = ImageGen 생성 한 번의 결과 전체**다. 몸통, 머리, 팔, 뿔, 썰매 같은 부분을 따로 만들거나 고쳐서 붙이지 않는다. 마음에 들지 않으면 부분을 고치지 말고 그 장 전체를 다시 생성한다.

| 해도 되는 것 | 하면 안 되는 것 |
| --- | --- |
| 프롬프트와 참고 그림(설정화, 기존 게임 그림)을 넣어 **새 그림 전체를 생성** | 원본이나 다른 생성 결과의 **픽셀을 가져와 붙이기**(머리, 얼굴, 썰매, 자루 등) |
| 생성 결과 **전체를 똑같이** 옮기기·확대·축소해서 기준점(머리 중심, 발바닥) 맞추기 | 일부만 늘리기, 휘기(워프·리퀴파이), 부분 확대 |
| 캔버스 **바깥 여백** 자르기·늘리기(그림 내용은 그대로) | 마스크로 일부만 다시 생성하기(인페인팅), 고정 영역 보존 |
| 투명 배경으로 생성. 배경이 남으면 그림 바깥의 단색 배경만 지우기 | 여러 생성 결과를 레이어로 합쳐 한 장 만들기 |
| 검수용으로 완성 그림 여러 장을 나란히 놓은 비교 이미지 만들기(게임에 쓰지 않음) | 한 장에 여러 단계를 그려 잘라 쓰기(시트를 만들어 칸을 오려 쓰기) |

- 지난번 근육 산타 작업(`.local/muscle-ref/`)은 원본에 고정 마스크를 씌우고 어깨만 고쳐 붙였다. 그 방식은 이번에 쓰지 않는다.
- 같은 캐릭터가 단계마다 같은 인물로 보이게 하는 방법은 **참고 그림을 함께 넣고 다시 생성하는 것**뿐이다. 앞 단계의 픽셀을 재사용하지 않는다.
- 각 장의 보고에 "통째 생성 확인"(생성 1회 결과 그대로인지, 한 후처리)을 적는다(아래 "보고").

## 공통 그림체

- 지금 게임 그림과 같은 **따뜻한 유화풍 동화 그림**. 부드러운 붓 터치, 금빛 테두리 빛, 크림색 털, 진한 빨강과 금색. 참고 그림: `assets/art/sleigh.webp`(산타 뒷모습과 순록), `assets/art/santa-delivery-result.webp`(산타 얼굴과 옷), `planning/world/art/arrival-santa.webp`(같은 화풍의 산타).
- 투명 배경, 바닥 없음, 그림자 없음, 글자 없음, 테두리 없음.
- 작게 줄여도(휴대폰 화면에서 높이 약 300px) 몸의 윤곽이 읽혀야 한다.
- 산타: 빨간 옷, 흰 털 장식, 검은 벨트와 금 버클, 장갑, 검은 장화, 모자. 맨살은 얼굴뿐. 옷이 찢어지거나 벗겨지지 않는다. 힘은 옷 위 윤곽으로만 보인다. 핏줄, 근육 결, 복근을 그리지 않는다. 끝까지 귀엽고 따뜻한 할아버지.
- 순록: 따뜻한 갈색 털, 크림색 배와 꼬리, 빨간 고삐와 금방울 목걸이(지금 썰매 순록과 같음). **코는 평범한 갈색**이다. 빨간 코를 그리지 않는다. 특정 작품의 순록처럼 보이지 않게 한다. 귀엽고 씩씩한 동화풍.

## 작업 순서와 멈춤 지점

| 묶음 | 내용 | 장수 | 끝나면 |
| --- | --- | ---: | --- |
| 1 | 캐릭터 설정화(정면 산타, 정면 순록) | 2 | **멈추고 사용자 확인.** 확인 전에는 묶음 2로 가지 않는다 |
| 2 | 정면 산타 체형 1~8 × 자세 A·B | 16 | 검수 비교 이미지와 보고를 만들고 **멈추고 사용자 확인** |
| 3 | 정면 순록 체형 1~8 × 자세 A·B | 16 | 같음 |
| 4 | 썰매 뒷모습, 순록 체형 1·3·4·5·6·7·8 | 7 | 같음 |
| 5 | 체육관 방 배경 2장, 방 기구·메달 카드 30장 | 32 | 같음 |

한 묶음 안에서는 체형 1 → 8 순서로 만든다. 체형 2(지금 산타·순록과 가장 가까운 모습)를 먼저 확정하고 나머지를 만들어도 된다.

## 묶음 1 · 캐릭터 설정화

| 파일 | 크기 | 내용 |
| --- | --- | --- |
| `santa-sheet.png` | 1024×1536 | 정면 전신 산타, 체형 2(포근 산타), 자세 A |
| `reindeer-sheet.png` | 1024×1536 | 정면 전신 순록, 체형 2(꼬마 순록), 자세 A |

이 두 장이 이후 모든 생성의 참고 그림이다. 글자, 색 견본, 화살표를 넣지 않는다(그림 한 장 그대로가 기준).

> Painterly storybook illustration for a cozy Christmas mobile game, matching the reference images' warm oil-paint style with soft golden rim light. Single character, full body, facing the viewer straight on, standing on an invisible baseline, centered, portrait canvas, genuine transparent background, no floor, no shadow, no text, no frame. {CHARACTER}. Expressive friendly face, readable silhouette at small size, generous 6% transparent margin, the whole figure inside the canvas.

- 산타 `{CHARACTER}`: *A jolly grandfatherly Santa Claus with a round soft belly and rounded shoulders, white curly beard, rosy cheeks, red velvet suit with cream fur trim, black belt with gold buckle, red mittens, black boots, red hat with fur pom-pom. Arms relaxed at his sides, warm smile.*
- 순록 `{CHARACTER}`: *A young friendly reindeer standing on four legs facing the viewer, warm brown fur, cream chest and muzzle, ordinary brown nose (not red), small two-tined antlers, red harness strap with a row of small gold bells around the neck, bright round eyes, cheerful smile.*

## 묶음 2 · 정면 산타 16장

크기 1024×1536 투명 PNG. 파일 `santa-t{1~8}-{a|b}.png`. 매번 `santa-sheet.png`를 참고 그림으로 넣는다.

**정렬**: 모든 장에서 머리 크기와 위치, 발바닥 높이가 같아야 한다. 기준점은 얼굴 가운데(코끝) x = 512, y ≈ 330과 발바닥 y = 1440이다. 생성 뒤 **그림 전체를 똑같이** 옮기고 확대·축소해서 두 기준점을 맞춘다. 맞춘 뒤 머리 크기가 참고 그림과 눈에 띄게 다르면 그 장을 다시 생성한다(머리만 맞추려고 부분을 줄이지 않는다).

> {공통 프롬프트, 묶음 1과 같음}. Same Santa as the reference sheet: identical face, beard, hat and suit colors, same head size. Body build: {BUILD}. Pose: {POSE}. The suit stays fully on and intact, strength shown only by the silhouette of the clothing, no visible muscles, veins or abs. Feet planted on the same baseline near the bottom of the canvas.

자세 `{POSE}`:
- A(기본): *standing relaxed, arms slightly away from the body, friendly expression from the table.*
- B(힘자랑): *proud flex pose, both arms raised to the sides with elbows bent and mittens near the head, chest out, expression from the table.* 체형 1~2의 B는 힘을 주다 살짝 휘청하는 귀여운 자세다.

| 체형 | 이름 | `{BUILD}` |
| ---: | --- | --- |
| 1 | 헐렁 산타 | *thin and tired, suit loose and baggy, sleeves covering the backs of his hands, drooping shoulders about 1.6 head-widths wide, small belly, one bead of sweat but still smiling* |
| 2 | 포근 산타 | *the reference Santa: round soft belly, rounded shoulders about 2.0 head-widths, warm smile* |
| 3 | 탄탄 산타 | *belly smaller, shoulders straightening to about 2.3 head-widths, sleeves starting to fill, determined eyes* |
| 4 | 힘센 산타 | *chest filling the suit, thick arms, waist looks narrower at the belt, shoulders about 2.7 head-widths, confident grin* |
| 5 | 근육 산타 | *inverted-triangle upper body, sleeves and shoulders taut, shoulders about 3.1 head-widths, sly grin* |
| 6 | 장사 산타 | *cartoon exaggeration begins, forearms about 0.8 of the head size, shoulders about 3.5 head-widths, proudly puffed chest* |
| 7 | 거인 산타 | *forearms as big as his head, legs thick and planted wide, shoulders about 4.0 head-widths, hearty laugh* |
| 8 | 전설의 근육산타 | *maximum size, shoulders about 4.4 head-widths, thin gold embroidery added along the fur trim, winking with a big smile* |

## 묶음 3 · 정면 순록 16장

크기 1024×1536 투명 PNG. 파일 `reindeer-t{1~8}-{a|b}.png`. 매번 `reindeer-sheet.png`를 참고 그림으로 넣는다. 정렬 기준점은 코끝 x = 512, y ≈ 620과 발굽 y = 1440이다(뿔이 커지므로 머리를 산타보다 낮게 둔다. 뿔 끝까지 캔버스 안). 맞추는 방법은 산타와 같다.

> {공통 프롬프트}. Same reindeer as the reference sheet: identical face, fur colors, brown nose (never red), red harness with gold bells, same head size. Body and antlers: {BUILD}. Pose: {POSE}. Strength shown by body silhouette and fur volume only, no visible muscles or veins. Hooves on the same baseline near the bottom of the canvas, antler tips fully inside the canvas.

자세 `{POSE}`:
- A(기본): *standing on four legs facing the viewer, expression from the table.*
- B(앞발 들기): *rearing up proudly on the hind legs with front hooves raised, hind hooves on the baseline, expression from the table.* 체형 1~2의 B는 깡충 뛰다 엉덩방아 직전의 귀여운 자세다.

| 체형 | 이름 | `{BUILD}` |
| ---: | --- | --- |
| 1 | 아기 순록 | *small body, thin long wobbly legs, tiny antler buds about 0.6 head-widths, shy round eyes* |
| 2 | 꼬마 순록 | *the reference reindeer: two-tined antlers about 1.0 head-width, bright smile* |
| 3 | 씩씩 순록 | *sturdier legs, chest out, three-tined antlers about 1.4 head-widths, brave eyes* |
| 4 | 튼튼 순록 | *thick neck and broad chest, four-tined antlers about 1.8 head-widths, confident snort* |
| 5 | 힘센 순록 | *bulging shoulders and thighs, antlers about 2.3 head-widths, sly grin* |
| 6 | 질주 순록 | *cartoon exaggeration begins, fluffy mane-like chest fur blowing, antlers as wide as the body about 2.8 head-widths, proud* |
| 7 | 하늘 순록 | *tree-like antlers about 3.4 head-widths, faint starlight dust on the hooves, hearty snort* |
| 8 | 전설의 별빛 순록 | *maximum size, antlers about 4.0 head-widths with a tiny star glow at each tip, winking* |

## 묶음 4 · 썰매 뒷모습 7장

크기: 1024×1024로 생성하고 **전체를** 620×620으로 줄여 `sleigh-r{1|3|4|5|6|7|8}.png`로 저장한다. 순록 체형 2는 지금 그림(`assets/art/sleigh.webp`)을 그대로 쓴다. 매번 `assets/art/sleigh.webp`와 `reindeer-t{n}-a.png`를 참고 그림으로 넣는다.

> Painterly storybook game sprite matching the first reference image exactly in composition and style: view from behind, Santa (seen from the back, red hat and suit, same as the reference) sits in a red and gold sleigh with a burlap gift sack tied with a red bow and a few wrapped presents, two reindeer seen from behind flying ahead at the top, red reins running from the reindeer to the sleigh. The two reindeer have the body and antlers of reindeer stage {n}: {BUILD}. Genuine transparent background, no shadow, no text, everything inside the canvas with the antler tips fully visible.

- 산타 뒷모습, 썰매, 자루는 지금 그림과 **같은 모습으로 다시 그린다.** 지금 그림의 픽셀을 붙이지 않는다.
- 뿔이 커져 위쪽이 넘치면 썰매를 조금 아래로 내려 그린다. 각 장마다 **썰매 아래 기준점**(지금 그림의 x 50%, y 92%에 해당하는 썰매 바닥 가운데)과 **썰매 위치 기준점**(지금 그림의 위쪽 69%에 해당하는 높이)을 620×620 좌표로 재서 보고에 적는다. 코드가 이 좌표로 맞춘다(설계 6절).

## 묶음 5 · 체육관 방과 기구

| 파일 | 크기 | 내용 |
| --- | --- | --- |
| `room.png` | 1024×1536 생성 그대로(화면에서는 CSS `cover`로 채운다. 배경을 늘이거나 덧그리지 않는다) | 아늑한 북극 체육관 실내. 나무 바닥, 따뜻한 조명, 큰 창. 가운데 아래쪽은 캐릭터 두 명이 설 빈 자리, 왼쪽 벽·바닥은 산타 기구, 오른쪽은 순록 기구 자리로 비워 둔다. 사람, 동물, 글자 없음 |
| `room-gold.png` | 같음 | 둘 다 레벨 50일 때의 방. `room.png`를 참고로 넣고 같은 구도에서 금빛으로 장식된 방을 **새로 생성**한다 |

기구·카드는 각각 1024×1024 투명 PNG로 생성하고 전체를 512×512로 줄인다. 한 장에 물건 하나. 파일 이름은 `item-{레벨}-{santa|reindeer}.png`.

| 레벨 | 산타 쪽 | 순록 쪽 |
| ---: | --- | --- |
| 2 | 작은 아령 한 쌍 | 당근 바구니 |
| 5 | 우유와 쿠키 접시 | 방울 목걸이 걸이 |
| 7 | 줄넘기 | 썰매 끌기 타이어 |
| 10 | 동메달 카드(근육 산타 문양) | 동메달 카드(발굽 문양) |
| 12 | 눈사람 샌드백 | 눈밭 러닝 트랙(짧은 바닥 조각) |
| 17 | 굴뚝 모양 철봉 | 구름 허들 |
| 20 | 은메달 카드 | 은메달 카드 |
| 24 | 큰 아령 | 별 모양 건초 더미 |
| 27 | 썰매 모양 벤치 | 오로라 창문 |
| 30 | 금메달 카드 | 금메달 카드 |
| 34 | 빙산 역기 | 혜성 깃발 |
| 40 | 무지개 메달 카드 | 무지개 메달 카드 |
| 44 | 달 모양 원판 | 별자리 천장 장식(작은 것) |
| 47 | 엘프 코치 인형 | 별자리 천장 장식(큰 것, 44를 대신함) |
| 50 | 전설 트로피 | 전설 발굽 트로피 |

> Painterly storybook game prop matching the reference style, single object: {ITEM}, three-quarter view from slightly above, centered with a generous 10% transparent margin, warm golden rim light, genuine transparent background, no shadow, no floor, no text or numbers.

- 설계 5절의 "별자리 천장(왼쪽 절반 / 오른쪽 절반)"은 한 그림을 반으로 나누는 것이라 이 규칙에 맞지 않는다. 그래서 44는 작은 별자리 장식, 47은 그것을 대신하는 큰 별자리 장식 **두 장을 각각 통째로** 만든다.
- 메달 카드에 숫자나 글자를 넣지 않는다. 글자는 화면 코드가 쓴다.

## 파일 위치

| 무엇 | 위치 |
| --- | --- |
| 완성 PNG 원본 | `planning/gym/art-source/` (위 파일 이름 그대로) |
| 검수 비교 이미지, 버린 생성 결과, 생성 기록 | `.local/gym-art/` (Git 제외) |
| 게임용 WebP 내보내기 | 체육관 화면과 썰매 연결 작업 때 정한다. 이번 작업에서는 만들지 않는다 |

## 검수

묶음마다 아래를 확인하고 `.local/gym-art/REPORT-{묶음}.md`에 적는다.

1. **통째 생성**: 각 장이 생성 한 번의 결과 그대로인가. 한 후처리는 전체 이동·확대·축소, 바깥 여백, 배경 지우기 중 무엇이었나.
2. **같은 인물**: 8단계를 게임 크기(높이 300px)로 줄여 가로로 나란히 놓은 비교 이미지에서 같은 산타(순록)로 보이는가. 이웃 단계가 구분되는가.
3. **정렬**: 코끝 위치와 발바닥(발굽) y가 모든 장에서 ±8px 안인가. 알파 128 기준으로 잰 값을 표로 남긴다.
4. **규칙**: 옷이 온전한가, 핏줄·근육 결·복근이 없는가, 순록 코가 갈색인가, 글자·그림자·바닥이 없는가.
5. **배경**: 어두운 남색(#1b2340)과 밝은 크림색(#f6efe1) 위에 깔았을 때 흰 테두리나 배경 찌꺼기가 없는가.
6. **썰매만**: 기준점 두 개의 좌표.

## 보고

묶음마다 짧게 보고한다.

| 칸 | 내용 |
| --- | --- |
| 만든 파일 | 파일 이름 목록 |
| 생성 횟수 | 장마다 생성한 횟수와 버린 이유(예: 머리 크기 다름, 빨간 코, 글자 생김) |
| 사용한 프롬프트 | 장마다 실제로 넣은 프롬프트 전문과 참고 그림 |
| 통째 생성 확인 | 장마다 "생성 1회 결과 + (전체 축소 / 여백 / 배경 지우기)" |
| 검수 결과 | 위 1~6 |
| 사용자에게 물을 것 | 그림체나 체형이 설계와 달라 판단이 필요한 곳 |
