/// <summary>
///   Windows Hello(지문·얼굴·PIN)로 사용자 신원을 확인하는 정적 래퍼. 비밀번호 입력이나 로그인
///   대신 생체 인증으로 사용자 동의를 받고자 할 때 사용한다. 내부적으로 WinRT
///   UserConsentVerifier 를 데스크톱 창 핸들(HWND)에 연결(IUserConsentVerifierInterop)해, 동의
///   다이얼로그가 끝날 때까지 STA 메시지 펌프로 대기하며 동기적으로 결과를 돌려준다.
///   IUserConsentVerifierInterop 바인딩은 Delphi RTL 이 제공하지 않아 이 유닛에서 직접 선언한다.
/// </summary>
unit SCUserConsent;

interface

{$REGION 'uses'}
uses
  Winapi.Windows;
{$ENDREGION}

type
  /// <summary>Windows Hello 사용자 동의 사용 가능 여부.</summary>
  TSCUserConsentAvailability = (
    ucaAvailable,
    ucaDeviceNotPresent,
    ucaNotConfigured,
    ucaDisabledByPolicy,
    ucaDeviceBusy,
    ucaNotSupported
  );

  /// <summary>Windows Hello 사용자 동의 검증 결과.</summary>
  TSCUserConsentResult = (
    ucrVerified,
    ucrDeviceNotPresent,
    ucrNotConfigured,
    ucrDisabledByPolicy,
    ucrDeviceBusy,
    ucrRetriesExhausted,
    ucrCanceled,
    ucrNotSupported,
    ucrError
  );

  /// <summary>TSCUserConsentAvailability 문자열/판정 헬퍼.</summary>
  TSCUserConsentAvailabilityHelper = record helper for TSCUserConsentAvailability
    function ToString: string;
    /// <summary>ucaAvailable 여부.</summary>
    function IsAvailable: Boolean;
  end;

  /// <summary>TSCUserConsentResult 문자열/판정 헬퍼.</summary>
  TSCUserConsentResultHelper = record helper for TSCUserConsentResult
    function ToString: string;
    /// <summary>ucrVerified 여부(인증 성공).</summary>
    function IsVerified: Boolean;
  end;

  /// <summary>Windows Hello 사용자 동의 검증 정적 래퍼.</summary>
  TSCUserConsent = class
  public
    /// <summary>현재 장치/사용자에서 Windows Hello 동의를 쓸 수 있는지 확인한다. 미지원 OS 나
    ///   초기화 실패 시 ucaNotSupported 를 반환한다(예외를 던지지 않는다).</summary>
    class function CheckAvailability: TSCUserConsentAvailability;
    /// <summary>CheckAvailability = ucaAvailable 의 단축.</summary>
    class function IsAvailable: Boolean;
    /// <summary>Windows Hello 다이얼로그를 띄워 사용자 동의(지문·얼굴·PIN)를 받는다. 다이얼로그가
    ///   끝날 때까지 대기한다(메시지 펌프 유지). 성공 시 ucrVerified.</summary>
    /// <param name="AMessage">다이얼로그에 표시할 안내 문구(예: '로그인하려면 인증하세요').</param>
    /// <param name="AWindow">동의 다이얼로그를 연결할 창 핸들. 0 이면 현재 활성 창(GetActiveWindow).</param>
    /// <returns>검증 결과. 미지원/오류는 ucrNotSupported/ucrError.</returns>
    class function Verify(const AMessage: string; AWindow: HWND = 0): TSCUserConsentResult;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Winapi.WinRT,
  System.Win.WinRT,
  Winapi.CommonTypes,
  Winapi.Security.Credentials;
{$ENDREGION}

const
  // Windows.Foundation.IAsyncOperation`1<...UI.UserConsentVerificationResult> 의 IID.
  // interop 의 RequestVerificationForWindowAsync 에 riid 로 넘긴다.
  IID_IAsyncOp_VerificationResult: TGUID = '{FD596FFD-2318-558F-9DBE-D21DF43764A5}';

  // Winapi.Windows 에 선언돼 있지 않아 직접 정의한다(MsgWaitForMultipleObjectsEx 플래그).
  MWMO_INPUTAVAILABLE = $0004;

