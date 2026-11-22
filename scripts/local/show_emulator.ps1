# Bring the Android emulator window back on screen. Use when the phone is running (adb devices lists
# emulator-5554) but you cannot see its window: the emulator remembers its last position, and after a
# monitor or display change that position can be off-screen (seen on 2026-11-22/23).
# Run:  powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\local\show_emulator.ps1
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices; using System.Collections.Generic;
public class FmwWinFix {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public static List<string> Fix(string needle, int x, int y) {
    var res = new List<string>();
    EnumWindows((h, l) => {
      var t = new StringBuilder(256); GetWindowText(h, t, 256);
      if (t.ToString().StartsWith(needle)) {
        ShowWindow(h, 9);                                                    // SW_RESTORE
        SetWindowPos(h, new IntPtr(-1), x, y, 0, 0, 0x0001 | 0x0040);        // topmost, keep size, show
        SetWindowPos(h, new IntPtr(-2), x, y, 0, 0, 0x0001 | 0x0040);        // back to normal z-order
        SetForegroundWindow(h);
        RECT r; GetWindowRect(h, out r);
        res.Add(String.Format("moved [{0}] to ({1},{2})-({3},{4})", t, r.L, r.T, r.R, r.B));
      }
      return true;
    }, IntPtr.Zero);
    return res;
  }
}
"@
$moved = [FmwWinFix]::Fix("Android Emulator", 700, 10)
if ($moved.Count -eq 0) { "No emulator window found. Is it running? Check: adb devices (or start it: emulator -avd Pixel_8 -no-snapshot-load)." } else { $moved }
