# Installs and uses the real program the way a person would, by pressing its buttons.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
$AE = [Windows.Automation.AutomationElement]
function Check($what, $ok) { if (-not $ok) { Shot 'failed'; throw "FAILED: $what" }; "ok: $what" }
function Until($seconds, $test) {
  $end = (Get-Date).AddSeconds($seconds)
  do { $r = & $test; if ($r) { return $r }; Start-Sleep -Milliseconds 250 } while ((Get-Date) -lt $end)
}
function Shot($name) {
  try {
    $b = [Windows.Forms.SystemInformation]::VirtualScreen
    $bmp = [Drawing.Bitmap]::new($b.Width, $b.Height)
    [Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
    $bmp.Save("$PWD\test-output\$name.png")
  } catch { "no screenshot: $_" | Out-Host }
}
function App { Get-Process Foliage -ErrorAction Ignore }
function Window { App | Where-Object MainWindowTitle -eq 'Foliage' }
function Find($root, $property, $value) {
  $root.FindFirst('Descendants', [Windows.Automation.PropertyCondition]::new($property, $value))
}
function In-App($pattern) { # the first thing in the window whose name matches
  $w = Window; if (-not $w) { return }
  $AE::FromHandle($w.MainWindowHandle).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) |
    Where-Object { $_.Current.Name -match $pattern } | Select-Object -First 1
}
function Press($element) { $element.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Install($file) {
  $p = Start-Process $file '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=$PWD\test-output\setup.log" -PassThru -Wait
  Check "setup finishes ($($p.ExitCode))" ($p.ExitCode -eq 0)
}
New-Item -ItemType Directory test-output, samples -Force | Out-Null
foreach ($off in 'none', 'show', 'before', 'plain', 'nocsp') {
  $env:OFF = $off
  Start-Process "$PWD\dist\Foliage.exe" -RedirectStandardError "$off.txt"
  $ok = Until 12 { In-App '^Choose files' }
  "=== $off : works=$([bool]$ok)"; Get-Content "$off.txt"; Shot $off
  $w = Window; if ($w) { $AE::FromHandle($w.MainWindowHandle).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | Select-Object -First 12 | ForEach-Object { "   $($_.Current.ClassName) | $($_.Current.Name) | $($_.Current.BoundingRectangle)" } }
  Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | ForEach-Object { '   engine ' + [regex]::Match($_.CommandLine, '--type=\S+').Value + ' ' + $_.ProcessId }
  App | Stop-Process -Force; Start-Sleep 2
}
