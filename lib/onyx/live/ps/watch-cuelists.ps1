function Say($line) { [Console]::Out.WriteLine($line) }
function Get-ParentId($id) { (Get-CimInstance Win32_Process -Filter "ProcessId=$id").ParentProcessId }

function Read-Active {
  $active = @{}
  Read-Cuelists | ? { $_.active } | % { $active["$($_.number) $($_.name)"] = "cue '$($_.current)' lvl $($_.level)" }
  $active
}

# GOTCHA: writes don't fail after SSH hangs up, so this polled forever and left orphans. Watch the parent instead
$caller = Get-ParentId (Get-ParentId $PID)
$last = @{}
while (Get-Process -Id $caller -ErrorAction SilentlyContinue) {
  $now = Read-Active
  $time = Get-Date -Format 'HH:mm:ss.f'
  Say ''
  foreach ($name in $now.Keys) {
    if (!$last.ContainsKey($name)) { Say "$time ON   $name | $($now[$name])"; continue }
    if ($last[$name] -ne $now[$name]) { Say "$time CHG  $name | $($now[$name])" }
  }
  $last.Keys | ? { !$now.ContainsKey($_) } | % { Say "$time OFF  $_" }
  $last = $now
  [Console]::Out.Flush()
  Start-Sleep -Milliseconds 250
}
