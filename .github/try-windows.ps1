# Installs and uses the real program the way a person would, by pressing its buttons.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
Add-Type 'using System; using System.Runtime.InteropServices; public class Win {
  [DllImport("user32")] public static extern bool SystemParametersInfo(int a, int b, int c, int d);
  [DllImport("user32")] public static extern int GetDpiForWindow(IntPtr h);
  [DllImport("user32", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, string l);
  [DllImport("user32")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32")] public static extern void mouse_event(int f, int x, int y, int d, int e);
  [DllImport("user32")] public static extern bool ShowWindow(IntPtr h, int s);
  [DllImport("user32")] public static extern bool PostMessage(IntPtr h, int m, IntPtr w, IntPtr l); }'
trap { Shot 'failed'; break }
$AE = [Windows.Automation.AutomationElement]
function Check($what, $ok) { if (-not $ok) { throw "FAILED: $what" }; "ok: $what" }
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
$setup = "$PWD\dist\Foliage-Setup.exe"
$folder = "$env:LOCALAPPDATA\Programs\Foliage"
$installed = "$folder\Foliage.exe"
$data = "$env:LOCALAPPDATA\Foliage"
$icons = 'Desktop', 'Programs' | ForEach-Object { [Environment]::GetFolderPath($_) + '\Foliage.lnk' }
$saved = "$env:USERPROFILE\Downloads\combined.pdf"
node .github/samples.cjs make "$PWD\samples\two pages.pdf"
$photo = [Drawing.Bitmap]::new(900, 600); $photo.Save("$PWD\samples\photo.jpg", [Drawing.Imaging.ImageFormat]::Jpeg)

# Leftovers from version 1, which installed itself.
New-Item -ItemType Directory $folder, $data -Force | Out-Null
'old' | Set-Content $installed, "$installed.old", "$data\Foliage.html", "$data\icon-added"

Install $setup
Check 'it replaced version 1' ((Get-FileHash $installed).Hash -eq (Get-FileHash dist\Foliage.exe).Hash)
Check 'leftovers are gone' (-not (Test-Path "$installed.old", "$data\Foliage.html", "$data\icon-added" | Where-Object { $_ }))
$sh = New-Object -ComObject WScript.Shell
foreach ($i in $icons) { Check "icon opens it: $i" ((Test-Path $i) -and $sh.CreateShortcut($i).TargetPath -eq $installed) }

$env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = '--remote-debugging-port=9333' # another program must not get control this way
Start-Process $icons[0]
Check 'the desktop icon opens its window' (Until 30 { Window })
$choose = Until 30 { In-App '^Choose files' }
Check 'the page loaded' $choose
Check 'motion is on' (Until 10 { In-App '^Pause motion$' })
Check 'other programs cannot take control of it' (-not (Get-NetTCPConnection -LocalPort 9333 -State Listen -ErrorAction Ignore))
Check 'it starts no scripts' (-not (Get-CimInstance Win32_Process | Where-Object { $_.ParentProcessId -in (App).Id -and $_.Name -ne 'msedgewebview2.exe' }))

function Dialogs { $AE::RootElement.FindAll('Descendants', [Windows.Automation.PropertyCondition]::new($AE::ClassNameProperty, '#32770')) }
function Picker { Dialogs | Where-Object { $_.Current.Name -eq 'Open' } | Select-Object -First 1 } # looked up afresh, as it is still being built at first
function Message { Dialogs | Where-Object { $_.Current.Name -eq 'Foliage' } | Select-Object -First 1 }
function Show-Message { # prints and returns any message Foliage is showing
  $m = Message
  if ($m) { $m.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { "message: $($_.Current.Name)" } | Out-Host; $true }
}
function Click($x, $y) { $null = [Win]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 100; [Win]::mouse_event(2, 0, 0, 0, 0); [Win]::mouse_event(4, 0, 0, 0, 0) }
# Close the picker without choosing anything, with a real mouse and keyboard.
foreach ($way in 'X', 'Escape', 'Cancel', 'X', 'Escape', 'Cancel', 'X', 'X') {
  $r = (In-App '^Choose files').Current.BoundingRectangle
  Click ($r.X + $r.Width / 2) ($r.Y + $r.Height - 12)
  Check 'the file picker opens' (Until 20 { Picker })
  Start-Sleep 1
  # Windows can give Foliage the focus while the picker still has it locked. Being refused then must be harmless.
  $null = [Win]::PostMessage((Get-Process Foliage)[0].MainWindowHandle, 7, 0, 0); Start-Sleep 1
  Check 'focus during the picker is harmless' (-not (Show-Message))
  $r = (Picker).Current.BoundingRectangle
  switch ($way) {
    'X' { Click ($r.Right - 22) ($r.Top + 15) }
    'Escape' { [Windows.Forms.SendKeys]::SendWait('{ESC}') }
    'Cancel' { $r = ((Picker).FindAll('Descendants', [Windows.Automation.PropertyCondition]::new($AE::NameProperty, 'Cancel')) | Where-Object { $_.Current.ClassName -eq 'Button' }).Current.BoundingRectangle; Click ($r.X + $r.Width / 2) ($r.Y + $r.Height / 2) }
  }
  Check "the picker closes with $way" (Until 10 { -not (Picker) })
  Start-Sleep 1
  Check "Foliage stays open after $way" ((Window) -and -not (Show-Message) -and (In-App '^Choose files'))
}
$h = (Window).MainWindowHandle
foreach ($show in 6, 9, 3, 9) { $null = [Win]::ShowWindow($h, $show); Start-Sleep 1 } # minimize, restore, maximize, restore
Check 'it survives minimizing and maximizing' (In-App '^Choose files')
Press (In-App '^Choose files')
Check 'the file picker opens again' (Until 20 { Picker })
# 1148 is the name box and 1 is the Open button; both appear a moment after the picker does.
function Control($id, $class) {
  Until 20 { $p = Picker; if ($p) { $p.FindAll('Descendants', [Windows.Automation.PropertyCondition]::new($AE::AutomationIdProperty, $id)) |
    Where-Object { $_.Current.ClassName -eq $class -and $_.Current.NativeWindowHandle } | Select-Object -First 1 } }
}
$name = Control '1148' 'Edit'
$open = Control '1' 'Button'
Check 'the picker is ready' ($name -and $open)
$null = [Win]::SendMessage($name.Current.NativeWindowHandle, 0x0C, 0, "`"$PWD\samples\two pages.pdf`" `"$PWD\samples\photo.jpg`"") # set the text
$null = [Win]::PostMessage($open.Current.NativeWindowHandle, 0xF5, 0, 0) # click Open
Check 'both files are listed' (Until 30 { In-App '^2 files, 3 pages$' })
Press (In-App '^Combine and download$')
Check 'it says the PDF is saved' (Until 30 { In-App 'Saved combined\.pdf \(3 pages\)' })
Check 'combined PDF is in Downloads' (Until 10 { Test-Path $saved })
Check 'it has 3 pages' ((node .github/samples.cjs count $saved) -eq '3')
Shot 'combined'

# Change the display scaling while it is open.
$h = (Window).MainWindowHandle
$null = [Win]::SystemParametersInfo(0x9F, 1, 0, 1)
"scaling after the change: $(if (Until 5 { [Win]::GetDpiForWindow($h) -ne 96 }) { [Win]::GetDpiForWindow($h) } else { 'did not change here, so not tested' })"
Start-Sleep 2; Shot 'scaled'
$null = [Win]::SystemParametersInfo(0x9F, 0, 0, 1)

Install $setup # an update while it is open
Check 'setup closed the open copy and updated it' ((Get-FileHash $installed).Hash -eq (Get-FileHash dist\Foliage.exe).Hash)
if (-not (App)) { Start-Process $installed }
Check 'it opens after the update' (Until 60 { In-App '^Choose files' })
App | ForEach-Object { $null = $_.CloseMainWindow() }
Check 'closing the window closes the app' (Until 20 { -not (App) })

$null = Until 20 { -not (Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object CommandLine -match 'Foliage') }
Start-Process "$folder\unins000.exe" '/VERYSILENT', '/SUPPRESSMSGBOXES' -Wait
$null = Until 20 { -not ($folder, $data, $icons[0], $icons[1] | Where-Object { Test-Path $_ }) }
$folder, $data, $icons[0], $icons[1] | Where-Object { Test-Path $_ } | ForEach-Object { "left behind: $_"; Get-ChildItem $_ -Recurse -Force | Select-Object -First 8 -ExpandProperty FullName }
Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | ForEach-Object { "still running: $($_.CommandLine)" }
Check 'uninstalling removes everything' (Until 20 { -not (Test-Path $folder, $data, $icons[0], $icons[1] | Where-Object { $_ }) })
Check 'but keeps your PDFs' (Test-Path $saved)
