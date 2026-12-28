//! 剪貼簿：貼上時把檔案或圖片變成附件

/// 剪貼簿裡的檔案（Finder／檔案總管複製的）或圖片（截圖、網頁上複製的圖）。
/// 圖片存成暫存的 PNG 再當附件
pub(super) fn clip_files() -> Vec<String> {
    let Ok(mut cb) = arboard::Clipboard::new() else {
        return vec![];
    };
    if let Ok(list) = cb.get().file_list()
        && !list.is_empty()
    {
        return list.into_iter().map(|p| p.to_string_lossy().into_owned()).collect();
    }
    // 有文字就照文字貼（Excel、Numbers 複製儲存格時，剪貼簿裡同時有文字和一張圖）
    if cb.get_text().is_ok_and(|t| !t.trim().is_empty()) {
        return vec![];
    }
    let Ok(img) = cb.get_image() else {
        return vec![];
    };
    let dir = std::env::temp_dir().join("kintoun-paste");
    let _ = std::fs::create_dir_all(&dir);
    // 貼過的圖留一天就清掉，不要越積越多
    if let Ok(list) = std::fs::read_dir(&dir) {
        let day = std::time::Duration::from_secs(24 * 3600);
        for e in list.flatten() {
            if e.metadata().and_then(|m| m.modified()).is_ok_and(|t| t.elapsed().unwrap_or_default() > day) {
                let _ = std::fs::remove_file(e.path());
            }
        }
    }
    let path = dir.join(format!("{}.png", chrono::Local::now().format("%Y%m%d-%H%M%S-%3f")));
    let Ok(f) = std::fs::File::create(&path) else {
        return vec![];
    };
    let mut enc = png::Encoder::new(std::io::BufWriter::new(f), img.width as u32, img.height as u32);
    enc.set_color(png::ColorType::Rgba);
    enc.set_depth(png::BitDepth::Eight);
    let ok = enc.write_header().and_then(|mut w| w.write_image_data(&img.bytes)).is_ok();
    if ok { vec![path.to_string_lossy().into_owned()] } else { vec![] }
}

/// 剪貼簿裡有沒有 clip_files 會拿去當附件的東西（只看、不存檔）：檔案，或沒有文字的圖片
pub(super) fn clip_has_files() -> bool {
    let Ok(mut cb) = arboard::Clipboard::new() else {
        return false;
    };
    if cb.get().file_list().is_ok_and(|l| !l.is_empty()) {
        return true;
    }
    if cb.get_text().is_ok_and(|t| !t.trim().is_empty()) {
        return false;
    }
    cb.get_image().is_ok()
}

#[cfg(test)]
mod clip_test {
    /// 手動測：先把圖片放進剪貼簿，再跑 `cargo test clip_reads -- --ignored --nocapture`
    #[test]
    #[ignore]
    fn clip_reads() {
        println!("clip = {:?}", super::clip_files());
    }
}
