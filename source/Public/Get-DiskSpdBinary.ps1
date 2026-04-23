function Get-DiskSpdBinary
{
    <#
    .SYNOPSIS
        Resolves or downloads the Microsoft DiskSpd executable.

    .DESCRIPTION
        Returns the full path to diskspd.exe using the following resolution order:
        1. An explicit path passed via -Path (returned verbatim after existence check).
        2. diskspd.exe available on PATH (via Get-Command).
        3. Cached copy in %LOCALAPPDATA%\DiskSpdBench\diskspd.exe.
        4. Latest release downloaded from https://github.com/microsoft/diskspd.

        The architecture-matching binary (amd64 / x86 / arm64) is selected from the
        downloaded archive and cached for subsequent invocations.

    .PARAMETER Path
        Explicit path to diskspd.exe. Bypasses auto-resolution.

    .PARAMETER Force
        Ignore the cached copy and re-download the latest release from GitHub.

    .EXAMPLE
        PS> Get-DiskSpdBinary

        Resolves diskspd.exe, downloading it if needed, and returns its full path.

    .EXAMPLE
        PS> Get-DiskSpdBinary -Force

        Re-downloads the latest DiskSpd release even if a cached copy exists.

    .OUTPUTS
        System.String
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [string]$Path,

        [Parameter()]
        [switch]$Force
    )

    if ($Path)
    {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf))
        {
            throw "DiskSpd binary not found at '$Path'."
        }
        return (Resolve-Path -LiteralPath $Path).Path
    }

    if (-not $Force)
    {
        $cmd = Get-Command -Name 'diskspd.exe' -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }
    }

    $cacheDir = Join-Path $env:LOCALAPPDATA 'DiskSpdBench'
    $cachedExe = Join-Path $cacheDir 'diskspd.exe'
    if ((Test-Path -LiteralPath $cachedExe) -and -not $Force) { return $cachedExe }

    Write-Verbose 'Downloading DiskSpd from GitHub...'
    if (-not (Test-Path -LiteralPath $cacheDir))
    {
        New-Item -Path $cacheDir -ItemType Directory -Force | Out-Null
    }

    $api = 'https://api.github.com/repos/microsoft/diskspd/releases/latest'
    $release = Invoke-RestMethod -Uri $api -UseBasicParsing -Headers @{ 'User-Agent' = 'PSDiskSpd' }
    $asset = $release.assets | Where-Object { $_.name -match '\.zip$' } | Select-Object -First 1
    if (-not $asset)
    {
        throw 'Could not locate a DiskSpd .zip asset in the latest GitHub release.'
    }

    $zipPath = Join-Path $cacheDir $asset.name
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath -UseBasicParsing

    $extractDir = Join-Path $cacheDir 'extracted'
    if (Test-Path -LiteralPath $extractDir)
    {
        Remove-Item -LiteralPath $extractDir -Recurse -Force
    }
    Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

    $arch = if ([Environment]::Is64BitOperatingSystem)
    {
        if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'amd64' }
    }
    else
    {
        'x86'
    }

    $found = Get-ChildItem -Path $extractDir -Recurse -Filter 'diskspd.exe' |
        Where-Object { $_.FullName -match "\\$arch\\" } | Select-Object -First 1
    if (-not $found)
    {
        $found = Get-ChildItem -Path $extractDir -Recurse -Filter 'diskspd.exe' | Select-Object -First 1
    }
    if (-not $found)
    {
        throw 'diskspd.exe not found inside downloaded archive.'
    }

    Copy-Item -LiteralPath $found.FullName -Destination $cachedExe -Force
    Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $extractDir -Recurse -Force -ErrorAction SilentlyContinue

    Write-Verbose "DiskSpd cached at: $cachedExe"
    return $cachedExe
}