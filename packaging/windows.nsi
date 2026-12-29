; Kumohane AI Windows 安裝檔。只裝給目前的使用者，不需要系統管理員權限。
; makensis -DVERSION=3.0.0 -DEXE=... -DUI=<Flutter 的 Release 資料夾> -DOUT=... packaging/windows.nsi
Unicode true
!include "MUI2.nsh"
Name "Kumohane AI"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\KumohaneAI"
RequestExecutionLevel user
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
  nsExec::Exec 'taskkill /F /IM kumohane.exe'
  Pop $0
  nsExec::Exec 'taskkill /F /IM kumohane_settings.exe'
  Pop $0
  ; 3.0.0 以前叫筋斗雲（Kintoun）
  nsExec::Exec 'taskkill /F /IM kintoun.exe'
  Pop $0
  nsExec::Exec 'taskkill /F /IM kintoun_settings.exe'
  Pop $0
  ; 1.2.0 以前的檔名
  nsExec::Exec 'taskkill /F /IM goku-pet.exe'
  Pop $0
  nsExec::Exec 'taskkill /F /IM goku_settings.exe'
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

; 本體一定裝（隱藏，不能取消）；下面兩個元件只放記號，程式依記號決定要顯示什麼
Section "-core"
  SectionIn RO
  !insertmacro StopApp
  !insertmacro RemoveOld
  SetOutPath "$INSTDIR"
  File "/oname=kumohane.exe" "${EXE}"
  ; 舊版的設定視窗元件，已經不用了
  Delete "$INSTDIR\WebView2Loader.dll"
  RMDir /r "$APPDATA\KumohaneAI\webview"
  ; 設定視窗（Flutter）放在 settings 資料夾；先清掉舊的，避免留下用不到的檔案
  RMDir /r "$INSTDIR\settings"
  SetOutPath "$INSTDIR\settings"
  File /r "${UI}\*.*"
  SetOutPath "$INSTDIR"
  File "/oname=LICENSES.txt" "..\docs\THIRD_PARTY.md"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Kumohane AI.lnk" "$INSTDIR\kumohane.exe"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "Kumohane AI"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\kumohane.exe"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "Timmy5818"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${UNKEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
  ; 再執行一次安裝程式就能改選元件
  WriteRegStr HKCU "${UNKEY}" "ModifyPath" '"$EXEPATH"'
  RMDir /r "$INSTDIR\components"
  CreateDirectory "$INSTDIR\components"
SectionEnd

Section "$(SEC_CHAT)" SecChat
  FileOpen $0 "$INSTDIR\components\chat" w
  FileClose $0
SectionEnd

Section "$(SEC_PET)" SecPet
  FileOpen $0 "$INSTDIR\components\pet" w
  FileClose $0
SectionEnd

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
