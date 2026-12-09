#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build assets/fonts/village-ui-extra.ttf: glyphs the game text uses that the village-ui subset lacks.

Source: Noto Sans KR Regular (OFL), the same design as village-ui (Noto Sans CJK KR Regular).
Needs fontTools:  python3 tools/font_fallback.py --source /path/to/NotoSansKR-Regular.ttf
"""
import argparse
from pathlib import Path
import re

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
PRIMARY = ROOT / "assets/fonts/village-ui.otf"
OUTPUT = ROOT / "assets/fonts/village-ui-extra.ttf"
# Extra syllables that game copy commonly needs, so small wording edits do not break text.
SPARE = "가각간갈감갑값갔강같개거걱건걸검것게겠겨격견결경계고곡곤골곳공과관광괜교구국군굴굽권귀그극근글금기긴길김깊까깜깨꺼께꼭꽃꾸꿈끄끝나난날남납낮내냈너넓넘네녀년노놀높놓누눈느는늘능니다닥단달닭담답당대더덕던덜데도독돈돌동되된될두둘뒤드득든들듯등디따딱때떠떡또뜻라락란람랑래랜러런럼렇레려력련렬렵로록론롭료루류르른를름릅리린릴림립마막만많말맞매맨머먹먼멀멈메며면명몇모목몸못무문물뭐므미민밀밑바박반받발밤밥방배백버번벌범법벽변별병보복본볼봄부북분불붉비빛빠빨뻐사산살삼상새색생서석선설섬성세셔소속손솔송쇠수숙순술숨쉬쉽스슬습시식신실심십싱싶싸쌓써쓰씨아악안앉않알앞애야약양어억언얼엄업없었에엔여역연열엽였영예오옥온올옷와완왔왜외요용우운울움웃원월위유육윤으은을음응의이익인일읽잃임입있잊자작잔잘잠잡장재쟁저적전절점접정제져조족존졸좀종좋좌주죽준줄중줘쥐즈즉즐증지직진질집짓짜째쪽찌차착찬찰참창찾채책처천철첫청체쳐초촌총최추축춘출춤충취층치친칠침카커컵케코콤큰키타탁탄탈탕태터턴테토통투트특튼틀티파판팔패퍼페펴편평포표푸품풍프피필하학한할함합항해했행향허헌험헤혀현형호혹혼홍화확환활황회획효후훈훌휘휴흐흔흘희흰히힘"


def used_text():
    chars = set()
    # Charts and the selected destination both supply text to the Godot UI.
    for path in [*ROOT.glob("scripts/*.gd"), *ROOT.glob("modes/**/*.gd"), *ROOT.glob("assets/audio/*.json"),
                 ROOT / "planning/world/data/regions.mjs"]:
        for literal in re.findall(r'"([^"\n]*)"', path.read_text(encoding="utf-8")):
            chars.update(ch for ch in literal if ord(ch) > 127)
    return chars


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, help="Noto Sans KR Regular TTF")
    args = parser.parse_args()
    primary = set(TTFont(PRIMARY).getBestCmap())
    source = TTFont(args.source)
    available = set(source.getBestCmap())
    wanted = {ord(ch) for ch in used_text() | set(SPARE)} - primary
    missing = sorted(chr(code) for code in wanted - available)
    if any(0xAC00 <= ord(ch) <= 0xD7A3 for ch in missing):
        raise SystemExit("Source font lacks Hangul: " + "".join(missing))
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    font = subset.load_font(args.source, options)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=sorted(wanted & available))
    subsetter.subset(font)
    for record in font["name"].names:
        if record.nameID in (1, 4):
            record.string = "Snowfield UI Extra" + (" Regular" if record.nameID == 4 else "")
        elif record.nameID == 6:
            record.string = "SnowfieldUIExtra-Regular"
    font.save(OUTPUT)
    print(f"Wrote {OUTPUT.relative_to(ROOT)} with {len(wanted & available)} glyphs")


if __name__ == "__main__":
    main()
