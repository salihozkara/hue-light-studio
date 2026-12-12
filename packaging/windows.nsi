Unicode true
RequestExecutionLevel user
!include "MUI2.nsh"
!include "x64.nsh"

!define Product "Hue Light Studio"
!define Registration "Software\Microsoft\Windows\CurrentVersion\Uninstall\HueLightStudio"
Name "${Product}"
OutFile "${PACKAGE_DIR}\Hue-Light-Studio-Windows-x64-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\${Product}"
SetCompressor /SOLID lzma
VIProductVersion "${STUDIO_VERSION}.0"
VIAddVersionKey /LANG=1033 "ProductName" "${Product}"
VIAddVersionKey /LANG=1033 "FileDescription" "${Product} Setup"
VIAddVersionKey /LANG=1033 "FileVersion" "${STUDIO_VERSION}"
VIAddVersionKey /LANG=1033 "LegalCopyright" "Hue Light Studio contributors"

!define MUI_ABORTWARNING
!define MUI_ICON "..\desktop\app.ico"
!define MUI_UNICON "..\desktop\app.ico"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\${Product}.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Turkish"
!insertmacro MUI_LANGUAGE "Arabic"
!insertmacro MUI_LANGUAGE "Dutch"
!insertmacro MUI_LANGUAGE "French"
!insertmacro MUI_LANGUAGE "German"
!insertmacro MUI_LANGUAGE "Italian"
!insertmacro MUI_LANGUAGE "PortugueseBR"
!insertmacro MUI_LANGUAGE "Spanish"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "${Product} requires 64-bit Windows." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Section "Install"
  SetShellVarContext current
  SetRegView 64
  SetOutPath "$INSTDIR"
  File /r "${PAYLOAD}\*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\${Product}.lnk" "$INSTDIR\${Product}.exe"
  WriteRegStr HKCU "${Registration}" "DisplayName" "${Product}"
  WriteRegStr HKCU "${Registration}" "DisplayVersion" "${STUDIO_VERSION}"
  WriteRegStr HKCU "${Registration}" "DisplayIcon" "$INSTDIR\${Product}.exe"
  WriteRegStr HKCU "${Registration}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${Registration}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${Registration}" "NoModify" 1
  WriteRegDWORD HKCU "${Registration}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  SetRegView 64
  SetOutPath "$TEMP"
  ReadRegStr $0 HKCU "${Registration}" "InstallLocation"
  ${If} $0 == $INSTDIR
    Delete "$SMPROGRAMS\${Product}.lnk"
    DeleteRegKey HKCU "${Registration}"
  ${EndIf}
  !include "${REMOVE_LIST}"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