type
  /// <summary>Windows Hello 데스크톱 연동 인터페이스. RTL 미제공이라 직접 선언한다. HWND 를
  ///   동의 다이얼로그에 연결해 클래식 Win32 앱에서도 정상 표시되게 한다.</summary>
  IUserConsentVerifierInterop = interface(IInspectable)
    ['{39E050C3-4E74-441A-8DC0-B81104DF949C}']
    function RequestVerificationForWindowAsync(appWindow: HWND; message: HSTRING;
      const riid: TGUID;
      out asyncOperation: IAsyncOperation_1__UI_UserConsentVerificationResult): HRESULT; stdcall;
  end;

  /// <summary>검증 async 완료 콜백. 결과를 필드에 담고 완료 플래그를 세운다. 수명은 인터페이스
  ///   참조로 관리하고(호출측이 IInterface 로 보유) 객체 참조로는 읽기만 한다.</summary>
  TSCVerifyHandler = class(TInterfacedObject, AsyncOperationCompletedHandler_1__UI_UserConsentVerificationResult)
  private
    FDone: Boolean;
    FStatus: AsyncStatus;
    FValue: UI_UserConsentVerificationResult;
  public
    procedure Invoke(asyncInfo: IAsyncOperation_1__UI_UserConsentVerificationResult;
      AStatus: AsyncStatus); safecall;
    property Done: Boolean read FDone;
    property Status: AsyncStatus read FStatus;
    property Value: UI_UserConsentVerificationResult read FValue;
  end;

  /// <summary>가용성 async 완료 콜백.</summary>
  TSCAvailHandler = class(TInterfacedObject, AsyncOperationCompletedHandler_1__UI_UserConsentVerifierAvailability)
  private
    FDone: Boolean;
    FStatus: AsyncStatus;
    FValue: UI_UserConsentVerifierAvailability;
  public
    procedure Invoke(asyncInfo: IAsyncOperation_1__UI_UserConsentVerifierAvailability;
      AStatus: AsyncStatus); safecall;
    property Done: Boolean read FDone;
    property Status: AsyncStatus read FStatus;
    property Value: UI_UserConsentVerifierAvailability read FValue;
  end;

{$REGION 'Handlers'}
procedure TSCVerifyHandler.Invoke(asyncInfo: IAsyncOperation_1__UI_UserConsentVerificationResult;
  AStatus: AsyncStatus); safecall;
begin
  FStatus := AStatus;
  if AStatus = AsyncStatus.Completed then
  begin
    FValue := asyncInfo.GetResults;
  end;

  FDone := True;
end;

procedure TSCAvailHandler.Invoke(asyncInfo: IAsyncOperation_1__UI_UserConsentVerifierAvailability;
  AStatus: AsyncStatus); safecall;
begin
  FStatus := AStatus;
  if AStatus = AsyncStatus.Completed then
  begin
    FValue := asyncInfo.GetResults;
  end;

  FDone := True;
end;
{$ENDREGION}

{$REGION 'Await pump'}
/// <summary>STA 메시지 펌프. WinRT 완료 콜백이 STA 스레드에서 디스패치되고 Windows Hello
///   다이얼로그도 메시지를 필요로 하므로, 완료될 때까지 메시지를 돌린다.</summary>
procedure PumpUntil(const AIsDone: TFunc<Boolean>);
var
  LMsg: TMsg;
  LDummy: THandle;
