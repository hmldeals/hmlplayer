; HML Player installer (NSIS 3).
; Build: makensis installer\hmlplayer.nsi   (after tools/deploy.sh filled dist\HMLPlayer)
;
; File associations: Windows 10/11 don't let an installer force itself as the
; default app (the user's choice is hash-protected). So HML Player:
;   * registers a ProgID per extension with the HML file icon,
;   * appears in "Open with" and in Settings > Default apps,
;   * becomes the default only for extensions no other app has claimed,
;   * offers to open Default apps on the last page so the user can pick it.

Unicode true
!include "MUI2.nsh"
!include "x64.nsh"
!include "FileFunc.nsh"
!include "LogicLib.nsh"

!define APPNAME     "HML Player"
!define COMPANY     "HML"
!define EXE         "HMLPlayer.exe"
!define VERSION     "0.1.0"
!define REGKEY      "Software\HML\HMLPlayer"
!define UNINSTKEY   "Software\Microsoft\Windows\CurrentVersion\Uninstall\HMLPlayer"
!define CAPKEY      "${REGKEY}\Capabilities"
!define DIST        "..\dist\HMLPlayer"

Name "${APPNAME}"
OutFile "..\dist\HMLPlayer-Setup-${VERSION}.exe"
InstallDir "$PROGRAMFILES64\${APPNAME}"
InstallDirRegKey HKLM "${REGKEY}" "InstallDir"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
BrandingText "${APPNAME} ${VERSION}"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APPNAME}"
VIAddVersionKey "CompanyName" "${COMPANY}"
VIAddVersionKey "FileDescription" "${APPNAME} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "© 2026 ${COMPANY}"

!define MUI_ICON   "..\resources\hml.ico"
!define MUI_UNICON "..\resources\hml.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Launch ${APPNAME}"
; second checkbox: open Windows "Default apps" for HML Player
!define MUI_FINISHPAGE_SHOWREADME ""
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Set ${APPNAME} as my default video player"
!define MUI_FINISHPAGE_SHOWREADME_FUNCTION OpenDefaultApps

!insertmacro MUI_PAGE_WELCOME
!define MUI_LICENSEPAGE_TEXT_TOP "HML Player is free software under the GNU GPL v3."
!define MUI_LICENSEPAGE_BUTTON "&Next >"
!define MUI_LICENSEPAGE_TEXT_BOTTOM "You may use, share and modify it under these terms. Click Next to continue."
!insertmacro MUI_PAGE_LICENSE "..\LICENSE"
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE DirLeave
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; ---------------------------------------------------------------- helpers
; One ProgID per extension so Explorer shows the HML file icon for it.
!macro RegisterExt EXT DESC
    WriteRegStr HKLM "Software\Classes\HMLPlayer${EXT}" "" "${DESC}"
    WriteRegStr HKLM "Software\Classes\HMLPlayer${EXT}" "FriendlyTypeName" "${DESC}"
    WriteRegStr HKLM "Software\Classes\HMLPlayer${EXT}\DefaultIcon" "" "$INSTDIR\hml-file.ico,0"
    WriteRegStr HKLM "Software\Classes\HMLPlayer${EXT}\shell" "" "open"
    WriteRegStr HKLM "Software\Classes\HMLPlayer${EXT}\shell\open" "FriendlyAppName" "${APPNAME}"
    WriteRegStr HKLM "Software\Classes\HMLPlayer${EXT}\shell\open\command" "" '"$INSTDIR\${EXE}" "%1"'
    WriteRegStr HKLM "Software\Classes\${EXT}\OpenWithProgids" "HMLPlayer${EXT}" ""
    WriteRegStr HKLM "${CAPKEY}\FileAssociations" "${EXT}" "HMLPlayer${EXT}"
    WriteRegStr HKLM "Software\Classes\Applications\${EXE}\SupportedTypes" "${EXT}" ""
    ; Become the handler only where nothing else is registered yet.
    ReadRegStr $0 HKCR "${EXT}" ""
    StrCmp $0 "" 0 +2
        WriteRegStr HKLM "Software\Classes\${EXT}" "" "HMLPlayer${EXT}"
!macroend

!macro UnregisterExt EXT
    ReadRegStr $0 HKLM "Software\Classes\${EXT}" ""
    StrCmp $0 "HMLPlayer${EXT}" 0 +2
        DeleteRegValue HKLM "Software\Classes\${EXT}" ""
    DeleteRegValue HKLM "Software\Classes\${EXT}\OpenWithProgids" "HMLPlayer${EXT}"
    DeleteRegKey HKLM "Software\Classes\HMLPlayer${EXT}"
!macroend

; The extensions HML Player handles (video + common audio).
!macro ForEachExt MACRO
    !insertmacro ${MACRO} ".mp4"  "MP4 Video"
    !insertmacro ${MACRO} ".m4v"  "MP4 Video"
    !insertmacro ${MACRO} ".mkv"  "MKV Video"
    !insertmacro ${MACRO} ".webm" "WebM Video"
    !insertmacro ${MACRO} ".avi"  "AVI Video"
    !insertmacro ${MACRO} ".mov"  "QuickTime Video"
    !insertmacro ${MACRO} ".wmv"  "Windows Media Video"
    !insertmacro ${MACRO} ".flv"  "Flash Video"
    !insertmacro ${MACRO} ".mpg"  "MPEG Video"
    !insertmacro ${MACRO} ".mpeg" "MPEG Video"
    !insertmacro ${MACRO} ".ts"   "MPEG-TS Video"
    !insertmacro ${MACRO} ".m2ts" "Blu-ray Video"
    !insertmacro ${MACRO} ".mts"  "AVCHD Video"
    !insertmacro ${MACRO} ".3gp"  "3GP Video"
    !insertmacro ${MACRO} ".vob"  "DVD Video"
    !insertmacro ${MACRO} ".ogv"  "Ogg Video"
