param(
	[Parameter(Mandatory = $true)][string]$Out,
	[int]$Seconds = 1500,
	[int]$StudioPid = 0
)
# Logs OS memory and paging once a second, beside a Studio capture. On this 15.1 GB PC a Studio stall can be the OS
# paging Studio back in rather than the game, so frame spikes need lining up against hard page faults. See
# outputs/perf/2026-12/BASELINE.md, "Reading Studio frame times on this PC". The work/STUDIO_QUEUE.md rule asks for this
# log next to every two-player result.
#
# Run it in the background for the length of the capture:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/qa/os_sampler.ps1 -Out work/<run>/paging.csv -Seconds 1500
# StudioPid is the Studio process to follow. 0 picks the RobloxStudioBeta process with the most private memory at start;
# give the test server's PID for a two-player run.
#
# CSV columns: unixMs, availMB, pagesInPerSec (hard faults read from disk), faultsPerSec, committedGB, studioWSMB
# (resident), studioPrivMB (committed to Studio) and studioCpuS (Studio CPU seconds so far).
$counters = "\Memory\Available MBytes", "\Memory\Pages Input/sec", "\Memory\Page Faults/sec", "\Memory\Committed Bytes"
if ($StudioPid -eq 0) {
	$top = Get-Process -Name RobloxStudioBeta -ErrorAction SilentlyContinue | Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 1
	if ($top) { $StudioPid = $top.Id }
}
Write-Output "os_sampler: following Studio PID $StudioPid for $Seconds s into $Out"
"unixMs,availMB,pagesInPerSec,faultsPerSec,committedGB,studioWSMB,studioPrivMB,studioCpuS" | Out-File -FilePath $Out -Encoding ascii
$end = (Get-Date).AddSeconds($Seconds)
while ((Get-Date) -lt $end) {
	try {
		$s = Get-Counter -Counter $counters -ErrorAction Stop
		$v = @{}
		foreach ($c in $s.CounterSamples) { $v[$c.Path.Split('\')[-1]] = $c.CookedValue }
		$p = Get-Process -Id $StudioPid -ErrorAction SilentlyContinue
		$ms = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
		$ws = if ($p) { $p.WorkingSet64 / 1MB } else { 0 }
		$priv = if ($p) { $p.PrivateMemorySize64 / 1MB } else { 0 }
		$cpu = if ($p) { $p.CPU } else { 0 }
		$line = "{0},{1:F0},{2:F0},{3:F0},{4:F1},{5:F0},{6:F0},{7:F1}" -f $ms, $v["available mbytes"], $v["pages input/sec"], $v["page faults/sec"], ($v["committed bytes"] / 1GB), $ws, $priv, $cpu
		$line | Out-File -FilePath $Out -Append -Encoding ascii
	} catch {
		"# error $_" | Out-File -FilePath $Out -Append -Encoding ascii
		Start-Sleep -Seconds 1
	}
}
