function ConvertFrom-DiskSpdXml
{
    <#
    .SYNOPSIS
        Parses Microsoft DiskSpd XML result output into a structured benchmark result.
    .DESCRIPTION
        Internal helper. Accepts raw DiskSpd stdout (which may contain preamble warnings
        before the <Results> block) or an XmlDocument / XML string, and returns a
        rich PSDiskSpd.BenchmarkResult object with per-operation aggregates, latency
        percentiles, and CPU utilisation averages.

        Throws if no <Results> block is found or if the <TimeSpan> contains <Error>.
    .PARAMETER Xml
        DiskSpd stdout text, raw XML string, or XmlDocument.
    .PARAMETER ProfileName
        Logical profile name to stamp on the result (metadata only).
    .PARAMETER Operation
        'Read' or 'Write' — selects the per-operation latency percentile fields.
    .PARAMETER BlockSize
        Profile block size (metadata only).
    .PARAMETER QueueDepth
        Profile queue depth (metadata only).
    .PARAMETER Threads
        Profile threads (metadata only).
    .PARAMETER Random
        Profile random flag (metadata only).
    .PARAMETER ComputerName
        Machine the run was performed on.
    .PARAMETER TestPath
        Target file path used by DiskSpd.
    .EXAMPLE
        PS> $raw = & diskspd.exe -c1G -b4K -d5 -o32 -t1 -r -w0 -Rxml C:\t.dat
        PS> ConvertFrom-DiskSpdXml -Xml $raw -ProfileName 'RND4K Q32T1' -Operation Read `
                -BlockSize 4K -QueueDepth 32 -Threads 1 -Random $true `
                -ComputerName $env:COMPUTERNAME -TestPath C:\t.dat
    #>
    [CmdletBinding()]
    [OutputType('PSDiskSpd.BenchmarkResult')]
    param(
        [Parameter(Mandatory)]
        [object]$Xml,

        [Parameter(Mandatory)]
        [string]$ProfileName,

        [Parameter(Mandatory)]
        [ValidateSet('Read', 'Write', 'Mixed')]
        [string]$Operation,

        [Parameter()]
        [string]$BlockSize,

        [Parameter()]
        [int]$QueueDepth,

        [Parameter()]
        [int]$Threads,

        [Parameter()]
        [bool]$Random,

        [Parameter()]
        [string]$ComputerName = $env:COMPUTERNAME,

        [Parameter()]
        [string]$TestPath
    )

    # --- Normalise input to XmlDocument -----------------------------------
    $doc = if ($Xml -is [xml])
    {
        $Xml
    }
    else
    {
        $text = [string]$Xml
        $m = [regex]::Match($text, '<Results>[\s\S]*?</Results>')
        if (-not $m.Success)
        {
            throw "DiskSpd produced no <Results> XML block. Output:`n$text"
        }
        # Capture any preamble text emitted before the <Results> block; this is
        # where DiskSpd writes warnings and the underlying OS error description
        # (e.g. 'Could not create the file (error code: 5)').
        $script:__DiskSpdPreamble = $text.Substring(0, $m.Index).Trim()
        [xml]$m.Value
    }

    $timespan = $doc.Results.TimeSpan
    if ($timespan.Error)
    {
        $detail = $timespan.Error
        if ($script:__DiskSpdPreamble)
        {
            $detail = "$detail`nDiskSpd output:`n$script:__DiskSpdPreamble"
        }
        throw "DiskSpd reported an error for profile '$ProfileName' ($Operation): $detail"
    }

    # --- Aggregate per-thread/per-target counts ---------------------------
    $readBytes = 0L; $writeBytes = 0L
    $readIOs   = 0L; $writeIOs   = 0L
    foreach ($thread in @($timespan.Thread))
    {
        foreach ($t in @($thread.Target))
        {
            $readBytes  += [int64]$t.ReadBytes
            $writeBytes += [int64]$t.WriteBytes
            $readIOs    += [int64]$t.ReadCount
            $writeIOs   += [int64]$t.WriteCount
        }
    }
    $totalBytes = $readBytes + $writeBytes
    $totalIOs   = $readIOs + $writeIOs

    $elapsed = [double]$timespan.TestTimeSeconds
    if ($elapsed -le 0) { $elapsed = 1 }

    $readMBps  = [math]::Round(($readBytes  / 1MB) / $elapsed, 2)
    $writeMBps = [math]::Round(($writeBytes / 1MB) / $elapsed, 2)
    $mbps      = [math]::Round(($totalBytes / 1MB) / $elapsed, 2)
    $readIOPS  = [math]::Round($readIOs  / $elapsed, 2)
    $writeIOPS = [math]::Round($writeIOs / $elapsed, 2)
    $iops      = [math]::Round($totalIOs / $elapsed, 2)

    # --- Latency (average + percentiles) ----------------------------------
    $lat = $timespan.Latency
    $avgReadMs  = if ($lat -and $lat.AverageReadMilliseconds)  { [double]$lat.AverageReadMilliseconds }  else { $null }
    $avgWriteMs = if ($lat -and $lat.AverageWriteMilliseconds) { [double]$lat.AverageWriteMilliseconds } else { $null }
    $avgTotalMs = if ($lat -and $lat.AverageLatencyMilliseconds) { [double]$lat.AverageLatencyMilliseconds } else { $null }

    # Pick the operation's primary avg latency (for back-compat field).
    $avgLatencyMs = switch ($Operation)
    {
        'Read'  { $avgReadMs }
        'Write' { $avgWriteMs }
        default { $avgTotalMs }
    }

    $percentiles = @{}
    foreach ($wantedPct in '50', '90', '95', '99', '99.9', '99.99')
    {
        $percentiles["R_$wantedPct"] = $null
        $percentiles["W_$wantedPct"] = $null
    }
    if ($lat -and $lat.Bucket)
    {
        foreach ($b in @($lat.Bucket))
        {
            $pct = [string]$b.Percentile
            if ($percentiles.ContainsKey("R_$pct"))
            {
                if ($b.ReadMilliseconds)  { $percentiles["R_$pct"] = [math]::Round([double]$b.ReadMilliseconds, 3) }
                if ($b.WriteMilliseconds) { $percentiles["W_$pct"] = [math]::Round([double]$b.WriteMilliseconds, 3) }
            }
        }
    }

    # --- CPU utilisation --------------------------------------------------
    $cpuAvg = $null
    if ($timespan.CpuUtilization -and $timespan.CpuUtilization.Average)
    {
        $a = $timespan.CpuUtilization.Average
        $cpuAvg = [pscustomobject]@{
            UsagePercent  = if ($a.UsagePercent)  { [math]::Round([double]$a.UsagePercent, 2) }  else { $null }
            UserPercent   = if ($a.UserPercent)   { [math]::Round([double]$a.UserPercent, 2) }   else { $null }
            KernelPercent = if ($a.KernelPercent) { [math]::Round([double]$a.KernelPercent, 2) } else { $null }
            IdlePercent   = if ($a.IdlePercent)   { [math]::Round([double]$a.IdlePercent, 2) }   else { $null }
        }
    }

    [pscustomobject]@{
        PSTypeName      = 'PSDiskSpd.BenchmarkResult'
        ComputerName    = $ComputerName
        Profile         = $ProfileName
        Operation       = $Operation
        BlockSize       = $BlockSize
        QueueDepth      = $QueueDepth
        Threads         = $Threads
        Random          = [bool]$Random
        MBps            = $mbps
        IOPS            = $iops
        AvgLatencyMs    = if ($null -ne $avgLatencyMs) { [math]::Round($avgLatencyMs, 3) } else { $null }
        ReadMBps        = $readMBps
        WriteMBps       = $writeMBps
        ReadIOPS        = $readIOPS
        WriteIOPS       = $writeIOPS
        AvgReadLatencyMs  = if ($null -ne $avgReadMs)  { [math]::Round($avgReadMs, 3) }  else { $null }
        AvgWriteLatencyMs = if ($null -ne $avgWriteMs) { [math]::Round($avgWriteMs, 3) } else { $null }
        ReadLatencyP50Ms  = $percentiles['R_50']
        ReadLatencyP90Ms  = $percentiles['R_90']
        ReadLatencyP95Ms  = $percentiles['R_95']
        ReadLatencyP99Ms  = $percentiles['R_99']
        ReadLatencyP999Ms = $percentiles['R_99.9']
        WriteLatencyP50Ms  = $percentiles['W_50']
        WriteLatencyP90Ms  = $percentiles['W_90']
        WriteLatencyP95Ms  = $percentiles['W_95']
        WriteLatencyP99Ms  = $percentiles['W_99']
        WriteLatencyP999Ms = $percentiles['W_99.9']
        CpuUsagePercent   = if ($cpuAvg) { $cpuAvg.UsagePercent } else { $null }
        CpuUserPercent    = if ($cpuAvg) { $cpuAvg.UserPercent } else { $null }
        CpuKernelPercent  = if ($cpuAvg) { $cpuAvg.KernelPercent } else { $null }
        CpuIdlePercent    = if ($cpuAvg) { $cpuAvg.IdlePercent } else { $null }
        TotalBytes      = $totalBytes
        TotalIOs        = $totalIOs
        DurationSeconds = $elapsed
        TestPath        = $TestPath
        Timestamp       = (Get-Date).ToString('s')
    }
}