!macroend
!macro UnregisterExt2 EXT DESC
    !insertmacro UnregisterExt "${EXT}"
!macroend

; Always install into a dedicated "HML Player" folder, so the uninstaller's
; RMDir /r can never wipe a shared folder such as "C:\Program Files".
Function DirLeave
    ${GetFileName} "$INSTDIR" $0
    StrCmp $0 "${APPNAME}" +2 0
        StrCpy $INSTDIR "$INSTDIR\${APPNAME}"
FunctionEnd

Function OpenDefaultApps
    ; Windows 11 deep link straight to HML Player's default-app page;
    ; older builds fall back to the general Default apps page.
    ExecShell "open" "ms-settings:defaultapps?registeredAppMachine=${APPNAME}"
FunctionEnd

Function .onInit
    ${IfNot} ${RunningX64}
        MessageBox MB_ICONSTOP "${APPNAME} requires 64-bit Windows."
        Abort
    ${EndIf}
    SetRegView 64
FunctionEnd

Function un.onInit
    SetRegView 64
FunctionEnd

; --------------------------------------------------------------- sections
Section "${APPNAME} (required)" SecMain
    SectionIn RO
    SetOutPath "$INSTDIR"
    File /r "${DIST}\*.*"
    File "..\LICENSE"

    WriteRegStr HKLM "${REGKEY}" "InstallDir" "$INSTDIR"
    WriteUninstaller "$INSTDIR\Uninstall.exe"

    CreateDirectory "$SMPROGRAMS\${APPNAME}"
    CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\${EXE}" 0
    CreateShortcut "$SMPROGRAMS\${APPNAME}\Uninstall ${APPNAME}.lnk" "$INSTDIR\Uninstall.exe"

    ; Apps & features entry
    WriteRegStr   HKLM "${UNINSTKEY}" "DisplayName" "${APPNAME}"
    WriteRegStr   HKLM "${UNINSTKEY}" "DisplayVersion" "${VERSION}"
    WriteRegStr   HKLM "${UNINSTKEY}" "Publisher" "${COMPANY}"
    WriteRegStr   HKLM "${UNINSTKEY}" "DisplayIcon" "$INSTDIR\${EXE},0"
    WriteRegStr   HKLM "${UNINSTKEY}" "InstallLocation" "$INSTDIR"
    WriteRegStr   HKLM "${UNINSTKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
    WriteRegDWORD HKLM "${UNINSTKEY}" "NoModify" 1
    WriteRegDWORD HKLM "${UNINSTKEY}" "NoRepair" 1

    ; "HMLPlayer" in Run dialog, and the app entry used by "Open with"
    WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\App Paths\${EXE}" "" "$INSTDIR\${EXE}"
    WriteRegStr HKLM "Software\Classes\Applications\${EXE}" "FriendlyAppName" "${APPNAME}"
    WriteRegStr HKLM "Software\Classes\Applications\${EXE}\DefaultIcon" "" "$INSTDIR\hml-file.ico,0"
    WriteRegStr HKLM "Software\Classes\Applications\${EXE}\shell\open\command" "" '"$INSTDIR\${EXE}" "%1"'

    ; Shows HML Player in Settings > Default apps
    WriteRegStr HKLM "${CAPKEY}" "ApplicationName" "${APPNAME}"
    WriteRegStr HKLM "${CAPKEY}" "ApplicationDescription" "A modern video player"
    WriteRegStr HKLM "${CAPKEY}" "ApplicationIcon" "$INSTDIR\${EXE},0"
    WriteRegStr HKLM "Software\RegisteredApplications" "${APPNAME}" "${CAPKEY}"
SectionEnd

Section "Desktop shortcut" SecDesktop
    CreateShortcut "$DESKTOP\${APPNAME}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\${EXE}" 0
SectionEnd

Section "Associate video files (HML icon, Open with)" SecAssoc
    !insertmacro ForEachExt RegisterExt
    ; Tell Explorer to refresh file icons.
    System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd

LangString DESC_Main ${LANG_ENGLISH} "The player itself."
LangString DESC_Desktop ${LANG_ENGLISH} "Put an HML Player shortcut on the desktop."
LangString DESC_Assoc ${LANG_ENGLISH} "Register video file types so they show the HML icon and open with HML Player."
!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
    !insertmacro MUI_DESCRIPTION_TEXT ${SecMain} $(DESC_Main)
    !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} $(DESC_Desktop)
    !insertmacro MUI_DESCRIPTION_TEXT ${SecAssoc} $(DESC_Assoc)
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; -------------------------------------------------------------- uninstall
Section "Uninstall"
    !insertmacro ForEachExt UnregisterExt2
    DeleteRegKey HKLM "Software\Classes\Applications\${EXE}"
    DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\App Paths\${EXE}"
    DeleteRegValue HKLM "Software\RegisteredApplications" "${APPNAME}"
    DeleteRegKey HKLM "${REGKEY}"
    DeleteRegKey HKLM "${UNINSTKEY}"

    Delete "$DESKTOP\${APPNAME}.lnk"
    RMDir /r "$SMPROGRAMS\${APPNAME}"
    ; Only remove the folder if it is really HML Player's own folder.
    ${GetFileName} "$INSTDIR" $0
    ${If} $0 == "${APPNAME}"
    ${AndIf} ${FileExists} "$INSTDIR\${EXE}"
        RMDir /r "$INSTDIR"
    ${EndIf}

    System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd
