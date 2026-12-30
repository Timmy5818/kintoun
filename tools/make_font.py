#!/usr/bin/env python3
"""把 Noto Sans 裁到只剩台詞會用到的字。需要 fonttools。
用法：make_font.py <NotoSansJP[wght].ttf> <NotoSansTC[wght].ttf>（都在 fonts.google.com/noto）
內建台詞（src/lines.rs）日文 → JP 字型，繁中翻譯 → TC 字型；其他語言的翻譯用系統字型；繁中字型沒有「戦」這類日文漢字，不能共用一套。"""
import re, sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
R = Path(__file__).resolve().parent.parent
rs = (R/"src/lines.rs").read_text("utf-8")
q = lambda part: re.findall(r'"((?:[^"\\]|\\.)*)"', part)
ja = q(rs.split("pub const JA")[1].split("];")[0])
zh = q(rs.split("// zh")[1].split("],")[0])
lines = [[a, b] for a, b in zip(ja, zh)]
for src, name, text in ((sys.argv[1], "JP", "".join(l[0] for l in lines) + "Z"), (sys.argv[2], "TC", "".join("".join(l[1:]) for l in lines))):
    f = instancer.instantiateVariableFont(TTFont(src), {"wght": 500})
    missing = {c for c in text if ord(c) not in f.getBestCmap()}
    assert not missing, f"{name} 字型沒有這些字：{missing}"
    o = subset.Options(); o.layout_features = []; o.hinting = False; o.name_IDs = [0, 1, 2, 13, 14]
    s = subset.Subsetter(o); s.populate(text=text); s.subset(f)
    out = R/f"assets/font/NotoSans{name}-subset.ttf"; f.save(out); print(out.name, out.stat().st_size, "bytes")
