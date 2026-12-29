#!/usr/bin/env python3
"""列出程式用到的開源套件與授權 → docs/THIRD_PARTY.md。要先裝好 Rust 與 Flutter（.tools/flutter）。"""
import json, os, re, subprocess
from pathlib import Path
R = Path(__file__).resolve().parent.parent
seen = {}
for t in ("x86_64-apple-darwin", "aarch64-apple-darwin", "x86_64-pc-windows-msvc"):
    m = json.loads(subprocess.run(["cargo", "metadata", "--format-version=1", "--locked", "--filter-platform", t], cwd=R, capture_output=True, check=True).stdout)
    used, todo = set(), [m["resolve"]["root"]]
    nodes = {n["id"]: n for n in m["resolve"]["nodes"]}
    while todo:
        i = todo.pop()
        if i in used: continue
        used.add(i)
        todo += [d["pkg"] for d in nodes[i]["deps"] if any(k["kind"] is None for k in d["dep_kinds"])]
    for p in m["packages"]:
        if p["id"] in used and p["name"] != "kumohane": seen[p["name"], p["version"]] = (p["license"] or "見專案說明", p["repository"] or "")
# 設定視窗（Flutter）用到的 Dart 套件：只算程式真的會用到的，不含測試工具
env = dict(os.environ, PATH=f"{R}/.tools/flutter/bin:" + os.environ["PATH"])
d = json.loads(subprocess.run(["flutter", "pub", "deps", "--json"], cwd=R / "app", env=env, capture_output=True, check=True).stdout)
pk = {p["name"]: p for p in d["packages"]}
used, todo = set(), list(pk[d["root"]]["directDependencies"])
while todo:
    n = todo.pop()
    if n in used or n not in pk: continue
    used.add(n); todo += pk[n]["dependencies"]
cache = Path(os.environ.get("PUB_CACHE", Path.home() / ".pub-cache")) / "hosted/pub.dev"
def kind(t):
    if "Apache License" in t: return "Apache-2.0"
    if "Mozilla Public License Version 2.0" in t: return "MPL-2.0（只有 Linux 用到，原始碼在 pub.dev）"
    if "Permission is hereby granted, free of charge" in t: return "MIT"
    if "Redistribution and use in source and binary forms" in t: return "BSD-3-Clause" if "Neither the name" in t else "BSD-2-Clause"
    return "見專案說明"
dart = {}
for n in sorted(used):
    p = pk[n]
    if p["source"] == "sdk": dart[n] = (p["version"], "BSD-3-Clause", "https://github.com/flutter/flutter"); continue
    f = cache / f"{n}-{p['version']}" / "LICENSE"
    dart[n] = (p["version"], kind(f.read_text("utf-8", "ignore")) if f.exists() else "見專案說明", f"https://pub.dev/packages/{n}")
out = ["# 使用的開源軟體 / Third-party software", "",
       "## 悟空本體與設定資料（Rust）", "",
       "| 名稱 | 版本 | 授權 |", "|---|---|---|"]
out += [f"| [{n}]({r}) | {v} | {l} |" if r else f"| {n} | {v} | {l} |" for (n, v), (l, r) in sorted(seen.items())]
out += ["", "## 設定視窗的畫面（Flutter / Dart）", "", "| 名稱 | 版本 | 授權 |", "|---|---|---|"]
out += [f"| [{n}]({u}) | {v} | {l} |" for n, (v, l, u) in dart.items()]
out += ["", "## 其他", "", "| 項目 | 授權 |", "|---|---|",
        "| [Noto Sans JP / TC](https://fonts.google.com/noto)（內嵌部分字元） | SIL Open Font License 1.1，全文見 `assets/font/OFL.txt` |",
        "| [lobe-icons](https://github.com/lobehub/lobe-icons)（AI 工具圖示） | MIT，全文見 `app/assets/logo/LICENSE`；各標誌屬於各公司 |",
        ""]
(R / "docs/THIRD_PARTY.md").write_text("\n".join(out), "utf-8")
print(len(seen), "個 Rust 套件，", len(dart), "個 Dart 套件"); bad = [k for k, (l, _) in seen.items() if "GPL" in l and "OR" not in l] + [n for n, (_, l, _) in dart.items() if "GPL" in l or l == "見專案說明"]; print("需要注意：", bad or "沒有")
