# 세계 배달 수령 캐릭터

`gift-receivers.webp`는 내장 ImageGen으로 만든 1536×1024 투명 자세 시트를 같은 크기의 WebP로 내보낸 파일이다. 위와 아래 두 줄을 왼쪽부터 읽는다. [수령 렌더러](../dispatch-receive.mjs)가 인물별 자세를 잘라서 그리며, 선물과 반짝임은 지도 착지점과 수령 타이밍에 맞춰 움직인다.

## 생성 프롬프트

> Create a transparent sprite atlas for an animated Christmas browser game, painterly modern storybook with soft warm golden highlights and readable graphics. Landscape 3:2, exact 3 columns x 2 rows equally sized cells, fully isolated with generous 10% transparent margin inside each cell, no overlap, no floor, no cast shadow, no background, no text, no gifts anywhere. Three wholly visible young children in each cell as a GROUP, same consistent identity, position, scale and feet baseline in all six frames, full bodies front-facing. Left child in rust knitted coat and mustard scarf, center child in forest-green knit coat and red hat, right child in indigo coat and coral scarf. Diverse children with naturally varying skin/hair, attire simple timeless storybook coats. Six POSES left-to-right: TOP1 all looking UP with anticipation, hands at waist; TOP2 all looking up and reaching UP with two open hands over head; TOP3 all with hands cupped together at upper chest, eyes on the spot between hands, bending knees slightly; BOTTOM1 all hugging an INVISIBLE small present against upper chest, hands apart and space between palms, big smiles; BOTTOM2 same holding an INVISIBLE present with chest high, joyfully bouncing on toes; BOTTOM3 all return to same chest-holding pose, smiles and eye contact. Let each child have a little separation, no touching. The empty space between hands is for us to insert separately animated parcels. Genuine alpha transparency, no checker, no arrows or frames. Slightly softened painterly shading, articulated gestures, expressive open faces, game-friendly silhouette. Make very clear hand pose differences between looking up, catching, hugging and bouncing.

## 정식 연주 뒤 목적지 배달에 쓰는 그림

| 게임 파일 | 그림과 편집 기준 |
| --- | --- |
| [arrival-santa.webp](arrival-santa.webp) | ImageGen으로 만든 산타·썰매·기울인 자루 한 장. 원화 1610×977의 비율과 투명 여백을 보존해 너비 640px로 내보냈다. 자루 입구의 청록 상자 중심은 원화의 약 (85%, 81%)다. 그림을 바꾸면 `delivery-arrival-scene.mjs`의 `sleighPose`에서도 입구 좌표를 맞춘다. |
| [arrival-parcels.webp](arrival-parcels.webp) | ImageGen으로 만든 포장 상자 4종. 512×512 투명 시트를 네 등분한다. 왼쪽 위부터 빨강·초록·금색·파랑 순서다. 그림 속 여백은 상자들이 회전할 때 리본이 잘리지 않게 한다. |
| [gift-receivers.webp](gift-receivers.webp) | 기존 지도 수령 장면과 자세·손 좌표를 공유한다. 선물비의 마지막 큰 상자는 아이가 팔을 뻗은 위치에서 손에 안긴 상자로 이어진다. |

편집용 투명 PNG 원본은 [산타와 자루](../art-source/arrival-santa.png)와 [포장 상자 4종](../art-source/arrival-parcels.png)이다. 웹 빌드는 위 표의 WebP 파일만 사용한다.

산타, 상자, 아이는 독립 레이어다. 낙하 위치는 나라별 지도에서 구하고, `delivery-arrival-scene.mjs`가 그 시각에 있는 자루 입구에서 착지점으로 그린다. 포장 상자는 대표 수량만 그리며 실제 수량은 게임 정산 영수증에서 받는다.

### 산타 생성 프롬프트

> Illustration-story, single production game sprite on genuine transparent alpha. Wide landscape cutout. A beautifully painted storybook Santa is IN a small airborne deep crimson lacquered sleigh with gold curled runners, in three-quarter side view. Whole sleigh goes across the canvas horizontally. Santa's cheerful expressive face and white beard are visible looking down to the right. The most important action: leaning over the right side, Santa uses both mittens to TIP a large claret velvet toy sack, its rolled golden lip clearly open and pointing down-right, protruding well beyond the right edge of the sleigh. One teal parcel with gold ribbon is just visible inside the mouth, no parcels outside the sack. A small curved runner, star motif and carved wood details. Animated film quality, warm honey highlights, cream fur, shapes readable as a small sprite on a dark teal map. Isolated single connected silhouette composition filling the frame with all edges inside a 5% margin. No text, no sky, no snow ground, no extraneous floating objects, no reindeer, no drop shadow, no background. No motion trails or sparkles; those are animated in game.

### 선물 상자 생성 프롬프트

> Illustration-story. Create a 2 by 2 evenly spaced square sprite atlas on a genuine transparent background. Four separate iconic Christmas parcel sprites for a hand-painted children's storybook game. Each quadrant has exactly one complete, centered small wrapped box with substantial transparent margin all around. All four have the same three-quarter isometric view of the top face and two sides, bold jewel colors, a large readable silhouette, delightful thick looped satin bow and lightly textured paper. TOP LEFT a holly-red square box with a buttery gold cross ribbon; TOP RIGHT a spruce-green parcel with pale gold ribbon, BOTTOM LEFT a golden ochre box with a cranberry red ribbon, BOTTOM RIGHT a periwinkle-blue box with a pale silver ribbon. Gently paint tiny festive star or dot motifs on the side panels. Rich warm golden rim light from upper left. The boxes are compact, lively, volumetric, legible at 20px on a dark background. Use clean silhouettes; no detached objects, cast shadows, ambient glow, ground, dividers, typography, letters, labels, text, flakes, or background of any kind. Equal box size and equal quadrant centers, keep a broad gap between all four objects. Full box and loops inside each cell.
