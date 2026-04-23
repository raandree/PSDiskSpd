function Measure-DiskBenchmark
{
    <#
    .SYNOPSIS
        Aggregates DiskSpd benchmark results into a per-profile summary.

    .DESCRIPTION
        Groups benchmark result objects by Profile and Operation and produces
        min/avg/max values for throughput (MB/s) and IOPS, plus IOPS-weighted
        average latency and the worst-case P95 / P99 latency across all input
        machines.

        Average latency is computed as a sumproduct of per-result
        AvgLatencyMs * IOPS divided by total IOPS — a plain arithmetic mean of
        latencies is mathematically wrong when aggregating weighted targets
        (pattern adopted from Microsoft's VMFleet ReduceRowResultToSummary).

    .PARAMETER InputObject
        Benchmark result objects produced by Invoke-DiskBenchmark.

    .EXAMPLE
        PS> $r = Invoke-DiskBenchmark -Drive D
        PS> $r | Measure-DiskBenchmark

    .OUTPUTS
        PSDiskSpd.BenchmarkSummary
    #>
    [CmdletBinding()]
    [OutputType('PSDiskSpd.BenchmarkSummary')]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [object[]]$InputObject
    )

    begin
    {
        $all = New-Object System.Collections.Generic.List[object]
    }
    process
    {
        foreach ($item in $InputObject)
        {
            $all.Add($item)
        }
    }
    end
    {
        $all |
            Group-Object Profile, Operation |
            ForEach-Object {
                $g = $_.Group

                # IOPS-weighted average latency (VMFleet pattern).
                $totalIops = 0.0
                $weighted  = 0.0
                foreach ($r in $g)
                {
                    if ($null -ne $r.AvgLatencyMs -and $null -ne $r.IOPS -and $r.IOPS -gt 0)
                    {
                        $totalIops += [double]$r.IOPS
                        $weighted  += [double]$r.IOPS * [double]$r.AvgLatencyMs
                    }
                }
                $avgLat = if ($totalIops -gt 0) { [math]::Round($weighted / $totalIops, 3) } else { $null }

                $p95Values = @($g | ForEach-Object {
                    $p = if ($_.Operation -eq 'Write') { $_.WriteLatencyP95Ms } else { $_.ReadLatencyP95Ms }
                    if ($null -ne $p) { [double]$p }
                }) | Where-Object { $null -ne $_ }
                $p99Values = @($g | ForEach-Object {
                    $p = if ($_.Operation -eq 'Write') { $_.WriteLatencyP99Ms } else { $_.ReadLatencyP99Ms }
                    if ($null -ne $p) { [double]$p }
                }) | Where-Object { $null -ne $_ }

                $maxP95 = if ($p95Values.Count) { [math]::Round(($p95Values | Measure-Object -Maximum).Maximum, 3) } else { $null }
                $maxP99 = if ($p99Values.Count) { [math]::Round(($p99Values | Measure-Object -Maximum).Maximum, 3) } else { $null }

                [pscustomobject]@{
                    PSTypeName    = 'PSDiskSpd.BenchmarkSummary'
                    Profile       = $g[0].Profile
                    Operation     = $g[0].Operation
                    Machines      = ($g.ComputerName | Sort-Object -Unique).Count
                    MinMBps       = [math]::Round(($g.MBps | Measure-Object -Minimum).Minimum, 2)
                    AvgMBps       = [math]::Round(($g.MBps | Measure-Object -Average).Average, 2)
                    MaxMBps       = [math]::Round(($g.MBps | Measure-Object -Maximum).Maximum, 2)
                    MinIOPS       = [math]::Round(($g.IOPS | Measure-Object -Minimum).Minimum, 0)
                    AvgIOPS       = [math]::Round(($g.IOPS | Measure-Object -Average).Average, 0)
                    MaxIOPS       = [math]::Round(($g.IOPS | Measure-Object -Maximum).Maximum, 0)
                    AvgLatencyMs  = $avgLat
                    MaxP95Ms      = $maxP95
                    MaxP99Ms      = $maxP99
                }
            }
    }
}