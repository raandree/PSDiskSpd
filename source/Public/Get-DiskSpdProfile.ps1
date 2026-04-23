function Get-DiskSpdProfile
{
    <#
    .SYNOPSIS
        Returns the built-in CrystalDiskMark-equivalent DiskSpd profiles.

    .DESCRIPTION
        Exposes the default profile matrix used by Invoke-DiskBenchmark:

        - SEQ1M Q8T1  - sequential, 1 MiB block,  queue depth 8,  1 thread
        - SEQ1M Q1T1  - sequential, 1 MiB block,  queue depth 1,  1 thread
        - RND4K Q32T1 - random,     4 KiB block,  queue depth 32, 1 thread
        - RND4K Q1T1  - random,     4 KiB block,  queue depth 1,  1 thread

    .EXAMPLE
        PS> Get-DiskSpdProfile | Format-Table

    .OUTPUTS
        System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param()

    (Get-DiskSpdProfileDefinition).Profiles
}