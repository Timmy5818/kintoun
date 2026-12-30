; Kumohane AI Windows 安裝檔。只裝給目前的使用者，不需要系統管理員權限。
; makensis -DVERSION=3.0.0 -DEXE=... -DUI=<Flutter 的 Release 資料夾> -DOUT=... packaging/windows.nsi
;
; 打開後先選語言，再換成 Flutter 畫的安裝畫面（app/lib/setup.dart），由它用 /S 再執行一次這個檔案來安裝。
; 大量安裝：Setup.exe /S　可以加 /PET=0（不裝桌面寵物）、/CHAT=0（不裝 AI 聊天）、/UILANG=ja（介面語言）、/D=資料夾（放最後）
; 成功回傳 0。沒有指定元件時，更新會照原本裝的，第一次安裝則兩個都裝。
Unicode true
!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "Sections.nsh"
ManifestDPIAware true
Name "Kumohane AI"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\KumohaneAI"
RequestExecutionLevel user
InstallDirRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\KumohaneAI" "InstallLocation"
SetCompressor /SOLID lzma
!define MUI_ICON "..\assets\icon.ico"
!define MUI_UNICON "..\assets\icon.ico"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\KumohaneAI"
VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=1033 "ProductName" "Kumohane AI"
VIAddVersionKey /LANG=1033 "FileDescription" "Kumohane AI 安裝程式"
VIAddVersionKey /LANG=1033 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=1033 "LegalCopyright" ""
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\kumohane.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
; 第一個是預設語言；系統是繁中或日文時會自動換
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "TradChinese"
!insertmacro MUI_LANGUAGE "Japanese"
LangString KEEP ${LANG_ENGLISH} "Also delete your settings and imported characters?$\nChoose No to keep them for a future install."
LangString KEEP ${LANG_TRADCHINESE} "要一起刪除設定和匯入的人物嗎？$\n選「否」的話，以後重新安裝可以繼續使用。"
LangString KEEP ${LANG_JAPANESE} "設定と読み込んだキャラクターも削除しますか？$\n「いいえ」を選ぶと、次にインストールしたときも使えます。"

LangString SEC_CHAT ${LANG_ENGLISH} "AI chat window"
LangString SEC_CHAT ${LANG_TRADCHINESE} "AI 聊天視窗"
LangString SEC_CHAT ${LANG_JAPANESE} "AI チャット"
LangString SEC_PET ${LANG_ENGLISH} "Desktop pet"
LangString SEC_PET ${LANG_TRADCHINESE} "桌面寵物"
LangString SEC_PET ${LANG_JAPANESE} "デスクトップペット"

!define OLDKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\GokuPet"
; 3.0.0 以前叫筋斗雲（Kintoun）
!define OLDKEY2 "Software\Microsoft\Windows\CurrentVersion\Uninstall\Kintoun"

!macro StopApp
  ; 一次關完（一次一個的話，有防毒軟體的電腦每次要等 2 秒）。kintoun 是 3.0.0 以前、goku 是 1.2.0 以前的檔名
  nsExec::Exec 'taskkill /F /IM kumohane.exe /IM kumohane_settings.exe /IM kintoun.exe /IM kintoun_settings.exe /IM goku-pet.exe /IM goku_settings.exe'
  Pop $0
  Sleep 500
!macroend

