# mute_bots.ps1 (village-coop, dev only): mutes the Village bot copies' sound through the Windows volume mixer (each
# re8.exe process's own audio session), like Molded Together's RE7 bot suite. Both copies are bots here: copy A (the
# Steam install) and copy B (C:\RE8-coop-test). Game settings are not touched. Windows may remember an app's mute,
# so run with -Unmute before playing normally.
#   powershell -NoProfile -ExecutionPolicy Bypass -File mute_bots.ps1 [-Unmute]
param([switch]$Unmute, [string]$Only = '')
$code = @'
using System;
using System.Runtime.InteropServices;
using System.Collections.Generic;
namespace BotMute {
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
  public static class Mixer {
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
if (-not ([System.Management.Automation.PSTypeName]'BotMute.Mixer').Type) { Add-Type -TypeDefinition $code -Language CSharp }
$roots = @('c:\re8-coop-test2\', 'c:\re8-coop-test\', 'c:\re8-coop-test3\', 'c:\re8-coop-test4\', 'c:\re8-split-test\')   # 2026-11-28: copy A is C:\RE8-coop-test2 (the owner's game is never muted)
if ($Only -eq 'A') { $roots = @($roots[0]) } elseif ($Only -eq 'B') { $roots = @($roots[1]) } elseif ($Only -eq 'C') { $roots = @($roots[2]) } elseif ($Only -eq 'D') { $roots = @($roots[3]) }
$pids = @(Get-CimInstance Win32_Process -Filter "Name='re8.exe'" | Where-Object { $p = $_.ExecutablePath; $p -and ($roots | Where-Object { $p.ToLower().StartsWith($_) }) } | ForEach-Object { [int]$_.ProcessId })
if ($pids.Count -eq 0) { Write-Output "no Village copies running"; exit 0 }
$n = [BotMute.Mixer]::SetMuteForPids($pids, -not $Unmute)
Write-Output ("Village copies {0}: {1} audio session(s) of {2} process(es)" -f ($(if ($Unmute) { 'unmuted' } else { 'muted' }), $n, $pids.Count))