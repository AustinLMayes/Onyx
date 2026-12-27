# A cue's macro is text, one command per line. RELEASE IntList 73 releases the cuelist with ID 73.
function Get-Lines($data) { @("$data" -split "`n" | % { $_.Trim() } | ? { $_ }) }
function Get-Releases($lines) { @($lines | ? { $_ -cmatch '^RELEASE IntList \d+$' }) }

# Same lines in any order
function Test-Same($a, $b) { (@($a | Sort-Object) -join "`n") -ceq (@($b | Sort-Object) -join "`n") }
function Test-Yes($question) { (Read-Host $question) -match '^\s*y(es)?\s*$' }

# One read of the page: its slots in order, and the macro in each slot's SEGMENT CONFIG cue
function Read-Page($page, $cue, $last) {
  if (!(Test-Onyx)) { throw "Onyx isn't running. Open the show, then try again" }
  $show = Read-Show
  $names = @{}; $numbers = @{}; $rows = @{}; $macros = @{}
  foreach ($c in $show.CueListsV3) { $names[[int]$c.CueListId] = $c.CueListName; $numbers[[int]$c.CueListId] = ($c.VisCueListId / 10000).ToString('0.####', [Globalization.CultureInfo]::InvariantCulture) }
  $slots = @($show.MatrixV2 | ? { $_.MatrixPage -eq $page -and $_.MatrixPosX -ne $last } | Sort-Object { [int]$_.MatrixPosX } | % { [pscustomobject]@{ x = [int]$_.MatrixPosX; id = [int]$_.MatrixCueListId } })
  if (!$slots) { throw "Page $page is missing from $($show.show), or has nothing on it" }
  $gone = @($slots | ? { !$names.ContainsKey($_.id) })
  if ($gone) { throw "Page $page x$($gone[0].x) has a cuelist that isn't in the show" }
  foreach ($c in $show.CueValuesV3) {
    if ($c.CueId -eq $cue -and $slots.id -contains $c.CueListId) { $rows[[int]$c.CueListId] = [int]$c.Row; $macros[[int]$c.CueListId] = @(Get-Lines $c.MacroData) }
  }
  [pscustomobject]@{ page = $page; show = $show; names = $names; numbers = $numbers; slots = $slots; rows = $rows; macros = $macros }
}

# Layout is which cuelist is in which slot. State is that plus every macro, to tell if anything changed between two reads.
function Get-Layout($now) { @($now.slots | % { "x$($_.x) $($_.id)" }) -join ', ' }
function Get-State($now) { (Get-Layout $now) + "`n" + (@($now.macros.Keys | Sort-Object | % { "$_ $($now.macros[$_] -join '|')" }) -join "`n") }

# The fix: each slot releases the one before it. A cuelist used in two slots has one macro, so it gets both releases.
function Get-FixedReleases($now) {
  $wanted = @{}
  foreach ($id in $now.macros.Keys) { $wanted[$id] = @() }
  for ($i = 1; $i -lt $now.slots.Count; $i++) {
    $before = $now.slots[$i - 1].id; $id = $now.slots[$i].id
    if ($before -eq $id -or !$wanted.ContainsKey($id) -or $wanted[$id] -contains "RELEASE IntList $before") { continue }
    $wanted[$id] += "RELEASE IntList $before"
  }
  $wanted
}

# The undo: the releases from the newest snapshot. Refuses if the slots or the show aren't the ones it was taken of.
function Get-SavedReleases($now, $cue, $last, $dir) {
  $file = Get-ChildItem $dir -Filter "page$($now.page)-*.json" -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
  if (!$file) { throw "There's nothing to undo, no snapshot of page $($now.page) has been saved on this PC" }
  $saved = [IO.File]::ReadAllText($file.FullName) | ConvertFrom-Json
  if ($saved.show -cne $now.show.show) { throw "The newest snapshot is of $($saved.show), the open show is $($now.show.show)" }
  $layout = @($saved.MatrixV2 | ? { $_.MatrixPosX -ne $last } | Sort-Object { [int]$_.MatrixPosX } | % { "x$($_.MatrixPosX) $($_.MatrixCueListId)" }) -join ', '
  if ($layout -ne (Get-Layout $now)) { throw "The slots on page $($now.page) have changed since the snapshot from $($saved.taken), so its releases don't fit any more. Run the fix again instead" }
  Write-Host "Putting back the releases from $($saved.taken)"
  $wanted = @{}
  foreach ($c in $saved.CueValuesV3) { if ($c.CueId -eq $cue -and $now.macros.ContainsKey([int]$c.CueListId)) { $wanted[[int]$c.CueListId] = @(Get-Releases (Get-Lines $c.MacroData)) } }
  $wanted
}

# The full macro to write for each slot: everything that isn't a release stays, then the new releases.
# Safety check: refuses any macro with characters that could break the command sent to Onyx.
function Get-Macros($now, $releases) {
  $res = @{}
  foreach ($id in $releases.Keys) {
    $res[$id] = @($now.macros[$id] | ? { $_ -cnotmatch '^RELEASE IntList \d+$' }) + @($releases[$id])
    $bad = @(@($now.macros[$id]) + $res[$id] | ? { $_ -cnotmatch '^[A-Za-z0-9_ %.-]+$' })
    if ($bad) { throw "$($now.names[$id]) has a macro this can't write safely: $($bad[0])" }
  }
  $res
}

