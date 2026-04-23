function Test-DiskBenchmarkTarget
{
    <#
    .SYNOPSIS
        Validates that the target drive exists locally and has enough free space.
    .DESCRIPTION
        Internal helper. Throws a terminating error when the drive letter derived
        from TestPath is not a FileSystem PSDrive or has insufficient free space.
    .PARAMETER TestPath
        Absolute path whose drive letter is the drive under test.
    .PARAMETER RequiredSizeGB
        Size of the test file (GiB) used to verify free space on the drive.
    .EXAMPLE
        PS> Test-DiskBenchmarkTarget -TestPath D:\t.dat -RequiredSizeGB 1
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$TestPath,

        [Parameter(Mandatory)]
        [int]$RequiredSizeGB
    )

    $targetRoot = [System.IO.Path]::GetPathRoot($TestPath)
    if (-not $targetRoot)
    {
        throw "TestPath '$TestPath' is not rooted. Provide an absolute path like 'D:\file.dat'."
    }

    $driveLetter = $targetRoot.TrimEnd('\', ':')
    $psDrive = Get-PSDrive -Name $driveLetter -PSProvider FileSystem -ErrorAction SilentlyContinue
    if (-not $psDrive)
    {
        $available = (Get-PSDrive -PSProvider FileSystem | Select-Object -ExpandProperty Name) -join ', '
        throw "Drive '${driveLetter}:' does not exist on $env:COMPUTERNAME. Available drives: $available"
    }

    $requiredBytes = [int64]$RequiredSizeGB * 1GB
    if ($psDrive.Free -lt $requiredBytes)
    {
        $freeGB = [math]::Round($psDrive.Free / 1GB, 2)
        throw "Drive '${driveLetter}:' has only ${freeGB} GiB free; ${RequiredSizeGB} GiB required."
    }
}