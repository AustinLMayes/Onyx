# There's no API for editing a show, so we go through the same COM calls Onyx's own windows use
# The GUIDs are reverse engineered from 4.32. An update could change them, see church-onyx-lighting if this breaks after one
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

// What the cue editor calls when you change a macro
[ComImport, Guid("10905774-72A5-4105-8FC4-B936D272A6F1"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IUICueListEvent {
  [DispId(1)]
  void CueListRefresh([MarshalAs(UnmanagedType.BStr)] ref string reason, [MarshalAs(UnmanagedType.BStr)] ref string source, [MarshalAs(UnmanagedType.BStr)] ref string hints);
}

public static class OnyxCue {
  // LocalServer attaches to the running Onyx instead of spinning up a second one
  [DllImport("ole32.dll")]
  static extern int CoCreateInstance(ref Guid clsid, IntPtr outer, uint context, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object instance);
  const uint LocalServer = 4;

  // Copied from what the cue editor sends, we haven't tried anything else
  public static void Update(string xml) {
    Guid clsid = new Guid("89FACBBE-1644-4298-8EB2-8CEF2BEA0019");
    Guid iid = typeof(IUICueListEvent).GUID;
    object onyx;
    Marshal.ThrowExceptionForHR(CoCreateInstance(ref clsid, IntPtr.Zero, LocalServer, ref iid, out onyx));
    string reason = "DataUpdate";
    string source = "DELAYDATAUPDATE";
    ((IUICueListEvent)onyx).CueListRefresh(ref reason, ref source, ref xml);
  }
}
'@

# Replaces the whole macro, so pass every line, not just the changed ones
# GOTCHA: Onyx doesn't error on a bad command, so always read the show back after
function Set-Macro($id, $row, $lines) {
  $macro = $lines -join "`n"
  $update = "<Update Command = `"MacroDataChange`" CueListId = `"$id`" Cuerow = `"$row`" Cuevalue = `"$macro`"/>"
  [OnyxCue]::Update("<CueListDelayUpdate>`r`n$update`r`n</CueListDelayUpdate>")
}
