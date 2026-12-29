#!/usr/bin/env python3
"""從 assets/brand/ 的原圖產生全部圖示：程式圖示、選單列／工作列小圖、Flutter 設定視窗的圖示。

原圖由 tools/make_logo.swift 畫（要 macOS）；這支只需要 pillow，Windows 也能跑。
icns 直接寫檔案格式，所以不必 macOS 的 iconutil。
"""
import io, struct, sys
from pathlib import Path
from PIL import Image


def write_icns(img, path):
    """ICNS 容器：'icns' + 總長 + 一串 (型別, 長度, PNG)。macOS 10.7 之後認得內嵌 PNG，
    所以不需要 iconutil。"""
    kinds = [(b"ic07", 128), (b"ic08", 256), (b"ic09", 512), (b"ic10", 1024),
             (b"ic11", 32), (b"ic12", 64), (b"ic13", 256), (b"ic14", 512)]
    chunks = b""
    for tag, n in kinds:
        buf = io.BytesIO()
        img.resize((n, n), Image.LANCZOS).save(buf, "PNG", optimize=True)
        b = buf.getvalue()
        chunks += tag + struct.pack(">I", len(b) + 8) + b
    path.write_bytes(b"icns" + struct.pack(">I", len(chunks) + 8) + chunks)


def tray(path, n=64):
    """裁掉空白、放進正方形；選單列和工作列都是正方形的位置"""
    im = Image.open(path).convert("RGBA")
    im = im.crop(im.getbbox())
    side = max(im.size)
    sq = Image.new("RGBA", (side, side))
    sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    return sq.resize((n, n), Image.LANCZOS)


if __name__ == "__main__":
    R = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
    A, B = R / "assets", R / "assets" / "brand"
    icon = Image.open(B / "icon-1024.png").convert("RGBA")

    icon.save(A / "icon.png")
    icon.save(A / "icon.ico", sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
    write_icns(icon, A / "icon.icns")
    icon.resize((256, 256), Image.LANCZOS).save(A / "ui" / "icon.png")
    # macOS 用黑的（系統當範本圖，深色選單列會自動變白）；Windows 依工作列深淺挑
    tray(B / "tray-black.png").save(A / "tray.png")
    tray(B / "tray-white.png").save(A / "tray-white.png")

    icon.resize((256, 256), Image.LANCZOS).save(R / "app" / "assets" / "icon.png")
    ap = R / "app" / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    for n in (16, 32, 64, 128, 256, 512, 1024):
        icon.resize((n, n), Image.LANCZOS).save(ap / f"app_icon_{n}.png")
    icon.save(R / "app" / "windows" / "runner" / "resources" / "app_icon.ico",
              sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
    print("圖示全部產生完畢")
