# How this talks to Onyx. Onyx has no public API for editing a show, but its own windows talk to each other over COM,
# Windows' way for one program to call another. Windows finds COM objects by ID (the GUIDs below), not by name:
# one for the class (which object) and one for the interface (what it can be asked to do).
#
# These IDs came from reverse engineering Onyx 4.32, Obsidian doesn't document them. An Onyx update may change them.
# If this stops working after one, start with the church-onyx-lighting skill, "Editing the page while Onyx runs".
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

// Onyx's own interface, so the GUID is Onyx's too. CueListRefresh takes the MacroDataChange update its cue editor sends
[ComImport, Guid("10905774-72A5-4105-8FC4-B936D272A6F1"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IUICueListEvent {
  [DispId(1)]
  void CueListRefresh([MarshalAs(UnmanagedType.BStr)] ref string reason, [MarshalAs(UnmanagedType.BStr)] ref string source, [MarshalAs(UnmanagedType.BStr)] ref string hints);
}

public static class OnyxCue {
  // Windows' call for getting a COM object. LocalServer (4) means attach to the one in Onyx's running process, not load one in here
  [DllImport("ole32.dll")]
  static extern int CoCreateInstance(ref Guid clsid, IntPtr outer, uint context, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object instance);
  const uint LocalServer = 4;

  // Sends a cue's new macro to Onyx's cue update class. The cue editor labels its own updates with this reason and source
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

# Replaces a cue's whole macro, so $lines has to include the lines that aren't changing.
# Onyx gives no error for a command it doesn't understand, so read the show back after.
function Set-Macro($id, $row, $lines) {
  $macro = $lines -join "`n"
  $update = "<Update Command = `"MacroDataChange`" CueListId = `"$id`" Cuerow = `"$row`" Cuevalue = `"$macro`"/>"
  [OnyxCue]::Update("<CueListDelayUpdate>`r`n$update`r`n</CueListDelayUpdate>")
}
