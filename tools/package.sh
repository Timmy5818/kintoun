#!/bin/zsh
# 做出 Mac 的安裝檔 → dist/（要有 Xcode 與 Flutter），每種晶片各兩個：
# dmg：拖到「應用程式」就好，兩個功能都有。pkg：可以選要裝「AI 聊天視窗」「桌面寵物」；之後再執行一次就能改選。
# 正式發布一律用雲端打包（.github/workflows/build.yml），Windows 版也在那裡做。
set -e; setopt null_glob
cd "$(dirname "$0")/.."; ROOT=$PWD; T=$ROOT/.tools
export PATH=$T/flutter/bin:$T/bin:$T/venv/bin:$HOME/.cargo/bin:$PATH MACOSX_DEPLOYMENT_TARGET=11.0
# 不要把本機的使用者路徑留在公開的程式裡
export RUSTFLAGS="--remap-path-prefix=$HOME=/build"
V=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -1); N=KumohaneAI-$V
mkdir -p dist
[ -x $T/venv/bin/dmgbuild ] || { python3 -m venv $T/venv && $T/venv/bin/pip install -q dmgbuild==1.6.5; }

# 設定畫面（Flutter）只做一次，兩種晶片都在裡面；裝進 dmg 前再拆成單一晶片，檔案比較小
ui_mac() {
  (cd app && flutter build macos --release --build-name=$V)
  UI=$ROOT/app/build/macos/Build/Products/Release/KumohaneSettings.app
}

