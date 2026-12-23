# Remove only the junctions inside a clean verify worktree (cmd rmdir without /S removes the link, never the target),
# then confirm none are left. Run before `git worktree remove --force`.
param([Parameter(Mandatory)][string]$RootDir, [Parameter(Mandatory)][string]$WorktreeDir)
$ErrorActionPreference = 'Stop'
$RootFull = (Resolve-Path -LiteralPath $RootDir).Path.TrimEnd('\')
$WtFull = (Resolve-Path -LiteralPath $WorktreeDir).Path.TrimEnd('\')
if (-not $WtFull.StartsWith($RootFull + '\work\')) { throw "worktree must be under $RootFull\work: $WtFull" }
# Redirect dir's stderr inside cmd: in Windows PowerShell 5.1 a native command's stderr ("File Not Found" when no link
# is left) becomes a terminating NativeCommandError under ErrorActionPreference Stop (8 Dec 06:47).
function Get-JunctionList([string]$underDir) { @(cmd /c "dir /AL /S /B `"$underDir`" 2>nul" | Where-Object { $_ }) }
$linkList = Get-JunctionList $WtFull
$removed = 0
foreach ($linkItem in $linkList) {
    if (-not $linkItem.StartsWith($WtFull + '\')) { throw "link outside the worktree: $linkItem" }
    cmd /c rmdir "$linkItem"
    $removed++
}
$leftOver = Get-JunctionList $WtFull
Write-Output "junctions removed: $removed, left: $($leftOver.Count)"
if ($leftOver.Count -ne 0) { throw "junctions left in $WtFull" }
