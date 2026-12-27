$ProgressPreference='SilentlyContinue'
$ErrorActionPreference='Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
Add-Type -AssemblyName System.Core
$R = [System.IO.MemoryMappedFiles.MemoryMappedFileRights]::Read
$A = [System.IO.MemoryMappedFiles.MemoryMappedFileAccess]::Read
function Block($name, $size) {
  $m = [System.IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting($name, $R)
  $v = $m.CreateViewAccessor(0, $size, $A)
  $b = New-Object byte[] $size; [void]$v.ReadArray(0, $b, 0, $size); $v.Dispose(); $m.Dispose(); ,$b
}
function Str($b, $o) { $n = [Math]::Min($b[$o], 40); [Text.Encoding]::GetEncoding(28591).GetString($b, $o+1, $n) }
function Cuelists {
  $idx = Block 'Global\Onyx.QLSharedIndexes.sharemem' 4004
  $count = [Math]::Min([BitConverter]::ToInt32($idx, 0), 1000)
  for ($i = 0; $i -lt $count; $i++) {
    $id = [Math]::Abs([BitConverter]::ToInt32($idx, 4+4*$i)) - 1
    try { $b = Block "Global\Onyx.QL$id" 200 } catch { continue }
    [pscustomobject][ordered]@{
      id = $id; number = [BitConverter]::ToInt32($b, 48); name = Str $b 1; active = $b[0] -ne 0
      cues = [BitConverter]::ToInt32($b, 44); current = Str $b 109; next = Str $b 156; level = [int]$b[197]
    }
  }
}
