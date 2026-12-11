// 산타 체육관 그림 73장의 목록(planning/gym/art-manifest.json)을 만든다.
// 장마다 파일, 생성 크기, 완성 크기, 참고 그림, 완성된 영어 프롬프트, 정렬 기준점이 들어 있다.
// 규칙과 순서는 planning/santa-gym-art.md, 사용법은 skills/santa-gym-art/SKILL.md.
// 실행: node tools/gym_art_manifest.mjs  (목록을 고치면 이 파일을 고치고 다시 실행한다)
import { writeFileSync, mkdirSync } from "node:fs";

const SOURCE = "planning/gym/art-source";
const STYLE_REFS = ["assets/art/sleigh.webp", "assets/art/santa-delivery-result.webp", "planning/world/art/arrival-santa.webp"];

const BASE = "Painterly storybook illustration for a cozy Christmas mobile game, matching the reference images' warm oil-paint style with soft brush strokes, cream fur and soft golden rim light. Genuine transparent background, no floor, no shadow, no text, no letters or numbers, no frame, no border. The whole subject inside the canvas with a generous transparent margin.";
const CHARACTER = "Single character, full body, facing the viewer straight on, standing on an invisible baseline near the bottom of the canvas, centered, portrait canvas. Expressive friendly face, readable silhouette at small size.";

const SANTA_LOOK = "A jolly grandfatherly Santa Claus, white curly beard, rosy cheeks, red velvet suit with cream fur trim, black belt with gold buckle, red mittens, black boots, red hat with fur pom-pom.";
const SANTA_RULES = "The suit stays fully on and intact; strength is shown only by the silhouette of the clothing, with no visible muscles, veins or abs. Always cute and warm, cartoon exaggeration, never a realistic bodybuilder.";
const REINDEER_LOOK = "A friendly young reindeer, warm brown fur, cream chest and muzzle, an ordinary brown nose (never red), red harness strap with a row of small gold bells around the neck, bright round eyes.";
const REINDEER_RULES = "Strength is shown by body silhouette and fur volume only, no visible muscles or veins. Round, friendly storybook style, not a realistic deer, not resembling any famous reindeer character.";

const SANTA_TIERS = [
  ["헐렁 산타", "thin and tired, suit loose and baggy, sleeves covering the backs of his hands, drooping shoulders about 1.6 head-widths wide, small belly, one bead of sweat but still smiling"],
  ["포근 산타", "round soft belly and rounded shoulders about 2.0 head-widths wide, exactly like the reference sheet, warm smile"],
  ["탄탄 산타", "belly smaller, shoulders straightening to about 2.3 head-widths, sleeves starting to fill, determined eyes"],
  ["힘센 산타", "chest filling the suit, thick arms, waist looks narrower at the belt, shoulders about 2.7 head-widths, confident grin"],
  ["근육 산타", "inverted-triangle upper body, sleeves and shoulders taut, shoulders about 3.1 head-widths, sly grin"],
  ["장사 산타", "cartoon exaggeration begins, forearms about 0.8 of the head size, shoulders about 3.5 head-widths, proudly puffed chest"],
  ["거인 산타", "forearms as big as his head, legs thick and planted wide, shoulders about 4.0 head-widths, hearty laugh"],
  ["전설의 근육산타", "maximum size, shoulders about 4.4 head-widths, thin gold embroidery added along the fur trim, winking with a big smile"],
];
const REINDEER_TIERS = [
  ["아기 순록", "small body, thin long wobbly legs, tiny antler buds about 0.6 head-widths, shy round eyes"],
  ["꼬마 순록", "two-tined antlers about 1.0 head-width, exactly like the reference sheet, bright smile"],
  ["씩씩 순록", "sturdier legs, chest out, three-tined antlers about 1.4 head-widths, brave eyes"],
  ["튼튼 순록", "thick neck and broad chest, four-tined antlers about 1.8 head-widths, confident snort"],
  ["힘센 순록", "bulging shoulders and thighs, antlers about 2.3 head-widths, sly grin"],
  ["질주 순록", "cartoon exaggeration begins, fluffy mane-like chest fur blowing, antlers as wide as the body about 2.8 head-widths, proud"],
  ["하늘 순록", "tree-like antlers about 3.4 head-widths, faint starlight dust on the hooves, hearty snort"],
  ["전설의 별빛 순록", "maximum size, antlers about 4.0 head-widths with a tiny star glow at each tip, winking"],
];
const SANTA_POSE = {
  a: tier => tier <= 2 ? "standing relaxed, arms slightly away from the body" : "standing relaxed and confident, arms slightly away from the body",
  b: tier => tier <= 2 ? "trying to flex both arms but wobbling a little, cute effortful face" : "proud flex pose, both arms raised to the sides with elbows bent and mittens near the head, chest out",
};
const REINDEER_POSE = {
  a: () => "standing on four legs facing the viewer",
  b: tier => tier <= 2 ? "hopping up playfully and about to plop down on its bottom, cute surprised face" : "rearing up proudly on the hind legs with front hooves raised, hind hooves on the baseline",
};

