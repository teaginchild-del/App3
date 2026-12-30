# Updates the installed copy many times while it is open, since a timing problem can hide in one try.
$ErrorActionPreference = 'Stop'
$installed = "$env:LOCALAPPDATA\Programs\Foliage\Foliage.exe"
$log = "$env:LOCALAPPDATA\Foliage\setup-problem.txt"
function Until($seconds, $test) {
  foreach ($i in 1..($seconds * 10)) { if (& $test) { return $true }; Start-Sleep -Milliseconds 100 }
  $false
}
function Running { Get-Process Foliage, newer -ErrorAction Ignore }
Copy-Item dist\Foliage.exe newer.exe
Start-Process "$PWD\dist\Foliage.exe"
if (-not (Until 60 { Test-Path "$env:LOCALAPPDATA\Foliage\icon-added" })) { throw 'FAILED: first install' }
Running | Stop-Process -Force
$failed = 0
foreach ($round in 1..12) {
  $null = Until 10 { -not (Running) }
  Start-Process $installed
  $null = Until 20 { (Get-Process Foliage -ErrorAction Ignore).MainWindowTitle -eq 'Foliage' }
  if ($round % 2) { Start-Sleep 2 } # half the rounds start the update right away, half once the app has settled
  Add-Content newer.exe 'x' -NoNewline
  $want = (Get-FileHash newer.exe).Hash
  $p = Start-Process "$PWD\newer.exe" -PassThru -RedirectStandardError "err$round.txt"
  $ok = Until 12 { (Test-Path $installed) -and (Get-FileHash $installed -ErrorAction Ignore).Hash -eq $want }
  "round ${round}: updated=$ok still-open=$(-not $p.HasExited)"
  if (-not $ok) { $failed++; Get-Content "err$round.txt", $log -ErrorAction Ignore; Get-ChildItem (Split-Path $installed) | Out-String }
  Remove-Item $log -ErrorAction Ignore
  Running | Stop-Process -Force
}
if ($failed) { throw "FAILED: $failed of 12 updates" }
