$ProgressPreference='SilentlyContinue'

# How this talks to Onyx. Onyx has no public API for editing a show, but its own windows talk to each other over COM,
# Windows' way for one program to call another. Windows finds COM objects by ID (the GUIDs below), not by name.
# There are two pairs, each a class (which object) and an interface (what it can be asked to do):
#
#   B7A0CA2D... CommandFilter, through ACA85FA2... IExternalCommand
#     Takes the CUELIST commands the console's DELETE and COPY buttons send. Remove-Button and Add-Button use it
#   89FACBBE... the cue update class, through 10905774... IUICueListEvent
#     Its CueListRefresh takes the MacroDataChange update Onyx's cue editor sends. Set-Macro uses it
#
# These IDs came from reverse engineering Onyx 4.32, Obsidian doesn't document them. An Onyx update may change them.
# If this stops working after one, start with the church-onyx-lighting skill, "Editing the page while Onyx runs".
#
# LocalServer (4) means use the object inside Onyx's own running process, not start a new one in here.
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
[ComImport, Guid("ACA85FA2-36DD-4505-94F2-E1FDCF437409"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IExternalCommand { [DispId(1)] void Execute([MarshalAs(UnmanagedType.BStr)] string command, [MarshalAs(UnmanagedType.BStr)] string commandId); }
[ComImport, Guid("10905774-72A5-4105-8FC4-B936D272A6F1"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IUICueListEvent { [DispId(1)] void CueListRefresh([MarshalAs(UnmanagedType.BStr)] ref string reason, [MarshalAs(UnmanagedType.BStr)] ref string source, [MarshalAs(UnmanagedType.BStr)] ref string hints); }
public static class OnyxCom {
  [DllImport("ole32.dll")] static extern int CoCreateInstance(ref Guid clsid, IntPtr outer, uint context, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object instance);
  const uint LocalServer = 4;
  static object Attach(string clsid, Guid iid) { Guid c = new Guid(clsid); object o; Marshal.ThrowExceptionForHR(CoCreateInstance(ref c, IntPtr.Zero, LocalServer, ref iid, out o)); return o; }
  public static void Command(string xml) { ((IExternalCommand)Attach("B7A0CA2D-A452-4FCB-91E4-203740665614", typeof(IExternalCommand).GUID)).Execute(xml, null); }
  public static void CueUpdate(string xml) { string reason = "DataUpdate", source = "DELAYDATAUPDATE"; ((IUICueListEvent)Attach("89FACBBE-1644-4298-8EB2-8CEF2BEA0019", typeof(IUICueListEvent).GUID)).CueListRefresh(ref reason, ref source, ref xml); }
}
'@

# In these commands /// means a button on a page and // means the cuelist itself. DELETE with // would delete the cuelist.
function Remove-Button($page, $x) { [OnyxCom]::Command("<CUELIST><DELETE cuelistSet='///' cuelistId='$page.$x'/></CUELIST>"); Start-Sleep -Milliseconds 300 }
function Add-Button($page, $x, $visible) { [OnyxCom]::Command("<CUELIST><COPY cuelistSet='//' cuelistId='$visible' target_cuelistSet='///' target_cuelistId='$page.$x'/></CUELIST>"); Start-Sleep -Milliseconds 300 }

# Replaces a cue's whole macro, so $lines has to include the lines that aren't changing.
# Onyx gives no error for a command it doesn't understand, so read the show back after.
function Set-Macro($id, $row, $lines) { [OnyxCom]::CueUpdate("<CueListDelayUpdate>`r`n<Update Command = `"MacroDataChange`" CueListId = `"$id`" Cuerow = `"$row`" Cuevalue = `"$($lines -join "`n")`"/>`r`n</CueListDelayUpdate>") }
