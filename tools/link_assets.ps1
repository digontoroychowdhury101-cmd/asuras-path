# Junction the shared checkout's gitignored asset folders (and work/bin) into a clean verify worktree.
# Guarded per the 8 Dec junction trap: distinct variable names (PowerShell ignores case), every link must sit
# inside the worktree, every target must be rooted, and a target's child count must not change.
param([Parameter(Mandatory)][string]$RootDir, [Parameter(Mandatory)][string]$WorktreeDir)
$ErrorActionPreference = 'Stop'
$RootFull = (Resolve-Path -LiteralPath $RootDir).Path.TrimEnd('\')
$WtFull = (Resolve-Path -LiteralPath $WorktreeDir).Path.TrimEnd('\')
if (-not $WtFull.StartsWith($RootFull + '\work\')) { throw "worktree must be under $RootFull\work: $WtFull" }
$ignoredDirs = @(git -C $RootFull status --ignored --porcelain -- assets | Where-Object { $_ -like '!! *' -and $_.EndsWith('/') } |
    ForEach-Object { $_.Substring(3).TrimEnd('/') })
$ignoredDirs += 'work/bin'
$made = 0
foreach ($relEntry in $ignoredDirs) {
    $targetPath = [System.IO.Path]::GetFullPath((Join-Path $RootFull $relEntry))
    $linkPath = [System.IO.Path]::GetFullPath((Join-Path $WtFull $relEntry))
    if (-not [System.IO.Path]::IsPathRooted($targetPath)) { throw "target not rooted: $targetPath" }
    if (-not $targetPath.StartsWith($RootFull + '\')) { throw "target outside the checkout: $targetPath" }
    if ($targetPath.StartsWith($WtFull + '\')) { throw "target inside the worktree: $targetPath" }
    if (-not $linkPath.StartsWith($WtFull + '\')) { throw "link outside the worktree: $linkPath" }
    if (-not (Test-Path -LiteralPath $targetPath -PathType Container)) { continue }
    if (Test-Path -LiteralPath $linkPath) { Write-Output "exists, skipped: $relEntry"; continue }
    $parentDir = Split-Path -Parent $linkPath
    if (-not (Test-Path -LiteralPath $parentDir)) { New-Item -ItemType Directory -Path $parentDir | Out-Null }
    $countBefore = @(Get-ChildItem -LiteralPath $targetPath -Force).Count
    New-Item -ItemType Junction -Path $linkPath -Target $targetPath | Out-Null
    $countAfter = @(Get-ChildItem -LiteralPath $targetPath -Force).Count
    if ($countBefore -ne $countAfter) { throw "target child count changed ($countBefore to $countAfter): $targetPath" }
    $made++
}
Write-Output "junctions made: $made"
