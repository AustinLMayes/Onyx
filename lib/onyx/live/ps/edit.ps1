$ProgressPreference='SilentlyContinue'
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
function Remove-Button($page, $x) { [OnyxCom]::Command("<CUELIST><DELETE cuelistSet='///' cuelistId='$page.$x'/></CUELIST>"); Start-Sleep -Milliseconds 300 }
function Add-Button($page, $x, $visible) { [OnyxCom]::Command("<CUELIST><COPY cuelistSet='//' cuelistId='$visible' target_cuelistSet='///' target_cuelistId='$page.$x'/></CUELIST>"); Start-Sleep -Milliseconds 300 }
function Set-Macro($id, $row, $lines) { [OnyxCom]::CueUpdate("<CueListDelayUpdate>`r`n<Update Command = `"MacroDataChange`" CueListId = `"$id`" Cuerow = `"$row`" Cuevalue = `"$($lines -join "`n")`"/>`r`n</CueListDelayUpdate>") }
