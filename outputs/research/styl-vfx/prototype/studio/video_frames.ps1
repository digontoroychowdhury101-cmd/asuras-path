param([string]$Video, [string]$OutDir, [double[]]$Seconds = @(0.5, 2.0, 3.5, 5.0, 6.3))
# Saves still frames from a local video with Windows' own media API (no downloads), for a privacy check before review.
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-WinRt($operation, [Type]$type) {
    $task = $asTask.MakeGenericMethod($type).Invoke($null, @($operation))
    [void]$task.Wait(-1)
    $task.Result
}
[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.MediaClip, Windows.Media.Editing, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.MediaComposition, Windows.Media.Editing, ContentType = WindowsRuntime]
[void][Windows.Graphics.Imaging.ImageStream, Windows.Graphics, ContentType = WindowsRuntime]
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$file = Wait-WinRt ([Windows.Storage.StorageFile]::GetFileFromPathAsync($Video)) ([Windows.Storage.StorageFile])
$clip = Wait-WinRt ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
$composition = New-Object Windows.Media.Editing.MediaComposition
# PowerShell 5.1 sees the WinRT vector as a bare COM object, so call ICollection<MediaClip>.Add through reflection.
[void][System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod('Add').Invoke($composition.Clips, @($clip))
"clips: " + [System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetProperty('Count').GetValue($composition.Clips) + ", duration " + $composition.Duration
foreach ($s in $Seconds) {
    $op = $composition.GetThumbnailAsync([TimeSpan]::FromSeconds($s), 0, 0, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)
    $image = Wait-WinRt $op ([Windows.Graphics.Imaging.ImageStream])
    $source = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($image)
    $target = Join-Path $OutDir ("frame_{0:00.0}s.jpg" -f $s)
    $out = [System.IO.File]::Create($target)
    $source.CopyTo($out); $out.Close(); $source.Close()
    "saved $target"
}
