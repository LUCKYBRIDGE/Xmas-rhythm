#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build the UI text fonts: assets/fonts/ui-medium.otf and ui-bold.otf.

Source: Pretendard Medium and Bold (OFL-1.1, Reserved Font Name "Pretendard"). A subset is a
Modified Version under the OFL, so the output is renamed "Snowfield Sans".
It keeps every character the game scripts, chart files, the web shell and the world pages use,
plus SPARE (common syllables), so small wording edits keep rendering.

    python3 tools/font_ui.py --source-dir /path/to/folder/with/Pretendard-*.otf
"""
import argparse
from pathlib import Path
import re
import string

from fontTools import subset
from fontTools.ttLib import TTFont


ROOT = Path(__file__).resolve().parent.parent
# Extra syllables that game copy commonly needs, so small wording edits do not break text.
SPARE = "가각간갈감갑값갔강같개거걱건걸검것게겠겨격견결경계고곡곤골곳공과관광괜교구국군굴굽권귀그극근글금기긴길김깊까깜깨꺼께꼭꽃꾸꿈끄끝나난날남납낮내냈너넓넘네녀년노놀높놓누눈느는늘능니다닥단달닭담답당대더덕던덜데도독돈돌동되된될두둘뒤드득든들듯등디따딱때떠떡또뜻라락란람랑래랜러런럼렇레려력련렬렵로록론롭료루류르른를름릅리린릴림립마막만많말맞매맨머먹먼멀멈메며면명몇모목몸못무문물뭐므미민밀밑바박반받발밤밥방배백버번벌범법벽변별병보복본볼봄부북분불붉비빛빠빨뻐사산살삼상새색생서석선설섬성세셔소속손솔송쇠수숙순술숨쉬쉽스슬습시식신실심십싱싶싸쌓써쓰씨아악안앉않알앞애야약양어억언얼엄업없었에엔여역연열엽였영예오옥온올옷와완왔왜외요용우운울움웃원월위유육윤으은을음응의이익인일읽잃임입있잊자작잔잘잠잡장재쟁저적전절점접정제져조족존졸좀종좋좌주죽준줄중줘쥐즈즉즐증지직진질집짓짜째쪽찌차착찬찰참창찾채책처천철첫청체쳐초촌총최추축춘출춤충취층치친칠침카커컵케코콤큰키타탁탄탈탕태터턴테토통투트특튼틀티파판팔패퍼페펴편평포표푸품풍프피필하학한할함합항해했행향허헌험헤혀현형호혹혼홍화확환활황회획효후훈훌휘휴흐흔흘희흰히힘"
WEIGHTS = {"Medium": "ui-medium.otf", "Bold": "ui-bold.otf"}
FAMILY = "Snowfield Sans"
SYMBOLS = "·…×÷→←↑↓★☆♪♩✓✕‹›«»“”‘’–—•°%‰№"


def used_text():
    chars = set(string.printable) | set(SYMBOLS) | set(SPARE)
    sources = [*ROOT.glob("scripts/*.gd"), *ROOT.glob("modes/**/*.gd"), *ROOT.glob("assets/audio/*.json"),
               *ROOT.glob("web/*.html"), *ROOT.glob("web/*.js"), *ROOT.glob("web/*.mjs"),
               *ROOT.glob("planning/world/**/*.mjs"), *ROOT.glob("planning/world/**/*.html"),
               *ROOT.glob("planning/world/**/*.js")]
    for path in sources:
        chars.update(ch for ch in path.read_text(encoding="utf-8") if ord(ch) > 127)
    return {ord(ch) for ch in chars if not 0x1D100 <= ord(ch) <= 0x1D1FF}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", required=True, help="folder holding Pretendard-Medium.otf and Pretendard-Bold.otf")
    args = parser.parse_args()
    wanted = used_text()
    for weight, output in WEIGHTS.items():
        source = Path(args.source_dir) / f"Pretendard-{weight}.otf"
        available = set(TTFont(source).getBestCmap())
        missing = sorted(chr(code) for code in wanted - available if 0xAC00 <= code <= 0xD7A3)
        if missing:
            raise SystemExit(f"{source.name} lacks Hangul: {''.join(missing)}")
        options = subset.Options()
        options.layout_features = ["kern", "liga", "tnum", "ccmp", "locl"]
        options.name_IDs = ["*"]
        options.notdef_outline = True
        font = subset.load_font(source, options)
        subsetter = subset.Subsetter(options)
        subsetter.populate(unicodes=sorted(wanted & available))
        subsetter.subset(font)
        for record in font["name"].names:
            if record.nameID in (1, 16):
                record.string = FAMILY
            elif record.nameID in (2, 17):
                record.string = weight
            elif record.nameID == 4:
                record.string = f"{FAMILY} {weight}"
            elif record.nameID == 6:
                record.string = f"SnowfieldSans-{weight}"
            elif record.nameID == 3:
                record.string = f"{FAMILY} {weight}; subset of Pretendard"
        target = ROOT / "assets/fonts" / output
        font.save(target)
        print(f"Wrote {target.relative_to(ROOT)}: {len(wanted & available)} glyphs, {target.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
