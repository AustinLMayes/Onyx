function Test-Onyx { [bool](Get-Process Onyx -ErrorAction SilentlyContinue) }

# A cue's macro is text, one command per line. RELEASE IntList 73 releases the cuelist with ID 73.
$Release = '^RELEASE IntList \d+$'
function Get-Lines($data) { "$data" -split "`n" | % { $_.Trim() } | ? { $_ } }

# Same lines in any order
function Test-Same($a, $b) { (($a | Sort-Object) -join "`n") -ceq (($b | Sort-Object) -join "`n") }

# The page's slots in order, each with the macro in its SEGMENT CONFIG cue. Works on a snapshot too
function Get-Page($show, $page, $cue, $last) {
  $lists = @{}
  $cues = @{}
  $show.CueListsV3 | % { $lists[[int]$_.CueListId] = $_ }
  $show.CueValuesV3 | ? { $_.CueId -eq $cue } | % { $cues[[int]$_.CueListId] = $_ }
  $buttons = $show.MatrixV2 | ? { $_.MatrixPage -eq $page -and $_.MatrixPosX -ne $last } | Sort-Object { [int]$_.MatrixPosX }
  if (!$buttons) { throw "Page $page of $($show.show) is missing or empty" }
  $slots = foreach ($button in $buttons) {
    $id = [int]$button.MatrixCueListId
    if (!$lists.ContainsKey($id)) { throw "Page $page x$($button.MatrixPosX) has a cuelist that isn't in the show" }
    [pscustomobject]@{
      x = [int]$button.MatrixPosX
      id = $id
      number = "$($lists[$id].VisCueListId / 10000)"
      name = $lists[$id].CueListName
      row = $cues[$id].Row
      macro = @(Get-Lines $cues[$id].MacroData)
    }
  }
  [pscustomobject]@{ page = $page; show = $show; lists = $lists; first = @($slots)[0].id; slots = @($slots) }
}

function Read-Page($page, $cue, $last) {
  if (!(Test-Onyx)) { throw "Onyx isn't running, open the show first" }
  Get-Page (Read-Show) $page $cue $last
}

# Layout is which cuelist is in which slot. State is that plus every macro, to tell if anything changed between two reads.
function Get-Layout($now) { @($now.slots | % { "x$($_.x) $($_.id)" }) -join ', ' }
function Get-State($now) { $now.slots | Select-Object x, id, row, macro | ConvertTo-Json -Depth 4 -Compress }

# The fix: each slot releases the one before it. A cuelist used in two slots has one macro, so it gets both releases.
function Get-FixedReleases($now) {
  $releases = @{}
  $before = $null
  foreach ($slot in $now.slots) {
    $line = "RELEASE IntList $($before.id)"
    if ($before -and $before.id -ne $slot.id -and $releases[$slot.id] -notcontains $line) { $releases[$slot.id] += @($line) }
    $before = $slot
  }
  $releases
}

# The undo: the releases from the newest snapshot. Refuses if the slots or the show aren't the ones it was taken of.
function Get-SavedReleases($now, $cue, $last, $dir) {
  $file = Get-ChildItem $dir -Filter "page$($now.page)-*.json" | Sort-Object Name | Select-Object -Last 1
  if (!$file) { throw 'There is nothing to undo' }
  $saved = [IO.File]::ReadAllText($file.FullName) | ConvertFrom-Json
  if ($saved.show -cne $now.show.show) { throw "The snapshot is of $($saved.show), not $($now.show.show)" }
  $old = Get-Page $saved $now.page $cue $last
  if ((Get-Layout $old) -ne (Get-Layout $now)) { throw 'The slots changed since the snapshot. Run the fix again instead' }
  Write-Host "Undoing the fix from $($saved.taken)"
  $releases = @{}
  $old.slots | ? { $null -ne $_.row } | % { $releases[$_.id] = $_.macro -cmatch $Release }
  $releases
}

# The full macro to write for each slot: everything that isn't a release stays, then the new releases. x1 is never written.
# Safety check: refuses any macro with characters that could break the command sent to Onyx.
function Get-Macros($now, $releases) {
  $wanted = @{}
  foreach ($slot in $now.slots) {
    if ($slot.id -eq $now.first -or $null -eq $slot.row -or !$releases.ContainsKey($slot.id)) { continue }
    $lines = @($slot.macro -cnotmatch $Release) + $releases[$slot.id]
    $bad = @($slot.macro + $lines) -cnotmatch '^[A-Za-z0-9_ %.-]+$'
    if ($bad) { throw "$($slot.name) has a macro this can't write safely: $($bad[0])" }
    $wanted[$slot.id] = $lines
  }
  $wanted
}

# The cuelists a macro releases, by name
function Get-Names($now, $lines) {
  $names = foreach ($line in @($lines) -cmatch $Release) {
    $id = [int]($line -split ' ')[-1]
    if ($now.lists.ContainsKey($id)) { $now.lists[$id].CueListName } else { "$id (deleted)" }
  }
  if (!$names) { return 'nothing' }
  $names -join ', '
}

