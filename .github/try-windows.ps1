# Uses the real program the way a person would: first run, combine files, close, reopen from the icon.
$ErrorActionPreference = 'Stop'
function Check($what, $ok) { if (-not $ok) { throw "FAILED: $what" }; "ok: $what" }
function Wait-For($what, $test) {
  foreach ($i in 1..120) { if (& $test) { "ok: $what"; return }; Start-Sleep -Milliseconds 500 }
  Get-Content "$env:LOCALAPPDATA\Foliage\setup-problem.txt" -ErrorAction Ignore | Out-Host
  throw "FAILED: $what"
}
function Shot($name) {
  try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $b = [Windows.Forms.SystemInformation]::VirtualScreen
    $bmp = [Drawing.Bitmap]::new($b.Width, $b.Height)
    [Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
    $bmp.Save("$PWD\test-output\$name.png")
  } catch { "no screenshot: $_" }
}
function Has-Window { [bool](Get-Process Foliage -ErrorAction Ignore | Where-Object MainWindowTitle -eq 'Foliage') }
function Close-App {
  Get-Process Foliage | ForEach-Object { $_.CloseMainWindow() | Out-Null }
  Wait-For 'closing the window closes the app' { -not (Get-Process Foliage -ErrorAction Ignore) }
}
New-Item -ItemType Directory test-output -Force | Out-Null
$installed = "$env:LOCALAPPDATA\Programs\Foliage\Foliage.exe"
$icons = 'Desktop', 'Programs' | ForEach-Object { [Environment]::GetFolderPath($_) + '\Foliage.lnk' }
$saved = "$env:USERPROFILE\Downloads\from-exe.pdf"

$env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = '--remote-debugging-port=9333' # lets the test press buttons
# The same setting as a machine policy, in case the variable is ignored for programs run as administrator.
$policy = 'HKLM:\Software\Policies\Microsoft\Edge\WebView2\AdditionalBrowserArguments'
New-Item $policy -Force | Out-Null
Set-ItemProperty $policy 'Foliage.exe' '--remote-debugging-port=9333'
Start-Process "$PWD\dist\Foliage.exe"
Wait-For 'its own window is open' { Has-Window }
Wait-For 'icons added' { (Test-Path $icons[0]) -and (Test-Path $icons[1]) }
$sh = New-Object -ComObject WScript.Shell
foreach ($i in $icons) { Check "icon opens the installed copy: $i" ($sh.CreateShortcut($i).TargetPath -eq $installed) }
node .github/try-page.mjs
$combined = $LASTEXITCODE -eq 0
if ($combined) {
  Wait-For 'combined PDF is in Downloads' { Test-Path $saved }
  Copy-Item $saved test-output
  Shot 'combined'
} else { # say why, finish the other checks, then fail at the end
  Shot 'failed'
  "administrator: $(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators'))"
  Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object CommandLine -notmatch '--type=' | ForEach-Object { "engine: $($_.CommandLine)" }
  Get-NetTCPConnection -LocalPort 9333 -ErrorAction Ignore | Out-String
}
Remove-Item $policy -Recurse
Close-App

$env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = ''
Start-Process $icons[0]
Wait-For 'the desktop icon opens it' { Has-Window }
Check 'the installed copy is the one running' ((Get-Process Foliage).Path -eq $installed)

# Opening a newer download while the installed copy is open updates it.
Copy-Item dist\Foliage.exe newer.exe
Add-Content newer.exe 'x' -NoNewline
Start-Process "$PWD\newer.exe"
$want = (Get-FileHash newer.exe).Hash
Wait-For 'a newer download updates the installed copy' { (Test-Path $installed) -and (Get-FileHash $installed).Hash -eq $want }
Get-Process newer | Stop-Process
Close-App
if (-not $combined) { throw 'FAILED: combining files' }
