program UserConsentDemo;

uses
  Vcl.Forms,
  SCUserConsent in 'SCUserConsent.pas',
  UserConsent.Main in 'UserConsent.Main.pas' {frmMain};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'Windows Hello 데모';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
