function Read-Rows($db, $sql) {
  $cmd = $db.CreateCommand()
  $cmd.CommandText = $sql
  $reader = $cmd.ExecuteReader()
  while ($reader.Read()) {
    $row = [ordered]@{}
    for ($i = 0; $i -lt $reader.FieldCount; $i++) {
      $row[$reader.GetName($i)] = if ($reader.IsDBNull($i)) { $null } else { $reader.GetValue($i) }
    }
    [pscustomobject]$row
  }
  $reader.Close()
}

# SELECTs only, with NOLOCK so we never hold Onyx up mid-show
function Read-Show {
  # The pipe gets a new name every time LocalDB starts, so pull it off the running process
  $server = Get-CimInstance Win32_Process -Filter "Name='sqlservr.exe'" | ? { $_.CommandLine -match 'ObsidianCS_Onyx' } | Select-Object -First 1
  if ($server.CommandLine -notmatch '-s(LOCALDB#\w+)') { throw "Can't find the show's database, is Onyx running?" }
  $db = New-Object System.Data.SqlClient.SqlConnection "Server=np:\\.\pipe\$($Matches[1])\tsql\query;Database=ShowData;Integrated Security=true;ApplicationIntent=ReadOnly;Connect Timeout=10"
  $db.Open()
  try {
    [pscustomobject][ordered]@{
      taken = Get-Date -Format s
      show = (Read-Rows $db "SELECT COALESCE(textValue, CONVERT(nvarchar(80), value)) AS name FROM Settings WITH (NOLOCK) WHERE path = 'Show' AND name = 'name'").name
      MatrixV2 = @(Read-Rows $db "SELECT MatrixPage, MatrixPosX, MatrixPosY, MatrixCueListId, OverRideCueList, FunctionAssignments FROM MatrixV2 WITH (NOLOCK) ORDER BY MatrixPage, MatrixPosX")
      CueListsV3 = @(Read-Rows $db "SELECT CueListId, VisCueListId, CueListName FROM CueListsV3 WITH (NOLOCK) ORDER BY CueListId")
      CueValuesV3 = @(Read-Rows $db "SELECT CueListId, Row, CueId, CueName, CONVERT(nvarchar(max), MacroData) AS MacroData FROM CueValuesV3 WITH (NOLOCK) ORDER BY CueListId, Row")
    }
  } finally { $db.Close() }
}
