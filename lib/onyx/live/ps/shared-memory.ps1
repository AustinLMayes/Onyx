Add-Type -AssemblyName System.Core

function Read-Block($name, $size) {
  $file = [IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting($name, 'Read')
  $view = $file.CreateViewAccessor(0, $size, 'Read')
  $bytes = New-Object byte[] $size
  [void]$view.ReadArray(0, $bytes, 0, $size)
  $view.Dispose()
  $file.Dispose()
  ,$bytes
}

function Get-Text($bytes, $at) {
  $size = [Math]::Min($bytes[$at], 40)
  [Text.Encoding]::GetEncoding(28591).GetString($bytes, $at + 1, $size)
}

function Read-Cuelists {
  $index = Read-Block 'Global\Onyx.QLSharedIndexes.sharemem' 4004
  $count = [Math]::Min([BitConverter]::ToInt32($index, 0), 1000)
  for ($i = 0; $i -lt $count; $i++) {
    $id = [Math]::Abs([BitConverter]::ToInt32($index, 4 + 4 * $i)) - 1
    try { $b = Read-Block "Global\Onyx.QL$id" 200 } catch { continue }
    [pscustomobject][ordered]@{
      id = $id
      number = [BitConverter]::ToInt32($b, 48)
      name = Get-Text $b 1
      active = $b[0] -ne 0
      cues = [BitConverter]::ToInt32($b, 44)
      current = Get-Text $b 109
      next = Get-Text $b 156
      level = [int]$b[197]
    }
  }
}