function Show-Slots($now, $wanted) {
  foreach ($slot in $now.slots) {
    Write-Host "$("x$($slot.x)".PadRight(5))$($slot.number) $($slot.name)"
    if ($slot.id -eq $now.first) { Write-Host '       left alone'; continue }
    if (!$wanted.ContainsKey($slot.id)) { Write-Host '       no SEGMENT CONFIG cue, set its release by hand' -ForegroundColor Yellow; continue }
    $before = Get-Names $now $slot.macro
    if (Test-Same $slot.macro $wanted[$slot.id]) { Write-Host "       release $before"; continue }
    Write-Host "       release $before -> $(Get-Names $now $wanted[$slot.id])" -ForegroundColor Cyan
  }
}

function Get-Changes($now, $wanted) {
  $seen = @()
  foreach ($slot in $now.slots) {
    if ($seen -contains $slot.id -or !$wanted.ContainsKey($slot.id)) { continue }
    if (Test-Same $slot.macro $wanted[$slot.id]) { continue }
    $seen += $slot.id
    $slot
  }
}

# Safety check: saves the page as it was, for the undo, and reads the file back before anything is written to Onyx.
function Save-Snapshot($now, $dir, $prefix) {
  $show = $now.show
  $buttons = @($show.MatrixV2 | ? { $_.MatrixPage -eq $now.page })
  $ids = @($buttons.MatrixCueListId)
  $path = Join-Path $dir "$prefix$($now.page)-$(Get-Date -Format 'yyyy-MM-dd-HHmmss').json"
  $json = [ordered]@{
    taken = $show.taken
    show = $show.show
    page = $now.page
    MatrixV2 = $buttons
    CueListsV3 = @($show.CueListsV3 | ? { $ids -contains $_.CueListId })
    CueValuesV3 = @($show.CueValuesV3 | ? { $ids -contains $_.CueListId })
  } | ConvertTo-Json -Depth 4
  [IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding $false))
  if (([IO.File]::ReadAllText($path) | ConvertFrom-Json).show -cne $show.show) { throw "The snapshot didn't save right: $path" }
  Write-Host "Saved $path"
}

function Send-Macros($changes, $wanted) {
  try { $changes | % { Set-Macro $_.id $_.row $wanted[$_.id] } }
  catch { "Onyx refused a change: $($_.Exception.Message)" }
}

# Safety check: every slot that doesn't match what was sent. Empty means it all took.
function Get-Failures($after, $now, $wanted) {
  if ((Get-Layout $after) -ne (Get-Layout $now)) { 'The slots changed while this was writing' }
  foreach ($slot in $after.slots) {
    $lines = $wanted[$slot.id]
    if (!$wanted.ContainsKey($slot.id) -or (Test-Same $slot.macro $lines)) { continue }
    "x$($slot.x) $($slot.name) has $($slot.macro -join ', '), expected $($lines -join ', ')"
  }
}

# Safety check: read back what Onyx has now. It can take a moment to show up, so try 5 times, a second apart
function Read-Failures($now, $wanted, $cue, $last) {
  for ($try = 1; $try -le 5; $try++) {
    if ($try -gt 1) { Start-Sleep -Seconds 1 }
    try { $failures = @(Get-Failures (Read-Page $now.page $cue $last) $now $wanted) }
    catch { $failures = @("Couldn't read the page back: $($_.Exception.Message)") }
    if (!$failures) { return }
  }
  $failures
}

# The whole run, in the order at the top of this file
function Update-Releases($page, $cue, $last, $dir, $undo) {
  $now = Read-Page $page $cue $last
  Write-Host "$($now.show.show), page $page"
  $releases = if ($undo) { Get-SavedReleases $now $cue $last $dir } else { Get-FixedReleases $now }
  $wanted = Get-Macros $now $releases
  Show-Slots $now $wanted
  Write-Host ''
  $changes = @(Get-Changes $now $wanted)
  if (!$changes) { Write-Host 'Nothing to change' -ForegroundColor Green; return }
  if ((Read-Host 'Apply? Y/N') -notmatch '^\s*y(es)?\s*$') { Write-Host 'Nothing was changed'; return }

  # Safety check: someone may have edited the page while this sat at the question
  $latest = Read-Page $page $cue $last
  if ((Get-State $latest) -cne (Get-State $now)) { throw "Page $page changed while this waited. Run it again" }
  Save-Snapshot $latest $dir $(if ($undo) { 'before-undo-page' } else { 'page' })
  $failures = @(Send-Macros $changes $wanted) + @(Read-Failures $now $wanted $cue $last)
  Write-Host ''
  if ($failures) {
    Write-Host 'FAILED. The page may be half changed' -ForegroundColor Red
    $failures | % { Write-Host "  $_" -ForegroundColor Red }
    Write-Host $(if ($undo) { 'Run this again, or set the releases by hand' } else { "Run Undo Page $page Fix to put it back" }) -ForegroundColor Red
    exit 1
  }
  Write-Host 'Done, every slot matches' -ForegroundColor Green
  Write-Host 'Save the show in Onyx to keep it' -ForegroundColor Yellow
}
