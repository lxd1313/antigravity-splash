$ErrorActionPreference = 'Stop'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'

& $csc `
  /nologo `
  /target:winexe `
  /platform:x64 `
  /optimize+ `
  /win32icon:"$dir\antigravity.ico" `
  /out:"$dir\AntigravityLauncher.exe" `
  /reference:System.dll `
  /reference:System.Drawing.dll `
  /reference:System.Windows.Forms.dll `
  /reference:System.Web.Extensions.dll `
  /reference:"$dir\Microsoft.Web.WebView2.Core.dll" `
  /reference:"$dir\Microsoft.Web.WebView2.WinForms.dll" `
  "$dir\AntigravityLauncher.cs"

Write-Host "Build succeeded: $dir\AntigravityLauncher.exe"
