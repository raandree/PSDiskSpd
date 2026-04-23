function Invoke-DiskSpdRun
{
    <#
    .SYNOPSIS
        Runs the DiskSpd matrix (profiles x operations) in the current process.
    .DESCRIPTION
        Internal worker used both in-process for local runs and inside a remote
        scriptblock for WinRM runs. Parameters are plain types so it can be
        serialised to a remote runspace via Invoke-Command.

        If an optional precondition pass is requested, a single sequential
        write-fill of the test file is performed before the measured passes
        (VMFleet-style preparation for SSD media).
    .PARAMETER DiskSpdExePath
        Full path to diskspd.exe.
    .PARAMETER TestPath
        Absolute path to the temporary test file.
    .PARAMETER TestSizeGB
        Size of the temporary test file, in GiB.
    .PARAMETER DurationSeconds
        Benchmark runtime per profile/operation, in seconds.
    .PARAMETER Profiles
        Profile definitions (Name, Block, Queue, Threads, Random).
    .PARAMETER Operations
        Operations to run for each profile, e.g. 'Read','Write'.
    .PARAMETER WarmupSeconds
        DiskSpd warm-up period (-W flag). 0 disables. Default: 0.
    .PARAMETER CooldownSeconds
        DiskSpd cooldown period (-C flag). 0 disables. Default: 0.
    .PARAMETER Precondition
        When $true, perform a sequential 1 MiB write fill of the test file before
        the measured passes. Required for accurate steady-state SSD measurement.
    .PARAMETER ConverterSource
        Optional source text of ConvertFrom-DiskSpdXml so it can be re-hydrated in
        a remote runspace where the private function is not available.
    .EXAMPLE
        PS> Invoke-DiskSpdRun -DiskSpdExePath $exe -TestPath D:\t.dat -TestSizeGB 1 `
                -DurationSeconds 10 -Profiles $p -Operations @('Read','Write')
    #>
    [CmdletBinding()]
    [OutputType([System.Array])]
    param(
        [Parameter(Mandatory)]
        [string]$DiskSpdExePath,

        [Parameter(Mandatory)]
        [string]$TestPath,

        [Parameter(Mandatory)]
        [int]$TestSizeGB,

        [Parameter(Mandatory)]
        [int]$DurationSeconds,

        [Parameter(Mandatory)]
        [object[]]$Profiles,

        [Parameter(Mandatory)]
        [string[]]$Operations,

        [Parameter()]
        [int]$WarmupSeconds = 0,

        [Parameter()]
        [int]$CooldownSeconds = 0,

        [Parameter()]
        [bool]$Precondition = $false,

        [Parameter()]
        [string]$ConverterSource
    )

    # Decouple from the caller's ErrorActionPreference. When invoked from a
    # remote scriptblock that sets $ErrorActionPreference='Stop', the
    # '2>&1 | Out-String' merges below turn DiskSpd's first stderr line
    # (e.g. 'WARNING: single-threaded test, -si ignored') into a terminating
    # NativeCommandError and kill the run before any XML is captured. Force
    # 'Continue' locally so stderr is merged as text, matching the behaviour
    # of the local in-process path. ConvertFrom-DiskSpdXml still surfaces
    # genuine failures via 'throw'.
    $ErrorActionPreference = 'Continue'

    # Re-hydrate the XML converter in remote runspaces where it isn't available.
    if ($ConverterSource -and -not (Get-Command -Name ConvertFrom-DiskSpdXml -ErrorAction SilentlyContinue))
    {
        Set-Item -Path 'function:\ConvertFrom-DiskSpdXml' -Value ([scriptblock]::Create($ConverterSource))
    }

    $testDir = Split-Path -Path $TestPath -Parent
    # Track whether we created the directory so we can clean it up afterwards.
    $createdTestDir = $false
    if ($testDir -and -not (Test-Path -LiteralPath $testDir))
    {
        New-Item -Path $testDir -ItemType Directory -Force | Out-Null
        $createdTestDir = $true
    }

    $results = New-Object System.Collections.Generic.List[object]

    try
    {
        # --- Optional precondition pass (sequential 100% write fill) -------
        if ($Precondition)
        {
            $preArgs = @(
                "-c${TestSizeGB}G"
                '-b1M'
                "-d$([Math]::Max(10, [int]($TestSizeGB * 8)))"
                '-o4'
                '-t1'
                '-si'
                '-w100'
                '-Sh'
                $TestPath
            )
            & $DiskSpdExePath @preArgs 2>&1 | Out-Null
        }

        foreach ($p in $Profiles)
        {
            foreach ($op in $Operations)
            {
                $writePct = if ($op -eq 'Write') { 100 } else { 0 }
                $accessArg = if ($p.Random) { '-r' } else { '-si' }

                $argList = @(
                    "-c${TestSizeGB}G"
                    "-b$($p.Block)"
                    "-d$DurationSeconds"
                    "-o$($p.Queue)"
                    "-t$($p.Threads)"
                    $accessArg
                    "-w$writePct"
                    '-Sh'
                    '-L'
                    '-Rxml'
                )
                if ($WarmupSeconds   -gt 0) { $argList += "-W$WarmupSeconds" }
                if ($CooldownSeconds -gt 0) { $argList += "-C$CooldownSeconds" }
                $argList += $TestPath

                $rawOut = & $DiskSpdExePath @argList 2>&1 | Out-String

                $result = ConvertFrom-DiskSpdXml -Xml $rawOut `
                    -ProfileName $p.Name -Operation $op `
                    -BlockSize $p.Block -QueueDepth $p.Queue `
                    -Threads $p.Threads -Random ([bool]$p.Random) `
                    -ComputerName $env:COMPUTERNAME -TestPath $TestPath

                $results.Add($result)
            }
        }
    }
    finally
    {
        if (Test-Path -LiteralPath $TestPath)
        {
            Remove-Item -LiteralPath $TestPath -Force -ErrorAction SilentlyContinue
        }

        # Remove the test directory only if we created it and it is empty,
        # so we never delete a pre-existing user folder or its contents.
        if ($createdTestDir -and $testDir -and (Test-Path -LiteralPath $testDir))
        {
            if (-not (Get-ChildItem -LiteralPath $testDir -Force -ErrorAction SilentlyContinue))
            {
                Remove-Item -LiteralPath $testDir -Force -ErrorAction SilentlyContinue
            }
        }
    }

    , $results.ToArray()
}
