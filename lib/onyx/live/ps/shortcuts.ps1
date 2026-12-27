Add-Type -Namespace Onyx -Name Hotkey -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);
[DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr window, int id);
'@

$shell = New-Object -ComObject WScript.Shell
$desktop = [Environment]::GetFolderPath('Desktop')
$startMenu = [Environment]::GetFolderPath('Programs')

function Test-HotkeyTaken($key) {
  $ctrlAlt = 3
  $free = [Onyx.Hotkey]::RegisterHotKey([IntPtr]::Zero, 1, $ctrlAlt, [uint32][char]$key)
  if ($free) { [void][Onyx.Hotkey]::UnregisterHotKey([IntPtr]::Zero, 1) }
  !$free
}

function Wait-Hotkey($key, $taken, $problem) {
  for ($try = 1; $try -le 40; $try++) {
    if ((Test-HotkeyTaken $key) -eq $taken) { return }
    Start-Sleep -Milliseconds 250
  }
  throw "Ctrl+Alt+$key $problem"
}

function Save-Shortcut($path, $command, $icon, $hotkey) {
  $command, $icon | ? { !(Test-Path $_) } | % { throw "$_ is missing" }
  $link = $shell.CreateShortcut($path)
  $link.TargetPath = "$env:SystemRoot\System32\cmd.exe"
  $link.Arguments = "/c `"$command`""
  $link.IconLocation = "$icon,0"
  $link.Hotkey = $hotkey
  $link.Save()
  $saved = $shell.CreateShortcut($path)
  $path
  "  $($saved.TargetPath) $($saved.Arguments)"
  "  icon $($saved.IconLocation)"
  if ($hotkey) { "  hotkey $($saved.Hotkey)" }
}

# Explorer only picks a hotkey up from a new file. If it hasn't let go of the old one yet, the new one looks fine and does nothing
# The Start menu one goes without, two shortcuts can't share a hotkey
function Set-Shortcut($name, $icon, $key) {
  $path = "$desktop\$name.lnk"
  $files = "$desktop\$name.cmd", "$desktop\$icon"
  Save-Shortcut "$startMenu\$name.lnk" @files ''
  if (!(Test-Path $path) -or !(Test-HotkeyTaken $key)) {
    Remove-Item $path -ErrorAction Ignore
    Wait-Hotkey $key $false 'is taken by something else'
  }
  Save-Shortcut $path @files "Ctrl+Alt+$key"
  Wait-Hotkey $key $true "didn't get picked up"
}