begin
  LDummy := 0;
  while not AIsDone do
  begin
    // 최대 100ms 대기(입력/콜백) 후 대기 중인 메시지를 모두 디스패치한다.
    MsgWaitForMultipleObjectsEx(0, LDummy, 100, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
    while PeekMessage(LMsg, 0, 0, 0, PM_REMOVE) do
    begin
      TranslateMessage(LMsg);
      DispatchMessage(LMsg);
    end;
  end;
end;
{$ENDREGION}

{$REGION 'Mapping'}
function MapResult(AValue: UI_UserConsentVerificationResult): TSCUserConsentResult;
begin
  case AValue of
    UI_UserConsentVerificationResult.Verified:
      Result := ucrVerified;
    UI_UserConsentVerificationResult.DeviceNotPresent:
      Result := ucrDeviceNotPresent;
    UI_UserConsentVerificationResult.NotConfiguredForUser:
      Result := ucrNotConfigured;
    UI_UserConsentVerificationResult.DisabledByPolicy:
      Result := ucrDisabledByPolicy;
    UI_UserConsentVerificationResult.DeviceBusy:
      Result := ucrDeviceBusy;
    UI_UserConsentVerificationResult.RetriesExhausted:
      Result := ucrRetriesExhausted;
    UI_UserConsentVerificationResult.Canceled:
      Result := ucrCanceled;
  else
    Result := ucrError;
  end;
end;

function MapAvailability(AValue: UI_UserConsentVerifierAvailability): TSCUserConsentAvailability;
begin
  case AValue of
    UI_UserConsentVerifierAvailability.Available:
      Result := ucaAvailable;
    UI_UserConsentVerifierAvailability.DeviceNotPresent:
      Result := ucaDeviceNotPresent;
    UI_UserConsentVerifierAvailability.NotConfiguredForUser:
      Result := ucaNotConfigured;
    UI_UserConsentVerifierAvailability.DisabledByPolicy:
      Result := ucaDisabledByPolicy;
    UI_UserConsentVerifierAvailability.DeviceBusy:
      Result := ucaDeviceBusy;
  else
    Result := ucaNotSupported;
  end;
end;
{$ENDREGION}

{$REGION 'TSCUserConsentAvailabilityHelper'}
function TSCUserConsentAvailabilityHelper.ToString: string;
begin
  case Self of
    ucaAvailable:
      Result := 'available';
    ucaDeviceNotPresent:
      Result := 'device-not-present';
    ucaNotConfigured:
      Result := 'not-configured';
    ucaDisabledByPolicy:
      Result := 'disabled-by-policy';
    ucaDeviceBusy:
      Result := 'device-busy';
  else
    Result := 'not-supported';
  end;
end;

function TSCUserConsentAvailabilityHelper.IsAvailable: Boolean;
begin
  Result := Self = ucaAvailable;
end;
{$ENDREGION}

{$REGION 'TSCUserConsentResultHelper'}
function TSCUserConsentResultHelper.ToString: string;
begin
  case Self of
    ucrVerified:
      Result := 'verified';
    ucrDeviceNotPresent:
      Result := 'device-not-present';
    ucrNotConfigured:
      Result := 'not-configured';
    ucrDisabledByPolicy:
      Result := 'disabled-by-policy';
    ucrDeviceBusy:
      Result := 'device-busy';
    ucrRetriesExhausted:
      Result := 'retries-exhausted';
    ucrCanceled:
      Result := 'canceled';
    ucrNotSupported:
      Result := 'not-supported';
  else
    Result := 'error';
  end;
end;

function TSCUserConsentResultHelper.IsVerified: Boolean;
begin
  Result := Self = ucrVerified;
end;
{$ENDREGION}

{$REGION 'TSCUserConsent'}
class function TSCUserConsent.CheckAvailability: TSCUserConsentAvailability;
begin
  try
    var LAsync := TUI_UserConsentVerifier.CheckAvailabilityAsync;
    if LAsync = nil then
    begin
      Exit(ucaNotSupported);
    end;

    var LHandler := TSCAvailHandler.Create;
    var LKeep: IInterface := LHandler;   // 인터페이스 참조로 수명 유지(콜백 중 조기 해제 방지)
    LAsync.put_Completed(LHandler);

    PumpUntil(
      function: Boolean
      begin
        Result := LHandler.Done;
      end);

    if LHandler.Status <> AsyncStatus.Completed then
    begin
      Exit(ucaNotSupported);
    end;

    Result := MapAvailability(LHandler.Value);
  except
    Result := ucaNotSupported;
  end;
end;

class function TSCUserConsent.IsAvailable: Boolean;
begin
  Result := CheckAvailability = ucaAvailable;
end;

class function TSCUserConsent.Verify(const AMessage: string; AWindow: HWND): TSCUserConsentResult;
begin
  try
    var LStatics := TUI_UserConsentVerifier.Statics;

    var LInterop: IUserConsentVerifierInterop;
    if not Supports(LStatics, IUserConsentVerifierInterop, LInterop) then
    begin
      Exit(ucrNotSupported);
    end;

    var LWin := AWindow;
    if LWin = 0 then
    begin
      LWin := GetActiveWindow;
    end;

    var LWS := TWindowsString.Create(AMessage);
    var LAsync: IAsyncOperation_1__UI_UserConsentVerificationResult;
    if Failed(LInterop.RequestVerificationForWindowAsync(LWin, LWS, IID_IAsyncOp_VerificationResult, LAsync)) then
    begin
      Exit(ucrError);
    end;

    if LAsync = nil then
    begin
      Exit(ucrError);
    end;

    var LHandler := TSCVerifyHandler.Create;
    var LKeep: IInterface := LHandler;   // 인터페이스 참조로 수명 유지
    LAsync.put_Completed(LHandler);

    PumpUntil(
      function: Boolean
      begin
        Result := LHandler.Done;
      end);

    if LHandler.Status <> AsyncStatus.Completed then
    begin
      Exit(ucrCanceled);
    end;

    Result := MapResult(LHandler.Value);
  except
    Result := ucrError;
  end;
end;
{$ENDREGION}

end.
