function Say($s) { [Console]::Out.WriteLine($s) }
function Parent($id) { (Get-CimInstance Win32_Process -Filter "ProcessId=$id").ParentProcessId }
# Writing doesn't fail after the runner hangs up, so this would poll forever. The shell's parent is what goes away
$caller = Parent (Parent $PID)
$last = @{}
while (Get-Process -Id $caller -ErrorAction SilentlyContinue) {
  $now = @{}
  foreach ($q in @(Cuelists)) { if ($q.active) { $now["$($q.number) $($q.name)"] = "cue '$($q.current)' lvl $($q.level)" } }
  Say ''
  $t = (Get-Date).ToString('HH:mm:ss.f')
  foreach ($k in $now.Keys) { if (!$last.ContainsKey($k)) { Say "$t ON   $k | $($now[$k])" } elseif ($last[$k] -ne $now[$k]) { Say "$t CHG  $k | $($now[$k])" } }
  foreach ($k in $last.Keys) { if (!$now.ContainsKey($k)) { Say "$t OFF  $k" } }
  $last = $now
  [Console]::Out.Flush()
  Start-Sleep -Milliseconds 250
}
