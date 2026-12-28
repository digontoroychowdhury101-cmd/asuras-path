<#
.SYNOPSIS
    Syncs the Asura's Path repository into its Obsidian vault and watches for
    any added, edited, renamed, or deleted files in real time.

.EXAMPLE
    .\tools\sync_obsidian.ps1          # Initial full sync + live auto-sync watcher
    .\tools\sync_obsidian.ps1 -Once    # Single full sync and exit
#>
[CmdletBinding()]
param(
    [switch]$Once,
    [switch]$Quiet,
    [string]$Vault = ""
)

$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if ([string]::IsNullOrWhiteSpace($Vault)) {
    $VaultPath = Join-Path $RepoRoot "AsurasPath"
} else {
    $VaultPath = [System.IO.Path]::GetFullPath($Vault)
}

$SyncScript = Join-Path $PSScriptRoot "obsidian_sync.py"
$PythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $PythonCmd) {
    $PythonCmd = Get-Command py -ErrorAction SilentlyContinue
}
if (-not $PythonCmd) {
    throw "Python 3 was not found on PATH. Install Python 3 or add it to PATH."
}
$PythonExe = $PythonCmd.Source

function Invoke-SyncArgs {
    param([string[]]$ExtraArgs)
    $allArgs = @($SyncScript, "--vault", $VaultPath) + $ExtraArgs
    if ($Quiet) {
        $allArgs += "--quiet"
    }
    & $PythonExe @allArgs
}

# Collect the chats' lessons and the speed table first, so that the copy below takes them along. Never stops the sync.
$Lessons = Join-Path $RepoRoot "work\orch_v\lessons.py"
if (Test-Path -LiteralPath $Lessons) { try { $env:PYTHONUTF8 = "1"; & $PythonExe $Lessons | Out-Null } catch { } }

# Initial full sync so the vault is completely up to date on startup.
Invoke-SyncArgs @()

if ($Once) {
    exit $LASTEXITCODE
}

$VaultPrefix = $VaultPath.TrimEnd("\") + "\"
$IgnoredPattern = '\\(\.git|work|places|node_modules|__pycache__|\.scratch|captures|meshy_output|output|assets\\source|assets\\build)\\'

function Test-ShouldIgnorePath {
    param([string]$FullPath)
    if ([string]::IsNullOrWhiteSpace($FullPath)) { return $true }
    if ($FullPath.StartsWith($VaultPrefix, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    if ($FullPath -ieq $VaultPath) { return $true }
    if ($FullPath -match $IgnoredPattern) { return $true }
    return $false
}

$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = $RepoRoot
$watcher.Filter = "*.*"
$watcher.IncludeSubdirectories = $true
$watcher.NotifyFilter = [System.IO.NotifyFilters]::FileName `
    -bor [System.IO.NotifyFilters]::DirectoryName `
    -bor [System.IO.NotifyFilters]::LastWrite `
    -bor [System.IO.NotifyFilters]::Size
$watcher.InternalBufferSize = 65536
$watcher.EnableRaisingEvents = $true

$eventQueue = [System.Collections.Concurrent.ConcurrentQueue[hashtable]]::new()

$onChange = Register-ObjectEvent -InputObject $watcher -EventName Changed -Action {
    $Event.MessageData.Enqueue(@{ Kind = "sync"; Path = $Event.SourceEventArgs.FullPath })
} -MessageData $eventQueue

$onCreate = Register-ObjectEvent -InputObject $watcher -EventName Created -Action {
    $Event.MessageData.Enqueue(@{ Kind = "sync"; Path = $Event.SourceEventArgs.FullPath })
} -MessageData $eventQueue

$onDelete = Register-ObjectEvent -InputObject $watcher -EventName Deleted -Action {
    $Event.MessageData.Enqueue(@{ Kind = "delete"; Path = $Event.SourceEventArgs.FullPath })
} -MessageData $eventQueue

$onRename = Register-ObjectEvent -InputObject $watcher -EventName Renamed -Action {
    $Event.MessageData.Enqueue(@{ Kind = "delete"; Path = $Event.SourceEventArgs.OldFullPath })
    $Event.MessageData.Enqueue(@{ Kind = "sync"; Path = $Event.SourceEventArgs.FullPath })
} -MessageData $eventQueue

if (-not $Quiet) {
    Write-Host "[obsidian-sync] Watching $RepoRoot -> $VaultPath (press Ctrl+C to stop)..." -ForegroundColor Cyan
}

try {
    while ($true) {
        Start-Sleep -Milliseconds 350

        $batch = @{}
        $item = $null
        while ($eventQueue.TryDequeue([ref]$item)) {
            $p = $item.Path
            if (-not (Test-ShouldIgnorePath $p)) {
                # Later event for the same path wins (e.g. create then write, or write then delete).
                $batch[$p] = $item.Kind
            }
        }

        if ($batch.Count -eq 0) {
            continue
        }

        foreach ($entry in $batch.GetEnumerator()) {
            $targetPath = $entry.Key
            $kind = $entry.Value
            if ($kind -eq "delete") {
                Invoke-SyncArgs @("--delete", $targetPath)
            } elseif (Test-Path -LiteralPath $targetPath -PathType Container) {
                # New directory added (possibly with files copied into it): run incremental full sync.
                Invoke-SyncArgs @()
            } elseif (Test-Path -LiteralPath $targetPath -PathType Leaf) {
                Invoke-SyncArgs @("--path", $targetPath)
            }
        }
    }
} finally {
    $watcher.EnableRaisingEvents = $false
    foreach ($sub in @($onChange, $onCreate, $onDelete, $onRename)) {
        if ($sub) {
            Unregister-Event -SubscriptionId $sub.Id -ErrorAction SilentlyContinue
            Remove-Job -Id $sub.Id -Force -ErrorAction SilentlyContinue
        }
    }
    $watcher.Dispose()
    if (-not $Quiet) {
        Write-Host "[obsidian-sync] Watcher stopped." -ForegroundColor Yellow
    }
}