# The cuelists a macro releases, by name
function Get-Names($now, $lines) {
  $names = @(Get-Releases $lines | % { $id = [int]($_ -split ' ')[-1]; if ($now.names.ContainsKey($id)) { $now.names[$id] } else { "$id (deleted)" } })
  if ($names) { $names -join ', ' } else { 'nothing' }
}

function Show-Slots($now, $wanted) {
  foreach ($slot in $now.slots) {
    $id = $slot.id
    Write-Host ("x$($slot.x)".PadRight(5) + "$($now.numbers[$id]) $($now.names[$id])")
    if (!$wanted.ContainsKey($id)) { Write-Host '       no SEGMENT CONFIG cue, set its release by hand' -ForegroundColor Yellow; continue }
    $before = Get-Names $now $now.macros[$id]
    if (Test-Same $now.macros[$id] $wanted[$id]) { Write-Host "       release $before"; continue }
    Write-Host "       release $before -> $(Get-Names $now $wanted[$id])" -ForegroundColor Cyan
  }
}

# Safety check: saves the page as it was, for the undo, and reads the file back before anything is written to Onyx.
function Save-Snapshot($now, $dir, $prefix) {
  [void](New-Item -ItemType Directory -Force $dir)
  $ids = @($now.show.MatrixV2 | ? { $_.MatrixPage -eq $now.page } | % { $_.MatrixCueListId })
  $path = Join-Path $dir "$prefix$($now.page)-$(Get-Date -Format 'yyyy-MM-dd-HHmmss').json"
  $json = [ordered]@{
    taken = $now.show.taken; show = $now.show.show; page = $now.page
    MatrixV2 = @($now.show.MatrixV2 | ? { $_.MatrixPage -eq $now.page })
    CueListsV3 = @($now.show.CueListsV3 | ? { $ids -contains $_.CueListId })
    CueValuesV3 = @($now.show.CueValuesV3 | ? { $ids -contains $_.CueListId })
  } | ConvertTo-Json -Depth 4
  [IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding $false))
  if (([IO.File]::ReadAllText($path) | ConvertFrom-Json).show -cne $now.show.show) { throw "The snapshot didn't save right: $path" }
  Write-Host "Saved $path"
}

# Safety check: every slot that doesn't match what was sent. Empty means it all took.
function Get-Failures($now, $layout, $wanted) {
  if ((Get-Layout $now) -ne $layout) { "The slots on page $($now.page) changed while this was writing" }
  foreach ($slot in $now.slots) {
    if ($wanted.ContainsKey($slot.id) -and !(Test-Same $now.macros[$slot.id] $wanted[$slot.id])) { "x$($slot.x) $($now.names[$slot.id]) has $($now.macros[$slot.id] -join ', '), expected $($wanted[$slot.id] -join ', ')" }
  }
}

# The whole run, in the order at the top of this file
function Update-Releases($page, $cue, $last, $dir, $undo) {
  $now = Read-Page $page $cue $last
  Write-Host "$($now.show.show), page $page"
  $wanted = Get-Macros $now $(if ($undo) { Get-SavedReleases $now $cue $last $dir } else { Get-FixedReleases $now })
  Show-Slots $now $wanted
  Write-Host ''
  $changed = @($now.slots.id | Select-Object -Unique | ? { $wanted.ContainsKey($_) -and !(Test-Same $now.macros[$_] $wanted[$_]) })
  if (!$changed) { Write-Host "No changes, $(if ($undo) { 'every release already matches the snapshot' } else { 'every slot already releases the one before it' })" -ForegroundColor Green; return }
  if (!(Test-Yes 'Apply? Y/N')) { Write-Host 'Nothing was changed'; return }

  $layout = Get-Layout $now
  # Safety check: someone may have edited the page while this sat at the question
  $latest = Read-Page $page $cue $last
  if ((Get-State $latest) -cne (Get-State $now)) { throw "Page $page changed while this was waiting, so run it again" }
  Save-Snapshot $latest $dir $(if ($undo) { 'before-undo-page' } else { 'page' })
  $failures = @()
  try { foreach ($id in $changed) { Set-Macro $id $now.rows[$id] $wanted[$id] } } catch { $failures += "Onyx refused a change: $($_.Exception.Message)" }
  # Safety check: read back what Onyx has now. It can take a moment to show up, so try 5 times, a second apart
  $unread = $null
  for ($try = 0; $try -lt 5; $try++) {
    if ($try) { Start-Sleep -Seconds 1 }
    try { $unread = $null; $after = Read-Page $page $cue $last; $wrong = @(Get-Failures $after $layout $wanted); if (!$wrong) { break } } catch { $unread = $_.Exception.Message }
  }
  if ($unread) { $failures += "Couldn't read page $page back: $unread" } else { $failures += $wrong }
  Write-Host ''
  if ($failures) {
    Write-Host 'FAILED. The page may be half changed' -ForegroundColor Red
    $failures | % { Write-Host "  $_" -ForegroundColor Red }
    Write-Host $(if ($undo) { 'Run this again. If it still fails, set the releases by hand' } else { "Run Undo Page $page Fix to put it back" }) -ForegroundColor Red
    exit 1
  }
  Write-Host 'Done. Every slot was read back and matches' -ForegroundColor Green
  Write-Host 'Now save the show in Onyx, or this is lost when it closes' -ForegroundColor Yellow
}
