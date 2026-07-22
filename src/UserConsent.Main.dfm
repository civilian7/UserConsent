object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Windows Hello Demo'
  ClientHeight = 320
  ClientWidth = 520
  Position = poScreenCenter
  OnCreate = FormCreate
  TextHeight = 15
  object pnlBg: TPanel
    Left = 0
    Top = 0
    Width = 520
    Height = 320
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 0
    object lblTitle: TLabel
      Left = 28
      Top = 26
      Width = 400
      Height = 26
    end
    object lblAvail: TLabel
      Left = 28
      Top = 82
      Width = 464
      Height = 18
    end
    object lblResult: TLabel
      Left = 28
      Top = 214
      Width = 464
      Height = 18
    end
    object btnCheck: TButton
      Left = 28
      Top = 128
      Width = 170
      Height = 42
      TabOrder = 0
    end
    object btnVerify: TButton
      Left = 214
      Top = 128
      Width = 210
      Height = 42
      TabOrder = 1
    end
  end
end
