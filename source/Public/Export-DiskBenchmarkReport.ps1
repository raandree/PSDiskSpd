function Export-DiskBenchmarkReport
{
    <#
    .SYNOPSIS
        Exports DiskSpd benchmark results to CSV and an optional HTML report.

    .DESCRIPTION
        Writes the supplied benchmark result objects to a timestamped CSV file
        in -OutputFolder. When -Html is specified an HTML report containing a
        summary table (from Measure-DiskBenchmark) and the raw results is also
        produced.

    .PARAMETER InputObject
        Benchmark result objects produced by Invoke-DiskBenchmark.

    .PARAMETER OutputFolder
        Destination folder. Created if it does not exist.

    .PARAMETER Html
        If present, also produces an HTML report.

    .PARAMETER BaseName
        Optional base file name. Defaults to "DiskBenchmark-<timestamp>".

    .EXAMPLE
        PS> Invoke-DiskBenchmark -Drive D | Export-DiskBenchmarkReport -OutputFolder C:\Reports -Html

    .OUTPUTS
        System.IO.FileInfo
    #>
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [object[]]$InputObject,

        [Parameter()]
        [string]$OutputFolder = (Get-Location).Path,

        [Parameter()]
        [switch]$Html,

        [Parameter()]
        [string]$BaseName
    )

    begin
    {
        $all = New-Object System.Collections.Generic.List[object]
        if (-not (Test-Path -LiteralPath $OutputFolder))
        {
            New-Item -Path $OutputFolder -ItemType Directory -Force | Out-Null
        }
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
        if (-not $BaseName)
        {
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            $BaseName = "DiskBenchmark-$stamp"
        }

        $csvPath = Join-Path $OutputFolder "$BaseName.csv"
        $all | Export-Csv -Path $csvPath -NoTypeInformation -Encoding UTF8
        Get-Item -LiteralPath $csvPath

        if ($Html)
        {
            $summary = $all | Measure-DiskBenchmark
            $htmlPath = Join-Path $OutputFolder "$BaseName.html"
            $style = @"
<style>
    body { font-family: Segoe UI, Arial, sans-serif; margin: 20px; }
    h1,h2 { color: #1f3a5f; }
    table { border-collapse: collapse; margin-bottom: 20px; }
    th,td { border: 1px solid #ccc; padding: 6px 10px; font-size: 12px; }
    th { background: #1f3a5f; color: white; text-align: left; }
    tr:nth-child(even) { background: #f4f7fb; }
</style>
"@
            $machines = ($all.ComputerName | Sort-Object -Unique) -join ', '
            $head = "<title>$BaseName</title>$style"
            $body = "<h1>$BaseName</h1>" +
                    "<p>Machines: $machines</p>" +
                    "<h2>Summary</h2>" +
                    ($summary | ConvertTo-Html -Fragment) +
                    "<h2>Raw results</h2>" +
                    ($all | ConvertTo-Html -Fragment)
            ConvertTo-Html -Head $head -Body $body | Out-File -FilePath $htmlPath -Encoding UTF8
            Get-Item -LiteralPath $htmlPath
        }
    }
}