; 1.2.0 以前叫 GokuPet，裝在別的資料夾、用別的解除安裝機碼。不先移除的話，
; 「應用程式」清單會同時出現兩個，舊的開機啟動也會指向已經不存在的程式。
; 設定資料夾刻意不刪：程式第一次啟動會把 GokuPet、Kintoun 整個搬進 KumohaneAI。
!macro RemoveOld
  ReadRegStr $0 HKCU "${OLDKEY}" "UninstallString"
  ; 用相對跳躍，巨集裡放標籤的話被插入第二次就會重複定義
  StrCmp $0 "" +3 0
    ExecWait '$0 /S'
    Sleep 1500
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "GokuPet"
  DeleteRegKey HKCU "${OLDKEY}"
  Delete "$SMPROGRAMS\悟空桌面寵物.lnk"
  ; 筋斗雲：舊的解除安裝程式靜音執行時會留下設定，程式第一次啟動再搬過來。
  ; 開機啟動要先記下來，舊的解除安裝會把它刪掉
  ReadRegStr $1 HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "Kintoun"
  ReadRegStr $0 HKCU "${OLDKEY2}" "UninstallString"
  StrCmp $0 "" +3 0
    ExecWait '$0 /S'
    Sleep 3000
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "Kintoun"
  StrCmp $1 "" +2 0
    WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "KumohaneAI" '"$INSTDIR\kumohane.exe" --login'
  DeleteRegKey HKCU "${OLDKEY2}"
  Delete "$SMPROGRAMS\筋斗雲.lnk"
  RMDir /r "$LOCALAPPDATA\Programs\Kintoun\settings"
  Delete "$LOCALAPPDATA\Programs\Kintoun\kintoun.exe"
!macroend

Var UiLang
; 放在最前面：不用先解開整包，選語言的視窗馬上就能出現
ReserveFile /plugin LangDLL.dll
ReserveFile /plugin System.dll
ReserveFile /plugin Banner.dll
ReserveFile /plugin nsExec.dll
; 解開安裝畫面（也要在最前面）
Function Unpack
  SetOutPath "$PLUGINSDIR\ui"
  Banner::show /NOUNLOAD "Kumohane AI"
  File /r "${UI}\*.*"
  ; 換個名字：安裝時會關掉所有 kumohane_settings.exe，不能把自己也關了
  Rename "$PLUGINSDIR\ui\kumohane_settings.exe" "$PLUGINSDIR\ui\KumohaneSetup.exe"
  SetOutPath "$PLUGINSDIR\art"
  File "setup\*.*"
  File "/oname=LICENSE.txt" "..\LICENSE"
  SetOutPath "$PLUGINSDIR\ui"
  Banner::destroy
FunctionEnd

