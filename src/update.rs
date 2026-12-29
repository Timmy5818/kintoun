//! 檢查有沒有新版本。只讀取 GitHub 的公開資訊，不送出任何個人資料，也不會自動下載。

use std::time::Duration;

pub const REPO: &str = "https://github.com/Timmy5818/kumohane-ai";
const API: &str = "https://api.github.com/repos/Timmy5818/kumohane-ai/releases/latest";

fn parse(v: &str) -> Option<[u32; 3]> {
    let mut it = v.trim_start_matches('v').split('.').map(|x| x.parse().ok());
    Some([it.next()??, it.next()??, it.next()??])
}

pub fn newer(latest: &str, mine: &str) -> bool {
    matches!((parse(latest), parse(mine)), (Some(a), Some(b)) if a > b)
}

/// 有新版就回傳版本號；None = 已經是最新
pub fn check() -> Result<Option<String>, String> {
    let agent: ureq::Agent = ureq::Agent::config_builder()
        .timeout_global(Some(Duration::from_secs(15)))
        .tls_config(
            ureq::tls::TlsConfig::builder()
                .provider(ureq::tls::TlsProvider::NativeTls)
                .build(),
        )
        .build()
        .into();
    let text = agent
        .get(API)
        .header("User-Agent", "kumohane-ai")
        .header("Accept", "application/vnd.github+json")
        .call()
        .map_err(|e| e.to_string())?
        .body_mut()
        .read_to_string()
        .map_err(|e| e.to_string())?;
    let v: serde_json::Value = serde_json::from_str(&text).map_err(|e| e.to_string())?;
    let tag = v["tag_name"]
        .as_str()
        .ok_or("沒有版本資訊")?
        .trim_start_matches('v')
        .to_owned();
    if parse(&tag).is_none() {
        return Err("沒有版本資訊".into());
    }
    Ok(newer(&tag, env!("CARGO_PKG_VERSION")).then_some(tag))
}

#[cfg(test)]
mod tests {
    use super::newer;

    #[test]
    fn compares_numbers_not_text() {
        assert!(newer("v1.10.0", "1.9.9") && newer("2.0.0", "1.9.9"));
        assert!(!newer("1.1.0", "1.1.0") && !newer("1.0.9", "1.1.0") && !newer("latest", "1.0.0"));
    }
}
