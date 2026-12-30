//! macOS 的解除安裝（設定 → 關於）。Windows 由安裝檔自己的解除安裝負責（packaging/windows.nsi、windows.wxs）。
//!
//! 先移走 App：要輸入密碼，按取消就什麼都不動；成功了才由主程式拿掉通知、開機啟動，結束後再處理資料。

use crate::{chat, config};
use std::{
    os::unix::fs::MetadataExt,
    path::{Path, PathBuf},
    process::Command,
};

/// pkg 放的元件記號
const SHARED: &str = "/Library/Application Support/KumohaneAI";

/// 程式所在的 .app
fn bundle(exe: &Path) -> Option<PathBuf> {
    exe.ancestors().find(|p| p.extension().is_some_and(|e| e == "app")).map(Path::to_owned)
}

fn quote(p: &Path) -> String {
    format!("'{}'", p.to_string_lossy().replace('\'', r"'\''"))
}

/// 給 pkill 的樣式：路徑裡的特殊符號照字面比對
fn literal(app: &Path) -> String {
    app.join("Contents/").to_string_lossy().chars().flat_map(|c| (r"\.[](){}*+?|^$".contains(c).then_some('\\')).into_iter().chain([c])).collect()
}

/// 需要密碼的部分：pkg 裝的 App 屬於 root，先改成使用者的，才能移到使用者的垃圾桶
fn admin_script(app: &Path, uid: u32) -> String {
    format!(
        "/usr/sbin/chown -RP {uid} {} && {{ /bin/rm -rf '{SHARED}'; for p in kintoun kintoun.chat kintoun.pet; do /usr/sbin/pkgutil --forget io.github.timmy5818.$p; done; true; }}",
        quote(app)
    )
}

/// 把 App 移到垃圾桶。`Ok(false)` = 使用者在輸入密碼時按了取消
pub fn remove_app(prompt: &str) -> Result<bool, String> {
    const FAILED: &str = "沒辦法移除 App，請把它從「應用程式」拖到垃圾桶";
    let app = std::env::current_exe().ok().and_then(|e| bundle(&e)).ok_or(FAILED)?;
    let owner = |p: &Path| std::fs::metadata(p).map(|m| m.uid()).ok();
    let me = dirs::home_dir().and_then(|h| owner(&h)).ok_or(FAILED)?;
    if owner(&app) != Some(me) || (app.starts_with("/Applications") && Path::new(SHARED).exists()) {
        // 指令和說明都用參數傳，不拼進 AppleScript
        let out = Command::new("/usr/bin/osascript")
            .args(["-e", "on run a", "-e"])
            .arg("do shell script (item 1 of a) with prompt (item 2 of a) with administrator privileges")
            .args(["-e", "end run", &admin_script(&app, me), prompt])
            .output()
            .map_err(|_| FAILED)?;
        if !out.status.success() {
            // -128：使用者按了取消
            return if String::from_utf8_lossy(&out.stderr).contains("(-128)") { Ok(false) } else { Err(FAILED.into()) };
        }
    }
    if chat::store::to_bin(&app) { Ok(true) } else { Err(FAILED.into()) }
}

/// 主程式結束後：關掉還開著的聊天和設定視窗；`wipe` 時把聊天和設定也移到垃圾桶、刪掉存在鑰匙圈的金鑰
pub fn finish(wipe: bool) {
    // 只關這一份 App 的；pkill 不會關掉自己和上層。路徑是剛才啟動時的，App 已經在垃圾桶了
    if let Some(app) = std::env::current_exe().ok().and_then(|e| bundle(&e)) {
        let _ = Command::new("/usr/bin/pkill").args(["-f", &literal(&app)]).status();
    }
    if !wipe {
        return;
    }
    std::thread::sleep(std::time::Duration::from_millis(800)); // 等它們存完檔
    let mut p = chat::prefs::Prefs::load();
    let ids: Vec<String> = p.added.iter().map(|a| a.id.clone()).collect();
    for id in ids {
        p.remove_source(&id);
    }
    chat::store::to_bin(&config::dir());
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_the_app_and_quotes_its_path() {
        let app = Path::new("/Applications/It's Kumohane AI.app");
        assert_eq!(bundle(&app.join("Contents/MacOS/kumohane")).as_deref(), Some(app));
        assert_eq!(bundle(Path::new("/tmp/target/release/kumohane")), None);
        assert!(admin_script(app, 501).starts_with(r"/usr/sbin/chown -RP 501 '/Applications/It'\''s Kumohane AI.app' && "));
        assert_eq!(literal(Path::new("/A (1).app")), r"/A \(1\)\.app/Contents/");
        // 語法要正確（只檢查，不執行）
        assert!(Command::new("/bin/sh").args(["-n", "-c", &admin_script(app, 501)]).status().unwrap().success());
    }
}
