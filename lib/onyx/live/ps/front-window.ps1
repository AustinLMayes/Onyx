Add-Type -Namespace Onyx -Name Window -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
'@

# Onyx fills the screen, so stay on top of it even if someone clicks back into it before answering
function Show-Window {
  $topmost = [IntPtr](-1)
  $keepSizeAndPosition = 3
  $window = [Onyx.Window]::GetConsoleWindow()
  [void][Onyx.Window]::SetWindowPos($window, $topmost, 0, 0, 0, 0, $keepSizeAndPosition)
  [void][Onyx.Window]::SetForegroundWindow($window)
}
Show-Window
