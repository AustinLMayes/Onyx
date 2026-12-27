$ErrorActionPreference='Stop'
$run = $args[0]
$fake = [IO.File]::ReadAllText("$run.json") | ConvertFrom-Json
$data = $fake.show
$script:reads = 0
function Start-Sleep { }
function Read-Host($question) { Write-Host $question; $fake.answer }
function Test-Onyx { $fake.running }
function Read-Show {
  $script:reads++
  if ($script:reads -eq $fake.edited_on_read) { Set-FakeMacro 41 3 'TRIGGER IntList 54' }
  if ($script:reads -eq $fake.lost_on_read) { $fake.running = $false }
  $data | ConvertTo-Json -Depth 4 | ConvertFrom-Json
}
function Set-FakeMacro($id, $row, $lines) {
  ($data.CueValuesV3 | ? { $_.CueListId -eq $id -and $_.Row -eq $row }).MacroData = $lines -join "`n"
  [IO.File]::WriteAllText("$run-after.json", ($data | ConvertTo-Json -Depth 4))
}
function Set-Macro($id, $row, $lines) {
  Write-Host "SENT $id $row $($lines -join ',')"
  if ($id -eq $fake.throws) { throw 'RPC server is unavailable' }
  if ($id -ne $fake.ignores) { Set-FakeMacro $id $row $lines }
}