; 本體一定裝（隱藏，不能取消）；下面兩個元件只放記號，程式依記號決定要顯示什麼
Section "-core" SecCore
  SectionIn RO
  CreateDirectory "$INSTDIR"
  !insertmacro StopApp
  !insertmacro RemoveOld
  SetOutPath "$INSTDIR"
  ; 先清掉舊的：避免留下用不到的檔案，安裝畫面也才算得出進度
  Delete "$INSTDIR\kumohane.exe"
  RMDir /r "$INSTDIR\settings"
  ClearErrors
  File "/oname=kumohane.exe" "${EXE}"
  IfErrors failed
  ; 舊版的設定視窗元件，已經不用了
  Delete "$INSTDIR\WebView2Loader.dll"
  RMDir /r "$APPDATA\KumohaneAI\webview"
  ; 設定視窗（Flutter）放在 settings 資料夾
  SetOutPath "$INSTDIR\settings"
  ClearErrors
  File /r "${UI}\*.*"
  IfErrors 0 copied
  failed:
    SetErrorLevel 2
    Abort
  copied:
  SetOutPath "$INSTDIR"
  File "/oname=LICENSES.txt" "..\docs\THIRD_PARTY.md"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Kumohane AI.lnk" "$INSTDIR\kumohane.exe"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "Kumohane AI"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\kumohane.exe"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "Timmy5818"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${UNKEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
  ; 再執行一次安裝程式就能改選元件
  WriteRegStr HKCU "${UNKEY}" "ModifyPath" '"$EXEPATH"'
  RMDir /r "$INSTDIR\components"
  CreateDirectory "$INSTDIR\components"
  StrCmp $UiLang "" +4 0
    FileOpen $0 "$INSTDIR\components\lang" w
    FileWrite $0 $UiLang
    FileClose $0
SectionEnd

Section "$(SEC_CHAT)" SecChat
  FileOpen $0 "$INSTDIR\components\chat" w
  FileClose $0
SectionEnd

Section "$(SEC_PET)" SecPet
  FileOpen $0 "$INSTDIR\components\pet" w
  FileClose $0
SectionEnd

; 選項：/CHAT=0、/PET=0、/UILANG=；沒寫的照原本裝的
!macro Pick NAME SEC
  ClearErrors
  ${GetOptions} $R0 "/${NAME}=" $0
  ${If} ${Errors}
    ${If} ${FileExists} "$INSTDIR\components\*.*"
    ${AndIfNot} ${FileExists} "$INSTDIR\components\${NAME}"
      !insertmacro UnselectSection ${SEC}
    ${EndIf}
  ${ElseIf} $0 == "0"
    !insertmacro UnselectSection ${SEC}
  ${EndIf}
!macroend

!macro Env K V
  System::Call 'kernel32::SetEnvironmentVariableW(w "${K}", w "${V}")'
!macroend

Function .onInit
  ; 安裝畫面選的資料夾（用環境變數傳，路徑有空白也沒關係）
  ReadEnvStr $0 "KINTOUN_SETUP_DIR"
  StrCmp $0 "" +2 0
    StrCpy $INSTDIR $0
  ${GetParameters} $R0
  !insertmacro Pick "CHAT" ${SecChat}
  !insertmacro Pick "PET" ${SecPet}
  ; 兩個都不要等於沒有東西：留下聊天
  ${IfNot} ${SectionIsSelected} ${SecChat}
  ${AndIfNot} ${SectionIsSelected} ${SecPet}
    !insertmacro SelectSection ${SecChat}
  ${EndIf}
  ${GetOptions} $R0 "/UILANG=" $UiLang
  IfSilent quiet

  ; 先選語言。預設照系統：代碼的後 10 位元是語言，中文再看是哪一種
  System::Call 'kernel32::GetUserDefaultUILanguage() i .r1'
  IntOp $1 $1 & 0xFFFF
  IntOp $2 $1 & 0x3FF
  ${If} $1 == 1028
  ${OrIf} $1 == 3076
  ${OrIf} $1 == 5124
    StrCpy $2 "404"
  ${EndIf}
  StrCpy $LANGUAGE $2
  Push ""
  Push "32"
  Push "اردو"
  Push "1"
  Push "العربية"
  Push "69"
  Push "বাংলা"
  Push "57"
  Push "हिन्दी"
  Push "85"
  Push "မြန်မာ"
  Push "83"
  Push "ខ្មែរ"
  Push "30"
  Push "ไทย"
  Push "100"
  Push "Filipino"
  Push "62"
  Push "Bahasa Melayu"
  Push "33"
  Push "Bahasa Indonesia"
  Push "42"
  Push "Tiếng Việt"
  Push "25"
  Push "Русский"
  Push "22"
  Push "Português"
  Push "7"
  Push "Deutsch"
  Push "12"
  Push "Français"
  Push "10"
  Push "Español"
  Push "18"
  Push "한국어"
  Push "17"
  Push "日本語"
  Push "4"
  Push "简体中文"
  Push "404"
  Push "繁體中文"
  Push "9"
  Push "English"
  Push A
  LangDLL::LangDialog "Installer Language" "Choose the language for the installation."
  Pop $2
  StrCmp $2 "cancel" 0 +2
    Quit
  StrCmp $2 "9" 0 +2
    StrCpy $UiLang "en"
  StrCmp $2 "404" 0 +2
    StrCpy $UiLang "zh"
  StrCmp $2 "4" 0 +2
    StrCpy $UiLang "cn"
  StrCmp $2 "17" 0 +2
    StrCpy $UiLang "ja"
  StrCmp $2 "18" 0 +2
    StrCpy $UiLang "ko"
  StrCmp $2 "10" 0 +2
    StrCpy $UiLang "es"
  StrCmp $2 "12" 0 +2
    StrCpy $UiLang "fr"
  StrCmp $2 "7" 0 +2
    StrCpy $UiLang "de"
  StrCmp $2 "22" 0 +2
    StrCpy $UiLang "pt"
  StrCmp $2 "25" 0 +2
    StrCpy $UiLang "ru"
  StrCmp $2 "42" 0 +2
    StrCpy $UiLang "vi"
  StrCmp $2 "33" 0 +2
    StrCpy $UiLang "id"
  StrCmp $2 "62" 0 +2
    StrCpy $UiLang "ms"
  StrCmp $2 "100" 0 +2
    StrCpy $UiLang "fil"
  StrCmp $2 "30" 0 +2
    StrCpy $UiLang "th"
  StrCmp $2 "83" 0 +2
    StrCpy $UiLang "km"
  StrCmp $2 "85" 0 +2
    StrCpy $UiLang "my"
  StrCmp $2 "57" 0 +2
    StrCpy $UiLang "hi"
  StrCmp $2 "69" 0 +2
    StrCpy $UiLang "bn"
  StrCmp $2 "1" 0 +2
    StrCpy $UiLang "ar"
  StrCmp $2 "32" 0 +2
    StrCpy $UiLang "ur"
  InitPluginsDir
  Call Unpack
  !insertmacro Env "KINTOUN_UI" "setup"
  !insertmacro Env "KINTOUN_SETUP" "$PLUGINSDIR\art"
  !insertmacro Env "KINTOUN_SETUP_EXE" "$EXEPATH"
  !insertmacro Env "KINTOUN_SETUP_DIR" "$INSTDIR"
  !insertmacro Env "KINTOUN_SETUP_LANG" "$UiLang"
  SectionGetSize ${SecCore} $1
  !insertmacro Env "KINTOUN_SETUP_KB" "$1"
  ClearErrors
  ExecWait '"$PLUGINSDIR\ui\KumohaneSetup.exe"' $0
  SetOutPath "$TEMP" ; 不然暫存資料夾刪不掉
  ; 正常關掉就結束；畫面打不開的話，改用下面系統內建的安裝步驟
  ${IfNot} ${Errors}
  ${AndIf} $0 == 0
    SetErrorLevel 0
    Quit
  ${EndIf}
  !insertmacro Env "KINTOUN_UI" ""
  StrCpy $LANGUAGE ${LANG_ENGLISH}
  StrCmp $UiLang "zh" 0 +2
    StrCpy $LANGUAGE ${LANG_TRADCHINESE}
  StrCmp $UiLang "ja" 0 +2
    StrCpy $LANGUAGE ${LANG_JAPANESE}
  quiet:
FunctionEnd

Section "Uninstall"
  ; 先拿掉 Claude Code 裡的通知，不然之後每次都會找不到程式
  ExecWait '"$INSTDIR\kumohane.exe" --remove-hooks'
  !insertmacro StopApp
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "KumohaneAI"
  DeleteRegKey HKCU "${UNKEY}"
  Delete "$SMPROGRAMS\Kumohane AI.lnk"
  Delete "$INSTDIR\kumohane.exe"
  RMDir /r "$INSTDIR\settings"
  RMDir /r "$INSTDIR\components"
  Delete "$INSTDIR\WebView2Loader.dll"
  Delete "$INSTDIR\LICENSES.txt"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
  ; 匯入的人物和設定要不要留，讓使用者決定；靜音解除安裝時留著
  MessageBox MB_YESNO|MB_ICONQUESTION|MB_DEFBUTTON2 "$(KEEP)" /SD IDNO IDNO keep
    RMDir /r "$APPDATA\KumohaneAI"
  keep:
SectionEnd