mac() { # 目標 晶片 檔名
  cargo build --release --target $1
  local D=$(mktemp -d); local A="$D/Kumohane AI.app"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
  cp target/$1/release/kumohane "$A/Contents/MacOS/"; cp assets/icon.icns "$A/Contents/Resources/"
  sed "s/@VERSION@/$V/" packaging/Info.plist > "$A/Contents/Info.plist"
  # Finder 顯示的名稱（各語言都是 Kumohane AI）
  for L in packaging/*.lproj; do cp -R "$L" "$A/Contents/Resources/"; done
  ditto "$UI" "$A/Contents/Resources/KumohaneSettings.app"
  # 只留這台 Mac 用得到的晶片
  find "$A/Contents/Resources/KumohaneSettings.app" -type f | while read f; do
    if lipo -info "$f" 2>/dev/null | grep -q "Architectures in the fat file"; then lipo -thin $2 "$f" -output "$f.thin" && mv "$f.thin" "$f"; fi
  done
  # 先簽裡面的，再簽外面的；沒有簽章的 ARM 程式會直接被系統擋下
  codesign --force --deep --sign - "$A/Contents/Resources/KumohaneSettings.app"
  codesign --force --sign - "$A"; codesign --verify --strict --deep "$A"
  pkg "$A" $2 $3
  # dmg 是全部安裝：App 裡放個記號，以前用 pkg 少裝了什麼都不算數
  touch "$A/Contents/Resources/all"; codesign --force --sign - "$A"; codesign --verify --strict --deep "$A"
  rm -f dist/$N-$3.dmg
  $T/venv/bin/dmgbuild -s packaging/dmg.py -D app="$A" -D icon=assets/icon.icns -D bg=packaging/dmg.png "Kumohane AI" dist/$N-$3.dmg
  rm -rf "$D"
}


# pkg：App 本體一定裝；兩個元件各是一個沒有檔案、只放記號的小 pkg。
# 記號放在 /Library/Application Support/KumohaneAI/components（不能放進 App 裡，會破壞簽章）
pkg() { # App 晶片 檔名
  local R=$(mktemp -d) C="/Library/Application Support/KumohaneAI/components"
  mkdir -p $R/root $R/s-app $R/s-chat $R/s-pet
  ditto "$1" "$R/root/Kumohane AI.app"
  pkgbuild --analyze --root $R/root $R/comp.plist >/dev/null
  plutil -replace 0.BundleIsRelocatable -bool NO $R/comp.plist
  # 3.0.0 以前叫筋斗雲：關掉舊程式、刪掉舊的 App 和記號（設定資料夾留著，新版第一次打開會搬過去）
  printf '#!/bin/sh\npkill -x kumohane 2>/dev/null; pkill -x KumohaneSettings 2>/dev/null; pkill -x kintoun 2>/dev/null; pkill -x KintounSettings 2>/dev/null\nrm -rf "/Applications/筋斗雲.app" "/Library/Application Support/Kintoun"; exit 0\n' > $R/s-app/preinstall
  # 3.0.0 以前叫筋斗雲：舊的開機啟動（Kintoun.plist）指向已經刪掉的程式，換成新的，不必等使用者先打開一次
  cat > $R/s-app/postinstall <<SH
#!/bin/sh
rm -rf "$C"; mkdir -p "$C"
U=\$(stat -f %Su /dev/console); H=\$(dscl . -read "/Users/\$U" NFSHomeDirectory 2>/dev/null | awk '{print \$2}')
if [ -n "\$H" ] && [ -f "\$H/Library/LaunchAgents/Kintoun.plist" ]; then
  P="\$H/Library/LaunchAgents/KumohaneAI.plist"
  printf '%s\\n' '<?xml version="1.0" encoding="UTF-8"?>' '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' '<plist version="1.0"><dict>' '<key>Label</key><string>KumohaneAI</string>' '<key>ProgramArguments</key><array><string>/Applications/Kumohane AI.app/Contents/MacOS/kumohane</string><string>--login</string></array>' '<key>RunAtLoad</key><true/>' '</dict></plist>' > "\$P"
  chown "\$U" "\$P"; rm -f "\$H/Library/LaunchAgents/Kintoun.plist"
fi
exit 0
SH
  # 選擇畫面（packaging/pane）把勾選的寫在使用者的檔案裡，只認一小時內的；沒有這個檔案（用指令安裝）就照 pkg 的選項。
  # pet 是最後一個，用完就刪掉，下次才不會用到舊的選擇
  for c in chat pet; do cat > $R/s-$c/postinstall <<SH
#!/bin/sh
U=\$(stat -f %Su /dev/console); H=\$(dscl . -read "/Users/\$U" NFSHomeDirectory 2>/dev/null | awk '{print \$2}')
F="\$H/Library/Preferences/io.github.timmy5818.kumohane.setup"; ok=1
if [ -n "\$H" ] && [ -n "\$(find "\$F" -mmin -60 2>/dev/null)" ] && ! grep -qx $c "\$F"; then ok=0; fi
[ $c = pet ] && rm -f "\$F"
[ \$ok = 1 ] && mkdir -p "$C" && touch "$C/$c"
exit 0
SH
  done
  chmod +x $R/s-*/*
  pkgbuild --quiet --root $R/root --component-plist $R/comp.plist --install-location /Applications \
    --scripts $R/s-app --identifier io.github.timmy5818.kintoun --version $V $R/app.pkg
  for c in chat pet; do
    pkgbuild --quiet --nopayload --scripts $R/s-$c --identifier io.github.timmy5818.kintoun.$c --version $V $R/$c.pkg
  done
  # 有圖片的選擇畫面
  local P=$R/plugins/Kumohane.bundle/Contents
  mkdir -p $P/MacOS $P/Resources $R/res
  clang -fobjc-arc -O2 -bundle -arch x86_64 -arch arm64 ${=PANE_FLAGS:-} -framework Cocoa -framework InstallerPlugins -o $P/MacOS/Kumohane packaging/pane/Pane.m
  ibtool --compile $P/Resources/Pane.nib packaging/pane/Pane.xib
  cp packaging/pane/Info.plist $P/; cp packaging/pane/InstallerSections.plist $R/plugins/; cp -R packaging/setup $P/Resources/
  codesign --force --sign - $R/plugins/Kumohane.bundle
  cp packaging/pkg-side.png $R/res/side.png
  cat > $R/dist.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
  <title>Kumohane AI $V</title>
  <background file="side.png" mime-type="image/png" alignment="bottomleft" scaling="none"/>
  <options customize="never" require-scripts="false" hostArchitectures="$2"/>
  <domains enable_localSystem="true"/>
  <choices-outline>
    <line choice="app"/>
    <line choice="chat"/>
    <line choice="pet"/>
  </choices-outline>
  <choice id="app" visible="false" title="Kumohane AI"><pkg-ref id="io.github.timmy5818.kintoun"/></choice>
  <choice id="chat" title="AI 聊天視窗" description="和 Claude Code、Antigravity、SSH 遠端等 AI 聊天的視窗。"><pkg-ref id="io.github.timmy5818.kintoun.chat"/></choice>
  <choice id="pet" title="桌面寵物" description="待在桌面上、跟著 AI 狀態動的角色。"><pkg-ref id="io.github.timmy5818.kintoun.pet"/></choice>
  <pkg-ref id="io.github.timmy5818.kintoun" version="$V" onConclusion="none">app.pkg</pkg-ref>
  <pkg-ref id="io.github.timmy5818.kintoun.chat" version="$V">chat.pkg</pkg-ref>
  <pkg-ref id="io.github.timmy5818.kintoun.pet" version="$V">pet.pkg</pkg-ref>
</installer-gui-script>
XML
  rm -f dist/$N-$3.pkg
  productbuild --quiet --distribution $R/dist.xml --package-path $R --plugins $R/plugins --resources $R/res dist/$N-$3.pkg
  rm -rf $R
}

ui_mac
mac x86_64-apple-darwin x86_64 macOS-Intel
mac aarch64-apple-darwin arm64 macOS-AppleSilicon
ls -lh dist
