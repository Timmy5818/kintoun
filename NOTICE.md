# 授權範圍說明

`LICENSE`（MIT）**只涵蓋程式碼與文件**：

| 範圍 | 條款 |
|---|---|
| `src/`、`app/`、`tools/`、`packaging/`、`build.rs`、`Cargo.toml` | MIT |
| `.github/`、`docs/` 與各處的文字說明 | MIT |
| `assets/`（程式圖示、選單列小圖）| MIT；圖示是本專案自行繪製 |
| `assets/font/` 的字型 | SIL Open Font License，見 [`assets/font/OFL.txt`](assets/font/OFL.txt) |
| 相依套件 | 見 [`docs/THIRD_PARTY.md`](docs/THIRD_PARTY.md) |

## 不在 MIT 範圍內的東西

**`packs/goku/` 整個資料夾不適用 MIT，保留一切權利。**

裡面是預設角色包的動畫與預覽圖。《七龍珠》與孫悟空的權利屬於鳥山明、
Bird Studio、集英社與東映動畫。本專案是**非官方、非營利的粉絲作品**，
與上述公司沒有任何關係，也沒有經過授權。角色動畫由 AI 產生。

`docs/` 裡的介面截圖中會出現該角色，同樣不視為有授權的素材。

請勿將這些素材用於商業用途，也請勿當成「有授權的素材」再散布。

權利人若有疑慮，請開 [Issue](https://github.com/Timmy5818/kumohane-ai/issues)，會盡快處理。

## 如果需要下架角色素材

程式本身（Kumohane AI）不依賴任何特定角色，使用者可以匯入自己的角色包。
要把角色素材從整個版本歷史裡移除，只需要：

```bash
git filter-repo --path packs/goku --path docs --invert-paths
```

接著把 `src/library.rs` 的內建人物清單清空即可，其餘程式不用動。

---

本專案也與 Anthropic、OpenAI、GitHub、Google 無關，各工具的名稱與標誌屬於各公司。
