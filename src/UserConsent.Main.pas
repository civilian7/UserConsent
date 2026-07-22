/// <summary>
///   Windows Hello(지문·얼굴·PIN) 인증 데모. SCUserConsent(TSCUserConsent) 래퍼로 가용성을
///   확인하고, 버튼 클릭 시 Windows Hello 다이얼로그를 띄워 사용자 동의를 받아 결과를 표시한다.
///   비밀번호 입력/로그인을 생체 인증으로 대체하는 흐름을 보여주는 최소 예제.
///   SCUserConsent 외의 외부 의존성은 없다(표준 VCL 만 사용).
/// </summary>
unit UserConsent.Main;

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;
{$ENDREGION}

type
  /// <summary>Windows Hello 인증 데모 메인 폼.</summary>
  TfrmMain = class(TForm)
    pnlBg: TPanel;
    lblTitle: TLabel;
    lblAvail: TLabel;
    lblResult: TLabel;
    btnCheck: TButton;
    btnVerify: TButton;
    procedure FormCreate(Sender: TObject);
  private
    procedure RefreshAvailability;
    procedure CheckClick(ASender: TObject);
    procedure VerifyClick(ASender: TObject);
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

{$REGION 'uses'}
uses
  Vcl.Graphics,
  SCUserConsent;
{$ENDREGION}

{$REGION 'TfrmMain'}
procedure TfrmMain.FormCreate(Sender: TObject);
begin
  lblTitle.Caption := 'Windows Hello 인증 데모';
  lblTitle.Font.Size := 15;
  lblTitle.Font.Style := [fsBold];
  lblResult.Caption := '';

  btnCheck.Caption := '가용성 확인';
  btnCheck.OnClick := CheckClick;

  btnVerify.Caption := '지문 · PIN 으로 인증';
  btnVerify.OnClick := VerifyClick;

  RefreshAvailability;
end;

/// <summary>가용성을 조회해 라벨에 표시하고, 사용 가능할 때만 인증 버튼을 활성화한다.</summary>
procedure TfrmMain.RefreshAvailability;
begin
  var LAvail := TSCUserConsent.CheckAvailability;

  case LAvail of
    ucaAvailable:
      lblAvail.Caption := '가용성: 사용 가능 (Windows Hello 설정됨)';
    ucaDeviceNotPresent:
      lblAvail.Caption := '가용성: 생체 장치 없음';
    ucaNotConfigured:
      lblAvail.Caption := '가용성: Windows Hello 미설정 (PIN/지문 등록 필요)';
    ucaDisabledByPolicy:
      lblAvail.Caption := '가용성: 정책으로 비활성화됨';
    ucaDeviceBusy:
      lblAvail.Caption := '가용성: 장치 사용 중';
  else
    lblAvail.Caption := '가용성: 지원되지 않음 (Windows 10+ 필요)';
  end;

  btnVerify.Enabled := LAvail.IsAvailable;
end;

procedure TfrmMain.CheckClick(ASender: TObject);
begin
  RefreshAvailability;
end;

/// <summary>Windows Hello 다이얼로그로 사용자 동의를 받고 결과를 표시한다. 성공은 녹색,
///   실패/취소는 적색으로 표시한다.</summary>
procedure TfrmMain.VerifyClick(ASender: TObject);
begin
  lblResult.Caption := '인증 중... (Windows Hello 다이얼로그를 확인하세요)';
  lblResult.Font.Color := clWindowText;
  lblResult.Update;

  var LResult := TSCUserConsent.Verify('데모 앱에 로그인하려면 신원을 확인하세요.', Handle);

  case LResult of
    ucrVerified:
      begin
        lblResult.Caption := '결과: 인증 성공 — 로그인 진행 가능';
        lblResult.Font.Color := clGreen;
      end;
    ucrCanceled:
      begin
        lblResult.Caption := '결과: 사용자가 취소함';
        lblResult.Font.Color := clRed;
      end;
    ucrRetriesExhausted:
      begin
        lblResult.Caption := '결과: 재시도 횟수 초과';
        lblResult.Font.Color := clRed;
      end;
    ucrNotSupported:
      begin
        lblResult.Caption := '결과: 지원되지 않는 환경';
        lblResult.Font.Color := clRed;
      end;
  else
    begin
      lblResult.Caption := '결과: 인증 실패 (' + LResult.ToString + ')';
      lblResult.Font.Color := clRed;
    end;
  end;
end;
{$ENDREGION}

end.
