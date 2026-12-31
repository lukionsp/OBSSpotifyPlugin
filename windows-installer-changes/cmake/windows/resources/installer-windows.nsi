; Windows installer for the NowPlaying Widget OBS plugin.
;
; Built automatically by CMake when NSIS 3 is installed. To build it by hand:
;   makensis /DVERSION=2.10 /DVERSION_QUAD=2.10.0.0 /DSTAGE_DIR=<folder> /DOUTFILE=<exe> installer-windows.nsi
; STAGE_DIR is the "obs-spotify-overlay-plugin" folder from the _modern package.

!define PLUGIN "obs-spotify-overlay-plugin"
!define TITLE  "NowPlaying Widget for OBS"
!define REPO   "https://github.com/lingeriegoat/OBSSpotifyPlugin"
!define UNKEY  "Software\Microsoft\Windows\CurrentVersion\Uninstall\${PLUGIN}"

!ifndef VERSION | VERSION_QUAD | STAGE_DIR | OUTFILE
  !error "VERSION, VERSION_QUAD, STAGE_DIR and OUTFILE must all be defined"
!endif

Unicode true
SetCompressor /SOLID lzma

!include MUI2.nsh
!include LogicLib.nsh
!include StrFunc.nsh
${StrStr}
${UnStrStr}

Name "${TITLE} ${VERSION}"
OutFile "${OUTFILE}"
RequestExecutionLevel admin
ManifestDPIAware true
ShowInstDetails show
BrandingText "${TITLE} ${VERSION}"
VIProductVersion "${VERSION_QUAD}"
VIAddVersionKey "ProductName" "${TITLE}"
VIAddVersionKey "FileDescription" "${TITLE} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "lingeriegoat, GPL-2.0"

Var ObsDir
Var Major
Var Dest
Var DllDir

!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TEXT "This installs the NowPlaying Widget plugin into OBS Studio and removes older copies that would stop it from updating.$\r$\n$\r$\nClose OBS before you continue. For portable OBS, use the portable zip packages instead."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TEXT "Open OBS, click + under Sources, and add Now Playing Widget.$\r$\n$\r$\nIf Spotify is not detected, turn on $\"Show desktop overlay when using media keys$\" in Spotify's settings."
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

!macro Fail text
  SetErrorLevel 2
  MessageBox MB_OK|MB_ICONSTOP "${text}" /SD IDOK
  Abort "${text}"
!macroend

; Sets $ObsDir (OBS program folder) and $Dest (where the plugin goes)
!macro FindPaths
  SetRegView 64
  SetShellVarContext all
  StrCpy $Dest "$APPDATA\obs-studio\plugins\${PLUGIN}"
  ReadRegStr $ObsDir HKLM "SOFTWARE\OBS Studio" ""
  ${IfNot} ${FileExists} "$ObsDir\bin\64bit\obs64.exe"
    StrCpy $ObsDir "$PROGRAMFILES64\obs-studio"
  ${EndIf}
!macroend

!macro DefineWaitObsClosed un fn
Function ${un}WaitObsClosed
  again:
  nsExec::ExecToStack '"$SYSDIR\tasklist.exe" /NH /FI "IMAGENAME eq obs64.exe"'
  Pop $0
  Pop $1
  ${${fn}} $2 $1 "obs64.exe"
  ${If} $2 != ""
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "OBS is running. Close it, then click Retry." /SD IDCANCEL IDRETRY again
    SetErrorLevel 2
    Abort "OBS is still running. Nothing was changed."
  ${EndIf}
FunctionEnd
!macroend
!insertmacro DefineWaitObsClosed "" "StrStr"
!insertmacro DefineWaitObsClosed "un." "UnStrStr"

; Saves the source lists from the data folder on the stack, since users can edit them
Function KeepLists
  Pop $0
  CopyFiles /SILENT "$0\media-sources-music.txt" "$PLUGINSDIR\keep\media-sources-music.previous.txt"
  CopyFiles /SILENT "$0\media-sources-browser.txt" "$PLUGINSDIR\keep\media-sources-browser.previous.txt"
  ClearErrors
FunctionEnd

