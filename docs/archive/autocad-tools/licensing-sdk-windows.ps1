param(
    [string]$Acad = (Join-Path $env:ProgramFiles 'Autodesk\AutoCAD 2027\acad.exe')
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Acad -PathType Leaf)) {
    throw 'AutoCAD 2027 was not found. Supply the path to acad.exe with -Acad.'
}
if (Get-Process -Name acad -ErrorAction SilentlyContinue) {
    throw 'Close the existing AutoCAD session and run this command again.'
}

$previous = [Environment]::GetEnvironmentVariable('ADLSDK_LOG_LEVEL', 'Process')
try {
    $env:ADLSDK_LOG_LEVEL = 'T'
    $start = [DateTimeOffset]::UtcNow
    Start-Process -FilePath $Acad -WorkingDirectory (Split-Path -LiteralPath $Acad)
}
finally {
    [Environment]::SetEnvironmentVariable('ADLSDK_LOG_LEVEL', $previous, 'Process')
}

Write-Host 'Open a blank drawing and leave AutoCAD open for the five-minute control.'
Start-Sleep -Seconds 300
$end = [DateTimeOffset]::UtcNow
$acadOpen = [bool](Get-Process -Name acad -ErrorAction SilentlyContinue)
$service = Get-Service -Name AdskLicensingService -ErrorAction SilentlyContinue
$lost = Read-Host 'Did Connection Lost appear during the test? Enter yes or no'
while ($lost -notmatch '^(yes|no)$') {
    $lost = Read-Host 'Enter yes or no'
}
$null = Read-Host 'Close AutoCAD now, then press Enter to read the SDK logs'

$folders = @(
    (Join-Path $env:LOCALAPPDATA 'Autodesk\Logs')
    (Join-Path $env:ProgramData 'Autodesk\Adlm')
)
$logs = @(foreach ($folder in $folders) {
    if (Test-Path -LiteralPath $folder -PathType Container) {
        Get-ChildItem -LiteralPath $folder -File -Filter 'AdlSdk*.log' |
            Where-Object { $_.LastWriteTimeUtc -ge $start.UtcDateTime }
    }
})

$stamp = '(?:(?<day>\d{4}-\d\d-\d\d)[T ])?(?<clock>\d\d:\d\d:\d\d(?:[.,]\d+)?)(?<zone>Z|[+-]\d\d:?\d\d)?'
$days = @($start.UtcDateTime, $end.UtcDateTime, $start.LocalDateTime, $end.LocalDateTime) |
    ForEach-Object { $_.ToString('yyyy-MM-dd') } | Sort-Object -Unique
$culture = [Globalization.CultureInfo]::InvariantCulture
$styles = @([Globalization.DateTimeStyles]::AssumeLocal, [Globalization.DateTimeStyles]::AssumeUniversal)

function Get-InRunOffset($fields) {
    $candidates = if ($fields.day) { @($fields.day) } else { $days }
    foreach ($day in $candidates) {
        $text = '{0}T{1}{2}' -f $day, $fields.clock.Replace(',', '.'), $fields.zone
        foreach ($style in $styles) {
            $value = [DateTimeOffset]::MinValue
            if ([DateTimeOffset]::TryParse($text, $culture, $style, [ref]$value) -and
                $start -le $value -and $value -le $end) {
                return ($value - $start).TotalSeconds
            }
        }
    }
}

$serviceState = if ($null -ne $service) { $service.Status } else { 'Unavailable' }
'sdk_windows duration_s={0:F2} connection_lost={1} acad_open_at_cutoff={2} service_at_cutoff={3} files={4}' -f (
    ($end - $start).TotalSeconds), $lost.ToLowerInvariant(), $acadOpen, $serviceState, $logs.Count

for ($i = 0; $i -lt $logs.Count; ++$i) {
    $timestamps = 0
    $events = [Collections.Generic.List[double]]::new()
    foreach ($line in [IO.File]::ReadLines($logs[$i].FullName)) {
        $head = $line.Substring(0, [Math]::Min($line.Length, 100))
        if ($head -notmatch $stamp) { continue }
        $timestamps++
        $offset = Get-InRunOffset $Matches
        if ($null -ne $offset) { $events.Add($offset) }
    }
    $windowCount = @($events | Where-Object { 109 -le $_ -and $_ -le 154 }).Count
    $last = if ($events.Count) { '{0:F2}' -f (($events | Measure-Object -Maximum).Maximum) } else { '-' }
    'sdk_windows_activity file={0} timestamp_lines={1} in_run={2} last_s={3} between_109_154s={4}' -f (
        $i + 1), $timestamps, $events.Count, $last, $windowCount
}
