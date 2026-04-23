function Invoke-DiskBenchmark
{
    <#
    .SYNOPSIS
        Runs standardized DiskSpd benchmarks locally or against one or more machines.

    .DESCRIPTION
        Reproduces CrystalDiskMark's four standard profiles (SEQ1M Q8T1, SEQ1M Q1T1,
        RND4K Q32T1, RND4K Q1T1) using Microsoft DiskSpd. Runs read and write passes
        for each profile and returns structured result objects.

        When -ComputerName is supplied, the DiskSpd binary is shipped into each
        remote session via PowerShell Remoting and runs in parallel across targets.
        When -ComputerName is omitted, the benchmark runs in-process against the
        local machine and no WinRM is required.

    .PARAMETER ComputerName
        Zero or more target computers reachable via PowerShell Remoting. If omitted,
        the benchmark runs in-process on the local machine.

    .PARAMETER Drive
        Drive letter (e.g. 'D' or 'D:') under test when running locally. Used to
        derive the default test file path. Ignored when -TestPath is supplied.

    .PARAMETER TestPath
        Full path for the temporary test file. The parent drive is the drive under
        test. Remote runs evaluate this path on each target.

    .PARAMETER DiskSpdPath
        Explicit path to diskspd.exe. When omitted, Get-DiskSpdBinary is used to
        locate or download the binary on the caller.

    .PARAMETER TestSizeGB
        Size of the temporary test file in GiB. Default: 1.

    .PARAMETER DurationSeconds
        Runtime per individual test in seconds. Default: 10.

    .PARAMETER Credential
        Credential used for remote runs.

    .PARAMETER ThrottleLimit
        Maximum number of concurrent remote sessions. Default: min(ComputerName.Count, 32).

    .PARAMETER WarmupSeconds
        DiskSpd warm-up duration per measured pass (-W flag). Default 0 (disabled).

    .PARAMETER CooldownSeconds
        DiskSpd cooldown duration per measured pass (-C flag). Default 0 (disabled).

    .PARAMETER Precondition
        When specified, performs a single sequential 1 MiB write fill pass over the
        test file before the measured passes. Recommended for steady-state SSD testing.

    .EXAMPLE
        PS> Invoke-DiskBenchmark -Drive D

        Runs the full benchmark matrix locally against the D: drive.

    .EXAMPLE
        PS> Invoke-DiskBenchmark -ComputerName vm01,vm02 -TestPath 'C:\Temp\diskspd.dat'

        Runs in parallel against two VMs via WinRM.

    .EXAMPLE
        PS> Invoke-DiskBenchmark -Drive D | Export-DiskBenchmarkReport -OutputFolder C:\Reports -Html

    .OUTPUTS
        PSDiskSpd.BenchmarkResult
    #>
    [CmdletBinding()]
    [OutputType('PSDiskSpd.BenchmarkResult')]
    param(
        [Parameter()]
        [string[]]$ComputerName,

        [Parameter()]
        [ValidatePattern('^[A-Za-z]:?$')]
        [string]$Drive,

        [Parameter()]
        [string]$TestPath,

        [Parameter()]
        [string]$DiskSpdPath,

        [Parameter()]
        [ValidateRange(1, 1024)]
        [int]$TestSizeGB = 1,

        [Parameter()]
        [ValidateRange(5, 600)]
        [int]$DurationSeconds = 10,

        [Parameter()]
        [pscredential]$Credential,

        [Parameter()]
        [ValidateRange(1, 64)]
        [int]$ThrottleLimit,

        [Parameter()]
        [ValidateRange(0, 600)]
        [int]$WarmupSeconds = 0,

        [Parameter()]
        [ValidateRange(0, 600)]
        [int]$CooldownSeconds = 0,

        [Parameter()]
        [switch]$Precondition
    )

    # --- Resolve TestPath ---------------------------------------------------
    # Use a per-drive subfolder rather than the drive root so the test file can
    # be created without administrative privileges (writing to the root of a
    # system drive like C:\ requires elevation on a default Windows install).
    if (-not $TestPath)
    {
        if ($Drive)
        {
            $driveLetter = $Drive.TrimEnd(':').ToUpper()
            $TestPath = "${driveLetter}:\PSDiskSpd\diskspd-test.dat"
        }
        else
        {
            $TestPath = 'C:\PSDiskSpd\diskspd-test.dat'
        }
    }
    Write-Verbose "Test file path: $TestPath"

    # --- Pre-flight drive validation (local only, before binary lookup) -----
    if (-not $ComputerName)
    {
        Test-DiskBenchmarkTarget -TestPath $TestPath -RequiredSizeGB $TestSizeGB
    }

    # --- Resolve DiskSpd binary ---------------------------------------------
    if (-not $DiskSpdPath)
    {
        $DiskSpdPath = Get-DiskSpdBinary
    }
    elseif (-not (Test-Path -LiteralPath $DiskSpdPath -PathType Leaf))
    {
        throw "DiskSpd binary not found at '$DiskSpdPath'."
    }

    $def = Get-DiskSpdProfileDefinition
    $profiles = $def.Profiles
    $operations = $def.Operations

    # --- Run ---------------------------------------------------------------
    if ($ComputerName)
    {
        Write-Verbose "Running benchmarks on $($ComputerName.Count) machine(s) in parallel..."

        $diskSpdBytes = [System.IO.File]::ReadAllBytes($DiskSpdPath)
        $diskSpdBytesB64 = [Convert]::ToBase64String($diskSpdBytes)

        $workerSource = ${function:Invoke-DiskSpdRun}.ToString()
        $converterSource = ${function:ConvertFrom-DiskSpdXml}.ToString()

        $remoteScript = {
            param(
                [string]$DiskSpdBytesB64,
                [string]$TestPath,
                [int]$TestSizeGB,
                [int]$DurationSeconds,
                [object[]]$Profiles,
                [string[]]$Operations,
                [string]$WorkerSource,
                [string]$ConverterSource,
                [int]$WarmupSeconds,
                [int]$CooldownSeconds,
                [bool]$Precondition
            )

            $ErrorActionPreference = 'Stop'

            # Stage diskspd.exe
            $stageDir = Join-Path $env:ProgramData 'DiskSpdBench'
            if (-not (Test-Path -LiteralPath $stageDir))
            {
                New-Item -Path $stageDir -ItemType Directory -Force | Out-Null
            }
            $diskSpdExe = Join-Path $stageDir 'diskspd.exe'
            [System.IO.File]::WriteAllBytes($diskSpdExe, [Convert]::FromBase64String($DiskSpdBytesB64))

            # Re-create the helper functions inside this session
            Set-Item -Path 'function:\ConvertFrom-DiskSpdXml' -Value ([scriptblock]::Create($ConverterSource))
            Set-Item -Path 'function:\Invoke-DiskSpdRun'      -Value ([scriptblock]::Create($WorkerSource))

            Invoke-DiskSpdRun -DiskSpdExePath $diskSpdExe -TestPath $TestPath `
                -TestSizeGB $TestSizeGB -DurationSeconds $DurationSeconds `
                -Profiles $Profiles -Operations $Operations `
                -WarmupSeconds $WarmupSeconds -CooldownSeconds $CooldownSeconds `
                -Precondition $Precondition
        }

        $throttle = if ($PSBoundParameters.ContainsKey('ThrottleLimit'))
        {
            $ThrottleLimit
        }
        else
        {
            [Math]::Min($ComputerName.Count, 32)
        }

        $invokeParams = @{
            ComputerName  = $ComputerName
            ScriptBlock   = $remoteScript
            ArgumentList  = @($diskSpdBytesB64, $TestPath, $TestSizeGB, $DurationSeconds, $profiles, $operations, $workerSource, $converterSource, $WarmupSeconds, $CooldownSeconds, [bool]$Precondition)
            ThrottleLimit = $throttle
        }
        if ($Credential) { $invokeParams.Credential = $Credential }

        $raw = Invoke-Command @invokeParams

        $raw | ForEach-Object {
            $_.PSObject.TypeNames.Insert(0, 'PSDiskSpd.BenchmarkResult')
            $_ | Select-Object -Property * -ExcludeProperty PSComputerName, RunspaceId, PSShowComputerName
        }
    }
    else
    {
        Write-Verbose "Running benchmarks locally on $env:COMPUTERNAME (target: $TestPath)..."
        Invoke-DiskSpdRun -DiskSpdExePath $DiskSpdPath -TestPath $TestPath `
            -TestSizeGB $TestSizeGB -DurationSeconds $DurationSeconds `
            -Profiles $profiles -Operations $operations `
            -WarmupSeconds $WarmupSeconds -CooldownSeconds $CooldownSeconds `
            -Precondition ([bool]$Precondition)
    }
}