Section "Install"
  !insertmacro FindPaths
  Call WaitObsClosed

  StrCpy $Major 0
  ${If} ${FileExists} "$ObsDir\bin\64bit\obs64.exe"
    GetDLLVersion "$ObsDir\bin\64bit\obs64.exe" $0 $1
    IntOp $Major $0 >> 16
  ${EndIf}
  ${If} $Major < 1
    MessageBox MB_YESNO|MB_ICONQUESTION "OBS Studio was not found in its usual place.$\r$\n$\r$\nInstall anyway, using the layout for OBS 33 and newer?" /SD IDNO IDYES useModern
    SetErrorLevel 2
    Abort "OBS Studio was not found. Nothing was changed."
    useModern:
    StrCpy $Major 33
  ${EndIf}

  ; OBS 33 moved the DLL up to the plugin folder. The DLL itself is the same.
  ${If} $Major >= 33
    StrCpy $DllDir "$Dest"
  ${Else}
    StrCpy $DllDir "$Dest\bin\64bit"
  ${EndIf}
  DetailPrint "OBS version: $Major"

  InitPluginsDir
  CreateDirectory "$PLUGINSDIR\keep"
  SetOutPath "$PLUGINSDIR\new\data"
  File /r "${STAGE_DIR}\data\*.*"
  SetOutPath "$PLUGINSDIR\new"
  File "${STAGE_DIR}\${PLUGIN}.dll"

  Push "$ObsDir\data\obs-plugins\${PLUGIN}"
  Call KeepLists
  Push "$Dest\data"
  Call KeepLists

  ; Move the current version aside so it can be restored if copying fails
  RMDir /r "$Dest.old"
  ${If} ${FileExists} "$Dest\*.*"
    ClearErrors
    Rename "$Dest" "$Dest.old"
    ${If} ${Errors}
      !insertmacro Fail "The existing plugin folder is in use. Close OBS and any window showing that folder, then run this again. Nothing was changed."
    ${EndIf}
  ${EndIf}
  CreateDirectory "$Dest\data"
  CreateDirectory "$DllDir"
  ClearErrors
  CopyFiles /SILENT "$PLUGINSDIR\new\data\*.*" "$Dest\data"
  CopyFiles /SILENT "$PLUGINSDIR\new\${PLUGIN}.dll" "$DllDir"
  ${If} ${Errors}
  ${OrIfNot} ${FileExists} "$DllDir\${PLUGIN}.dll"
    RMDir /r "$Dest"
    Rename "$Dest.old" "$Dest"
    !insertmacro Fail "Copying the plugin failed. Your previous version, if any, was put back."
  ${EndIf}
  RMDir /r "$Dest.old"
  CopyFiles /SILENT "$PLUGINSDIR\keep\*.txt" "$Dest\data"

  ; Releases before 2.9 went into the OBS program folder and block newer copies
  ${If} ${FileExists} "$ObsDir\obs-plugins\64bit\${PLUGIN}.dll"
    DetailPrint "Removing the old copy from the OBS program folder"
    ClearErrors
    Delete "$ObsDir\obs-plugins\64bit\${PLUGIN}.dll"
    ${If} ${Errors}
      MessageBox MB_OK|MB_ICONEXCLAMATION "The new version is installed, but this old file could not be deleted. Delete it by hand:$\r$\n$ObsDir\obs-plugins\64bit\${PLUGIN}.dll" /SD IDOK
    ${EndIf}
  ${EndIf}
  RMDir /r "$ObsDir\data\obs-plugins\${PLUGIN}"

  WriteUninstaller "$Dest\uninstall.exe"
  WriteRegStr HKLM "${UNKEY}" "DisplayName" "${TITLE}"
  WriteRegStr HKLM "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${UNKEY}" "Publisher" "lingeriegoat"
  WriteRegStr HKLM "${UNKEY}" "URLInfoAbout" "${REPO}"
  WriteRegStr HKLM "${UNKEY}" "InstallLocation" "$Dest"
  WriteRegStr HKLM "${UNKEY}" "UninstallString" '"$Dest\uninstall.exe"'
  WriteRegStr HKLM "${UNKEY}" "QuietUninstallString" '"$Dest\uninstall.exe" /S'
  WriteRegDWORD HKLM "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNKEY}" "NoRepair" 1
  DetailPrint "Installed to $Dest"
SectionEnd

Section "Uninstall"
  !insertmacro FindPaths
  Call un.WaitObsClosed
  RMDir /r "$Dest"
  DeleteRegKey HKLM "${UNKEY}"
SectionEnd
