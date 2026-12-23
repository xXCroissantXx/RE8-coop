# memlog.ps1 (dev only): every 2 s, Windows' memory limit and what is left of it, free RAM, graphics memory used; ends with the STOP file
param([string]$Out, [string]$Stop, [int]$Max = 900)
$t0 = Get-Date
while (-not (Test-Path $Stop) -and ((Get-Date) - $t0).TotalSeconds -lt $Max) {
  $o = Get-CimInstance Win32_OperatingSystem
  $g = Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory -ErrorAction SilentlyContinue | Sort-Object DedicatedUsage -Descending | Select-Object -First 1
  '{0:HH:mm:ss} limit {1:N1} free {2:N1} ram {3:N1} gpu {4:N1} shared {5:N1} games {6}' -f (Get-Date), ($o.TotalVirtualMemorySize/1MB), ($o.FreeVirtualMemory/1MB), ($o.FreePhysicalMemory/1MB), ($g.DedicatedUsage/1GB), ($g.SharedUsage/1GB), @(Get-Process re8 -ErrorAction SilentlyContinue).Count | Out-File $Out -Append -Encoding ascii
  Start-Sleep -Milliseconds 1500
}