const items = [];
const add = item => items.push(item);

// 묶음 1 · 설정화
add({ id: "santa-sheet", batch: 1, title: "설정화 · 정면 산타(체형 2, 자세 A)", file: `${SOURCE}/santa-sheet.png`,
  generate: "1024x1536", final: "1024x1536", references: STYLE_REFS,
  prompt: `${BASE} ${CHARACTER} ${SANTA_LOOK} Round soft belly and rounded shoulders, arms relaxed at his sides, warm smile. ${SANTA_RULES}` });
add({ id: "reindeer-sheet", batch: 1, title: "설정화 · 정면 순록(체형 2, 자세 A)", file: `${SOURCE}/reindeer-sheet.png`,
  generate: "1024x1536", final: "1024x1536", references: STYLE_REFS,
  prompt: `${BASE} ${CHARACTER} ${REINDEER_LOOK} Standing on four legs facing the viewer, small two-tined antlers, cheerful smile. ${REINDEER_RULES}` });

// 묶음 2·3 · 정면 산타와 순록 체형 1~8 × 자세 A·B
for (const [kind, batch, tiers, poses, look, rules, anchor] of [
  ["santa", 2, SANTA_TIERS, SANTA_POSE, SANTA_LOOK, SANTA_RULES, { nose: [512, 330], feetY: 1440 }],
  ["reindeer", 3, REINDEER_TIERS, REINDEER_POSE, REINDEER_LOOK, REINDEER_RULES, { nose: [512, 620], feetY: 1440 }],
]) {
  tiers.forEach(([name, build], i) => {
    const tier = i + 1;
    for (const pose of ["a", "b"]) {
      const same = kind === "santa"
        ? "Same Santa as the reference sheet: identical face, beard, hat and suit colors, same head size."
        : "Same reindeer as the reference sheet: identical face, fur colors, brown nose, red harness with gold bells, same head size. Antler tips fully inside the canvas.";
      add({ id: `${kind}-t${tier}-${pose}`, batch, title: `${kind === "santa" ? "산타" : "순록"} 체형 ${tier} ${name} · 자세 ${pose.toUpperCase()}`,
        file: `${SOURCE}/${kind}-t${tier}-${pose}.png`, generate: "1024x1536", final: "1024x1536",
        references: [`${SOURCE}/${kind}-sheet.png`, ...STYLE_REFS.slice(0, 1)], anchor,
        prompt: `${BASE} ${CHARACTER} ${look} ${same} Body build: ${build}. Pose: ${poses[pose](tier)}. ${rules}` });
    }
  });
}

// 묶음 4 · 썰매 뒷모습(순록 체형 2는 지금 그림을 쓴다)
for (const tier of [1, 3, 4, 5, 6, 7, 8]) {
  add({ id: `sleigh-r${tier}`, batch: 4, title: `썰매 뒷모습 · 순록 체형 ${tier} ${REINDEER_TIERS[tier - 1][0]}`,
    file: `${SOURCE}/sleigh-r${tier}.png`, generate: "1024x1024", final: "620x620",
    references: ["assets/art/sleigh.webp", `${SOURCE}/reindeer-t${tier}-a.png`],
    report: ["썰매 바닥 가운데 기준점(지금 그림의 x 50%, y 92%) 620×620 좌표", "썰매 위치 기준점(지금 그림의 위쪽 69%) 높이"],
    prompt: `${BASE} Game sprite matching the first reference image in composition and style: seen from behind, Santa (back view, red hat and suit, the same as the reference) sits in a red and gold sleigh with a burlap gift sack tied with a red bow and a few wrapped presents; two reindeer seen from behind fly ahead at the top, red reins running from the reindeer to the sleigh. Redraw the whole scene; do not copy any part of the reference. The two reindeer have the body and antlers of this stage: ${REINDEER_TIERS[tier - 1][1]}. Brown noses, red harness with gold bells. If the antlers need room, place the sleigh a little lower. Antler tips fully visible.` });
}

// 묶음 5 · 방 배경과 기구·메달 카드
const ROOM = "A cozy North Pole gym interior seen from the front: warm wooden floor, soft warm lamps, a large window with a snowy night outside, garlands. The lower center is an empty open floor where two characters will stand. The left wall and floor are empty spots for Santa's equipment, the right wall and floor are empty spots for the reindeer's equipment. No people, no animals, no equipment, no text.";
add({ id: "room", batch: 5, title: "체육관 방 배경", file: `${SOURCE}/room.png`, generate: "1024x1536", final: "1024x1536",
  references: STYLE_REFS, opaque: true,
  prompt: `Painterly storybook illustration for a cozy Christmas mobile game, matching the reference images' warm oil-paint style, full opaque background scene, portrait canvas. ${ROOM}` });
