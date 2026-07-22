# Windows Hello Authentication (SCUserConsent)

**English** · [한국어](README.md)

A small Delphi wrapper (`SCUserConsent`) for verifying a user's identity with **Windows Hello**
(fingerprint, face, or PIN). Use it to replace a password prompt or login step with biometric
authentication.

## What is Windows Hello

Windows Hello is the authentication framework built into Windows 10 and later. It verifies the user
**without a password** using:

- **Fingerprint** (fingerprint sensor)
- **Face recognition** (infrared camera)
- **PIN** (a device-bound PIN)

Your app never handles the credential itself. The OS verifies the user on a secure system surface and
returns **only a success/failure result** — fingerprint and face data never reach your app, so it is
safe by design.

Under the hood it uses the WinRT API `Windows.Security.Credentials.UI.UserConsentVerifier`.

## Requirements

| Item | Requirement |
|---|---|
| OS | **Windows 10 or later** (Windows Hello support with a PIN/fingerprint/face enrolled) |
| Delphi | A **modern Delphi** that ships the WinRT binding `Winapi.Security.Credentials`. This unit is verified on **Delphi 13 (RAD Studio 37.0)**. |
| Platform | **Win32 / Win64**, both supported |
| Packaging | **No MSIX package identity required** — works from a plain Win32 desktop app |

On unsupported environments (older Windows, Hello not set up, etc.) it never raises — it returns a safe
status such as `NotSupported` / `NotConfigured`.

## The key for desktop apps (HWND association)

The plain WinRT `UserConsentVerifier.RequestVerificationAsync` was designed for UWP, so on a classic
Win32 app the consent dialog is not associated with a window and may fail to appear.

`SCUserConsent` declares the **`IUserConsentVerifierInterop`** interface (IID
`{39E050C3-4E74-441A-8DC0-B81104DF949C}`) — which the Delphi RTL does not provide — and associates your
form's **`HWND`** with the dialog. This makes it work correctly from ordinary VCL desktop apps. The
WinRT async call is awaited synchronously via an STA message pump, so `Verify` blocks until the dialog
closes and then returns the result.

## Usage

Add only `SCUserConsent` to your `uses` clause (no other dependency).

```pascal
uses
  SCUserConsent;

// 1) Check whether Windows Hello is available
if TSCUserConsent.IsAvailable then
begin
  // 2) Request verification — blocks until the dialog closes (synchronous).
  //    The second argument is the window handle to anchor the dialog. 0 = active window.
  if TSCUserConsent.Verify('Authenticate to sign in.', Handle).IsVerified then
  begin
    // Success -> proceed with login / protected work
    ShowMessage('Welcome!');
  end
  else
  begin
    ShowMessage('Authentication failed or was cancelled.');
  end;
end
else
begin
  // No fingerprint/PIN enrolled, etc. -> fall back to password or another method
  ShowMessage('Windows Hello is not available on this PC.');
end;
```

### API summary

```pascal
type
  TSCUserConsent = class
    class function CheckAvailability: TSCUserConsentAvailability;
    class function IsAvailable: Boolean;   // shortcut for CheckAvailability = ucaAvailable
    class function Verify(const AMessage: string; AWindow: HWND = 0): TSCUserConsentResult;
  end;
```

**`TSCUserConsentAvailability`** — availability

| Value | Meaning |
|---|---|
| `ucaAvailable` | Available (Hello configured) |
| `ucaDeviceNotPresent` | No biometric device |
| `ucaNotConfigured` | Windows Hello not set up (enrollment required) |
| `ucaDisabledByPolicy` | Disabled by policy |
| `ucaDeviceBusy` | Device busy |
| `ucaNotSupported` | Not supported (e.g. older OS) |

**`TSCUserConsentResult`** — verification result

| Value | Meaning |
|---|---|
| `ucrVerified` | **Authentication succeeded** |
| `ucrDeviceNotPresent` | No biometric device |
| `ucrNotConfigured` | Hello not set up |
| `ucrDisabledByPolicy` | Disabled by policy |
| `ucrDeviceBusy` | Device busy |
| `ucrRetriesExhausted` | Retry limit reached |
| `ucrCanceled` | Cancelled by the user |
| `ucrNotSupported` | Not supported |
| `ucrError` | Other error |

Both enums provide a `ToString` (lowercase string) and `IsAvailable` / `IsVerified` helpers.

```pascal
var LRes := TSCUserConsent.Verify('Authenticate', Handle);
if LRes.IsVerified then ... ;
Log('result: ' + LRes.ToString);   // e.g. 'verified', 'canceled'
```

## Demo

Build and run `src\UserConsentDemo.dpr` (`bin\UserConsentDemo.exe`):

- **Check availability** button — shows the current PC's Windows Hello status
- **Authenticate with fingerprint / PIN** button — opens the Hello dialog (success = green, failure/cancel = red)

On a PC with Windows Hello configured you can try real fingerprint/PIN verification. On a PC without it,
the status shows "not configured" and the authenticate button is disabled.

### Command-line build

```
dcc64 -B src\UserConsentDemo.dpr -NSWinapi;System;System.Win;Vcl -Usrc -Ebin
```

## Project layout

```
UserConsent\
  src\    SCUserConsent.pas          # the wrapper unit (the only dependency)
          UserConsentDemo.dpr        # demo project
          UserConsent.Main.pas/.dfm  # demo form (standard VCL)
  bin\    UserConsentDemo.exe        # build output
  README.md / README.en.md          # documentation (Korean / English)
```

## License

MIT License.
