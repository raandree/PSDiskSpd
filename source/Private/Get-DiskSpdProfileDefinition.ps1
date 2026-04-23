function Get-DiskSpdProfileDefinition
{
    <#
    .SYNOPSIS
        Returns the built-in CrystalDiskMark-equivalent DiskSpd profile definitions.
    .DESCRIPTION
        Internal helper. Returns the four standard profiles used by CrystalDiskMark
        plus the default Read/Write operations.
    .EXAMPLE
        PS> (Get-DiskSpdProfileDefinition).Profiles
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.Hashtable])]
    param()

    $profiles = @(
        [pscustomobject]@{ Name = 'SEQ1M Q8T1';  Block = '1M'; Queue = 8;  Threads = 1; Random = $false }
        [pscustomobject]@{ Name = 'SEQ1M Q1T1';  Block = '1M'; Queue = 1;  Threads = 1; Random = $false }
        [pscustomobject]@{ Name = 'RND4K Q32T1'; Block = '4K'; Queue = 32; Threads = 1; Random = $true  }
        [pscustomobject]@{ Name = 'RND4K Q1T1';  Block = '4K'; Queue = 1;  Threads = 1; Random = $true  }
    )

    return @{
        Profiles   = $profiles
        Operations = @('Read', 'Write')
    }
}