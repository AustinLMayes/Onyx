Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

// Onyx's own interface, so the GUID is Onyx's too. Execute takes the CUELIST XML the console's DELETE and COPY buttons send
[ComImport, Guid("ACA85FA2-36DD-4505-94F2-E1FDCF437409"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
public interface IExternalCommand {
  [DispId(1)]
  void Execute([MarshalAs(UnmanagedType.BStr)] string command, [MarshalAs(UnmanagedType.BStr)] string commandId);
}

public static class OnyxButton {
  // Windows' call for getting a COM object. LocalServer (4) means attach to the one in Onyx's running process, not load one in here
  [DllImport("ole32.dll")]
  static extern int CoCreateInstance(ref Guid clsid, IntPtr outer, uint context, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object instance);
  const uint LocalServer = 4;

  // Sends one CUELIST command to Onyx's CommandFilter class
  public static void Command(string xml) {
    Guid clsid = new Guid("B7A0CA2D-A452-4FCB-91E4-203740665614");
    Guid iid = typeof(IExternalCommand).GUID;
    object onyx;
    Marshal.ThrowExceptionForHR(CoCreateInstance(ref clsid, IntPtr.Zero, LocalServer, ref iid, out onyx));
    ((IExternalCommand)onyx).Execute(xml, null);
  }
}
'@

# In these commands /// means a button on a page and // means the cuelist itself. DELETE with // would delete the cuelist.
function Remove-Button($page, $x) {
  [OnyxButton]::Command("<CUELIST><DELETE cuelistSet='///' cuelistId='$page.$x'/></CUELIST>")
  Start-Sleep -Milliseconds 300
}

function Add-Button($page, $x, $visible) {
  [OnyxButton]::Command("<CUELIST><COPY cuelistSet='//' cuelistId='$visible' target_cuelistSet='///' target_cuelistId='$page.$x'/></CUELIST>")
  Start-Sleep -Milliseconds 300
}
