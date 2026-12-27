# peak.ps1 (dev only): the mean of the peaks of a process's sound over some time, from Windows' own meter (0 to 1; -1: no sound opened)
param([int]$Id, [int]$Ms = 3000)
$code = @'
using System;
using System.Runtime.InteropServices;
using System.Collections.Generic;
namespace BotPeak {
  [Guid("BCDE0395-E52F-467C-8E3D-C4579291692E"), ComImport] class MMDeviceEnumeratorCom { }
  [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDeviceEnumerator { int NotImpl1(); [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice ppDevice); }
  [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDevice { [PreserveSig] int Activate(ref Guid iid, int dwClsCtx, IntPtr pActivationParams, [MarshalAs(UnmanagedType.IUnknown)] out object ppInterface); }
  [Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IAudioSessionManager2 { int NotImpl1(); int NotImpl2(); [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator SessionEnum); }
  [Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IAudioSessionEnumerator { [PreserveSig] int GetCount(out int SessionCount); [PreserveSig] int GetSession(int SessionCount, out IAudioSessionControl2 Session); }
  [Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IAudioSessionControl2 {
    int NotImpl0(); int NotImpl1(); int NotImpl2(); int NotImpl3(); int NotImpl4(); int NotImpl5(); int NotImpl6(); int NotImpl7(); int NotImpl8();
    int NotImpl9(); int NotImpl10(); [PreserveSig] int GetProcessId(out uint pRetVal); }
  [Guid("87CE5498-68D6-44E5-9215-6DA47EF883D8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface ISimpleAudioVolume { int NotImpl1(); int NotImpl2(); [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool bMute, ref Guid EventContext); }
  [Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IAudioMeterInformation { [PreserveSig] int GetPeakValue(out float peak); }
  public static class Mixer {
    public static float Peak(int pid, int ms) {
      var en = (IMMDeviceEnumerator)(new MMDeviceEnumeratorCom()); IMMDevice dev; en.GetDefaultAudioEndpoint(0, 1, out dev);
      Guid iid = typeof(IAudioSessionManager2).GUID; object o; dev.Activate(ref iid, 23, IntPtr.Zero, out o);
      IAudioSessionEnumerator ss; ((IAudioSessionManager2)o).GetSessionEnumerator(out ss); int n; ss.GetCount(out n);
      var mine = new List<IAudioMeterInformation>();
      for (int i = 0; i < n; i++) { IAudioSessionControl2 s; ss.GetSession(i, out s); uint p; s.GetProcessId(out p); if (p == pid) mine.Add((IAudioMeterInformation)s); }
      float top = mine.Count == 0 ? -1 : 0; double sum = 0; int k = 0; var end = DateTime.UtcNow.AddMilliseconds(ms);
      while (DateTime.UtcNow < end) { foreach (var m in mine) { float v; m.GetPeakValue(out v); if (v > top) top = v; sum += v; k++; } System.Threading.Thread.Sleep(10); }
      return k == 0 ? -1 : (float)(sum / k);
    }
    public static int SetMuteForPids(int[] pids, bool mute) {
      var want = new HashSet<int>(pids);
      var en = (IMMDeviceEnumerator)(new MMDeviceEnumeratorCom());
      IMMDevice dev; en.GetDefaultAudioEndpoint(0, 1, out dev);
      Guid iid = typeof(IAudioSessionManager2).GUID; object o;
      dev.Activate(ref iid, 23, IntPtr.Zero, out o);
      var mgr = (IAudioSessionManager2)o;
      IAudioSessionEnumerator sessions; mgr.GetSessionEnumerator(out sessions);
      int n; sessions.GetCount(out n); int done = 0;
      for (int i = 0; i < n; i++) {
        IAudioSessionControl2 s; sessions.GetSession(i, out s);
        uint pid; s.GetProcessId(out pid);
        if (want.Contains((int)pid)) { Guid g = Guid.Empty; ((ISimpleAudioVolume)s).SetMute(mute, ref g); done++; }
      }
      return done;
    }
  }
}
'@
Add-Type -TypeDefinition $code -Language CSharp
[BotPeak.Mixer]::Peak($Id, $Ms).ToString([Globalization.CultureInfo]::InvariantCulture)
