//! 選單用的文字。設定視窗的翻譯在 app/assets/i18n.json。

use std::collections::HashMap;
use std::sync::OnceLock;

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Lang {
    Zh,
    Ja,
    En,
    Ko,
    Cn,
    Es,
    Ar,
    Th,
    Vi,
    Id,
    Ms,
    Fil,
    Km,
    My,
    Hi,
    Fr,
    Bn,
    Pt,
    Ru,
    Ur,
    De,
}

/// 全部語言與代碼。繁體中文是原文；其他的順序跟 app/assets/i18n.json 每一列一樣
const ALL: [(Lang, &str); 21] = [
    (Lang::Zh, "zh"),
    (Lang::Ja, "ja"),
    (Lang::En, "en"),
    (Lang::Ko, "ko"),
    (Lang::Cn, "cn"),
    (Lang::Es, "es"),
    (Lang::Ar, "ar"),
    (Lang::Th, "th"),
    (Lang::Vi, "vi"),
    (Lang::Id, "id"),
    (Lang::Ms, "ms"),
    (Lang::Fil, "fil"),
    (Lang::Km, "km"),
    (Lang::My, "my"),
    (Lang::Hi, "hi"),
    (Lang::Fr, "fr"),
    (Lang::Bn, "bn"),
    (Lang::Pt, "pt"),
    (Lang::Ru, "ru"),
    (Lang::Ur, "ur"),
    (Lang::De, "de"),
];

/// 選單文字：放在 i18n.json 的 menu 區，跟畫面共用一份檔案
fn menu() -> &'static HashMap<String, Vec<String>> {
    static M: OnceLock<HashMap<String, Vec<String>>> = OnceLock::new();
    M.get_or_init(|| {
        let j: serde_json::Value = serde_json::from_str(include_str!("../app/assets/i18n.json")).unwrap_or_default();
        j["menu"]
            .as_object()
            .map(|m| {
                m.iter()
                    .map(|(k, v)| {
                        let row = v.as_array().map(|a| a.iter().map(|x| x.as_str().unwrap_or("").to_string()).collect()).unwrap_or_default();
                        (k.clone(), row)
                    })
                    .collect()
            })
            .unwrap_or_default()
    })
}

impl Lang {
    /// 設定裡的代碼（"sys" 或空字串＝跟著系統）
    pub fn pick(setting: &str) -> Lang {
        Self::from_code(setting).unwrap_or_else(|| {
            crate::platform::languages()
                .iter()
                .find_map(|l| Self::from_system(l))
                .unwrap_or(Lang::En)
        })
    }

    pub fn from_code(c: &str) -> Option<Lang> {
        ALL.iter().find(|x| x.1 == c).map(|x| x.0)
    }

    /// 系統語言（zh-Hant-TW、zh-Hans-CN、zh_CN、ja-JP、ko-KR…）
    fn from_system(l: &str) -> Option<Lang> {
        let l = l.replace('_', "-").to_ascii_lowercase();
        let main = l.split('-').next().unwrap_or("");
        if main == "zh" {
            let hans = l.contains("hans") || ["-cn", "-sg", "-my"].iter().any(|r| l.ends_with(r));
            return Some(if hans && !l.contains("hant") { Lang::Cn } else { Lang::Zh });
        }
        if main == "tl" {
            return Some(Lang::Fil); // 菲律賓語的舊代碼
        }
        Self::from_code(main).filter(|x| *x != Lang::Cn)
    }

    /// 給畫面程式的代碼
    pub fn code(self) -> &'static str {
        ALL[self as usize].1
    }

    /// macOS 的 -AppleLanguages 用的代碼
    pub fn apple(self) -> &'static str {
        match self {
            Lang::Zh => "zh-Hant",
            Lang::Cn => "zh-Hans",
            Lang::Pt => "pt-BR",
            l => l.code(),
        }
    }

    pub fn t(self, zh: &'static str) -> &'static str {
        if self == Lang::Zh {
            return zh;
        }
        let Some(row) = menu().get(zh) else {
            debug_assert!(false, "沒有翻譯：{zh}");
            return zh;
        };
        let v = row.get(self as usize - 1).filter(|v| !v.is_empty()).or_else(|| row.get(1)).map(String::as_str).unwrap_or(zh);
        // 字典只讀一次、一直留著，所以可以借出 'static
        v
    }

    /// 內建狀態的名稱
    pub fn state(self, key: &str) -> Option<&'static str> {
        Some(self.t(match key {
            "working" => "工作中",
            "happy" => "開心",
            "sleeping" => "睡著",
            "waiting" => "等待",
            "idle" => "閒置",
            _ => return None,
        }))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn nothing_is_missing() {
        for (zh, row) in menu() {
            assert_eq!(row.len(), ALL.len() - 1, "{zh}");
            assert!(row.iter().all(|v| !v.is_empty()), "{zh}");
        }
        // 畫面用的字典也一樣：每種語言都要有
        let j: serde_json::Value = serde_json::from_str(include_str!("../app/assets/i18n.json")).unwrap();
        let full = |row: &serde_json::Value, n: usize| row.as_array().is_some_and(|a| a.len() == n && a.iter().all(|v| v.as_str().is_some_and(|s| !s.is_empty())));
        assert!(j["dict"].as_object().unwrap().iter().all(|(_, r)| full(r, ALL.len() - 1)));
        assert!(j["rules"].as_array().unwrap().iter().all(|r| full(r, ALL.len())));
        assert_eq!(Lang::En.state("working"), Some("Working"));
        assert_eq!(Lang::pick("ja"), Lang::Ja);
        for (i, (l, code)) in ALL.iter().enumerate() {
            assert_eq!((*l as usize, l.code(), Lang::from_code(code)), (i, *code, Some(*l)));
        }
    }

    #[test]
    fn system_languages() {
        assert_eq!(Lang::from_system("zh-Hant-TW"), Some(Lang::Zh));
        assert_eq!(Lang::from_system("zh-Hans-CN"), Some(Lang::Cn));
        assert_eq!(Lang::from_system("zh-CN"), Some(Lang::Cn));
        assert_eq!(Lang::from_system("zh-HK"), Some(Lang::Zh));
        assert_eq!(Lang::from_system("ko-KR"), Some(Lang::Ko));
        assert_eq!(Lang::from_system("ar-SA"), Some(Lang::Ar));
        assert_eq!(Lang::from_system("th-TH"), Some(Lang::Th));
        assert_eq!(Lang::from_system("es-419"), Some(Lang::Es));
        assert_eq!(Lang::from_system("fr-FR"), Some(Lang::Fr));
        assert_eq!(Lang::from_system("pt-BR"), Some(Lang::Pt));
        assert_eq!(Lang::from_system("ms-MY"), Some(Lang::Ms));
        assert_eq!(Lang::from_system("my-MM"), Some(Lang::My));
        assert_eq!(Lang::from_system("fil-PH"), Some(Lang::Fil));
        assert_eq!(Lang::from_system("tl-PH"), Some(Lang::Fil));
        assert_eq!(Lang::from_system("it-IT"), None);
    }
}
