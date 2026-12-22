; Builds Sempulse-<version>-setup.exe with Inno Setup 6 from a published app folder:
;   ISCC.exe /DAppVersion=2.1.1 /DSourceDir=<publish folder> /DOutputDir=<folder> installer\Sempulse.iss
#ifndef AppVersion
  #error Pass /DAppVersion=x.y.z
#endif
#ifndef SourceDir
  #define SourceDir "..\out"
#endif
#ifndef OutputDir
  #define OutputDir "..\dist"
#endif

[Setup]
AppId={{6B0E4C52-93B7-4C0B-9C5E-2F7D1A8E5B34}
AppName=Sempulse
AppVersion={#AppVersion}
AppVerName=Sempulse {#AppVersion}
AppPublisher=donsemleone
AppPublisherURL=https://github.com/donsemleone/sempulse
VersionInfoVersion={#AppVersion}
; Administrator rights, so any folder works, Program Files included. /CURRENTUSER installs without them.
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=commandline
DefaultDirName={autopf}\Sempulse
DisableDirPage=no
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
OutputDir={#OutputDir}
OutputBaseFilename=Sempulse-{#AppVersion}-setup
SetupIconFile=..\src\Sempulse\Assets\app-icon.ico
UninstallDisplayIcon={app}\Sempulse.exe
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
; The script below closes a running Sempulse itself, so the screen edge it reserves is given back.
CloseApplications=no
; The "start with Windows" entry is per user on purpose.
UsedUserAreasWarning=no

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "tr"; MessagesFile: "compiler:Languages\Turkish.isl"

[CustomMessages]
en.StillRunning=Sempulse is still running. Close it from its settings, then try again.
tr.StillRunning=Sempulse hâlâ açık. Ayarlarından kapatıp yeniden deneyin.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\Sempulse.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\THIRD-PARTY-NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Sempulse"; Filename: "{app}\Sempulse.exe"
Name: "{autodesktop}\Sempulse"; Filename: "{app}\Sempulse.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Sempulse.exe"; Description: "{cm:LaunchProgram,Sempulse}"; Flags: nowait postinstall skipifsilent

[Code]
const
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';
  EventModifyState = $0002;

function OpenEvent(Access: LongWord; Inherit: LongBool; Name: String): THandle;
  external 'OpenEventW@kernel32.dll stdcall';
function SetEvent(Handle: THandle): LongBool;
  external 'SetEvent@kernel32.dll stdcall';
function CloseHandle(Handle: THandle): LongBool;
  external 'CloseHandle@kernel32.dll stdcall';

{ Same signal as "Sempulse.exe --quit". True once no instance is left. }
function CloseSempulse(): Boolean;
var
  Signal: THandle;
  Attempt: Integer;
begin
  Result := not CheckForMutexes('Local\Sempulse.SingleInstance');
  if Result then Exit;
  Signal := OpenEvent(EventModifyState, False, 'Local\Sempulse.Quit');
  if Signal <> 0 then
  begin
    SetEvent(Signal);
    CloseHandle(Signal);
  end;
  for Attempt := 1 to 50 do
  begin
    Sleep(200);
    if not CheckForMutexes('Local\Sempulse.SingleInstance') then
    begin
      Sleep(1000); { The process needs a moment to let go of its exe. }
      Result := True;
      Exit;
    end;
  end;
end;

{ Browsing to an existing Sempulse folder makes Setup append the name again; drop the repeat. }
function NextButtonClick(CurPageID: Integer): Boolean;
var
  Dir: String;
begin
  Result := True;
  if CurPageID <> wpSelectDir then Exit;
  Dir := RemoveBackslashUnlessRoot(WizardForm.DirEdit.Text);
  if (CompareText(ExtractFileName(Dir), 'Sempulse') = 0) and
     (CompareText(ExtractFileName(ExtractFileDir(Dir)), 'Sempulse') = 0) then
    WizardForm.DirEdit.Text := ExtractFileDir(Dir);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  if not CloseSempulse() then Result := CustomMessage('StillRunning');
end;

{ If "start with Windows" is already on for another copy, point it at the installed one. }
procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and RegValueExists(HKCU, RunKey, 'Sempulse') then
    RegWriteStringValue(HKCU, RunKey, 'Sempulse', '"' + ExpandConstant('{app}\Sempulse.exe') + '"');
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Command: String;
begin
  if CurUninstallStep <> usUninstall then Exit;
  if not CloseSempulse() then
  begin
    SuppressibleMsgBox(CustomMessage('StillRunning'), mbError, MB_OK, IDOK);
    Abort;
  end;
  if RegQueryStringValue(HKCU, RunKey, 'Sempulse', Command) and
     (CompareText(Command, '"' + ExpandConstant('{app}\Sempulse.exe') + '"') = 0) then
    RegDeleteValue(HKCU, RunKey, 'Sempulse');
end;