add({ id: "room-gold", batch: 5, title: "체육관 방 배경 · 둘 다 레벨 50(금빛)", file: `${SOURCE}/room-gold.png`, generate: "1024x1536", final: "1024x1536",
  references: [`${SOURCE}/room.png`, ...STYLE_REFS.slice(0, 1)], opaque: true,
  prompt: `Painterly storybook illustration for a cozy Christmas mobile game, full opaque background scene, portrait canvas, the same room layout and camera as the first reference image, newly painted as a celebration version: golden garlands, gold trim on the walls, warm golden glow and a few floating golden sparkles. ${ROOM}` });

const PROPS = [
  [2, "a pair of small red-and-gold dumbbells", "a wicker basket full of fresh carrots"],
  [5, "a plate of Christmas cookies with a glass of milk", "a small wooden wall rack hanging a red harness strap with gold bells"],
  [7, "a coiled candy-cane striped jump rope", "a small sled-pulling training tire with a red rope"],
  [10, "a bronze medal hanging on a red ribbon, embossed with a flexing Santa silhouette", "a bronze medal hanging on a red ribbon, embossed with a hoof print"],
  [12, "a snowman-shaped punching bag hanging from a small wooden stand", "a short curved section of snowy running track with lane lines"],
  [17, "a pull-up bar shaped like a red brick chimney", "a small hurdle made of fluffy white clouds on golden legs"],
  [20, "a silver medal hanging on a red ribbon, embossed with a flexing Santa silhouette", "a silver medal hanging on a red ribbon, embossed with a hoof print"],
  [24, "a pair of big heavy dumbbells with candy-red plates", "a star-shaped bale of golden hay"],
  [27, "a workout bench shaped like a small red-and-gold sleigh", "an arched window with green aurora glowing outside"],
  [30, "a gold medal hanging on a red ribbon, embossed with a flexing Santa silhouette", "a gold medal hanging on a red ribbon, embossed with a hoof print"],
  [34, "a barbell with two iceberg-shaped weights", "a pennant flag with a comet emblem on a short pole"],
  [40, "an iridescent rainbow medal hanging on a red ribbon, embossed with a flexing Santa silhouette", "an iridescent rainbow medal hanging on a red ribbon, embossed with a hoof print"],
  [44, "a weight plate shaped like a crescent moon", "a small hanging ceiling ornament of a constellation: five golden stars linked by thin golden lines"],
  [47, "a cute elf coach plush doll wearing a whistle", "a large hanging ceiling ornament of a constellation: many golden stars linked by thin golden lines, fuller than a small one"],
  [50, "a legendary golden trophy topped with a tiny flexing Santa figure", "a legendary golden trophy topped with a golden hoof print and a star"],
];
for (const [level, santa, reindeer] of PROPS) {
  for (const [side, thing] of [["santa", santa], ["reindeer", reindeer]]) {
    add({ id: `item-${level}-${side}`, batch: 5, title: `기구 · 레벨 ${level} ${side === "santa" ? "산타" : "순록"} 쪽`,
      file: `${SOURCE}/item-${level}-${side}.png`, generate: "1024x1024", final: "512x512", references: STYLE_REFS.slice(0, 1),
      prompt: `${BASE} Single game prop: ${thing}. Three-quarter view from slightly above, centered with a 10% transparent margin, readable at small size.` });
  }
}

const manifest = {
  about: "산타 체육관 그림 목록. 규칙: planning/santa-gym-art.md. 사용법: skills/santa-gym-art/SKILL.md. 이 파일은 tools/gym_art_manifest.mjs가 만든다.",
  rule: "한 장 = 이미지 생성 한 번의 결과 전체. 허용 후처리: 전체 이동·확대·축소, 바깥 여백, 배경 지우기. 부분 붙이기·부분 변형·인페인팅·합성·시트 오려 쓰기 금지.",
  batches: { 1: "캐릭터 설정화", 2: "정면 산타", 3: "정면 순록", 4: "썰매 뒷모습", 5: "방과 기구" },
  count: items.length,
  items,
};
mkdirSync("planning/gym", { recursive: true });
writeFileSync("planning/gym/art-manifest.json", `${JSON.stringify(manifest, null, 2)}\n`);
console.log(`planning/gym/art-manifest.json: ${items.length}장`, Object.entries(manifest.batches).map(([b, n]) => `${b} ${n} ${items.filter(i => i.batch === Number(b)).length}`).join(" · "));
