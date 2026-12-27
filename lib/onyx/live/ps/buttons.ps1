Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

// Onyx's own interface, reverse engineered - not documented anywhere
[ComImport, Guid("ACA85FA2-36DD-4505-94F2-E1FDCF437409"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IExternalCommand {
  [DispId(1)]
  void Execute([MarshalAs(UnmanagedType.BStr)] string command, [MarshalAs(UnmanagedType.BStr)] string commandId);
}

public static class OnyxButton {
  // LocalServer attaches to the running Onyx instead of spinning up a second one
  [DllImport("ole32.dll")]
  static extern int CoCreateInstance(ref Guid clsid, IntPtr outer, uint context, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object instance);
  const uint LocalServer = 4;

  public static void Command(string xml) {
    Guid clsid = new Guid("B7A0CA2D-A452-4FCB-91E4-203740665614");
    Guid iid = typeof(IExternalCommand).GUID;
    object onyx;
    Marshal.ThrowExceptionForHR(CoCreateInstance(ref clsid, IntPtr.Zero, LocalServer, ref iid, out onyx));
    ((IExternalCommand)onyx).Execute(xml, null);
  }
}
'@

# GOTCHA: /// is a button on a page, // is the cuelist itself. DELETE with // deletes the whole cuelist
function Remove-Button($page, $x) {
  [OnyxButton]::Command("<CUELIST><DELETE cuelistSet='///' cuelistId='$page.$x'/></CUELIST>")
  Start-Sleep -Milliseconds 300
}

function Add-Button($page, $x, $visible) {
  [OnyxButton]::Command("<CUELIST><COPY cuelistSet='//' cuelistId='$visible' target_cuelistSet='///' target_cuelistId='$page.$x'/></CUELIST>")
  Start-Sleep -Milliseconds 300
}
