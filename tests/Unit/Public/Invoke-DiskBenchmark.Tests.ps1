BeforeAll {
    $script:moduleName = 'PSDiskSpd'

    if (-not (Get-Module -Name $script:moduleName -ListAvailable))
    {
        & "$PSScriptRoot/../../../build.ps1" -Tasks 'noop' 2>&1 4>&1 5>&1 6>&1 > $null
    }

    Import-Module -Name $script:moduleName -Force -ErrorAction Stop
}

AfterAll {
    Remove-Module -Name $script:moduleName -Force -ErrorAction SilentlyContinue
}

Describe 'Invoke-DiskBenchmark parameter validation' -Tag 'Unit' {
    It 'Throws on a non-existent drive letter' {
        { Invoke-DiskBenchmark -Drive Z -TestSizeGB 1 -DurationSeconds 5 -DiskSpdPath (Join-Path $env:TEMP 'noop.exe') } |
            Should -Throw -ExpectedMessage '*does not exist*'
    }

    It 'Throws when -DiskSpdPath does not exist' {
        { Invoke-DiskBenchmark -Drive C -DiskSpdPath 'C:\does\not\exist.exe' -TestSizeGB 1 -DurationSeconds 5 } |
            Should -Throw -ExpectedMessage '*not found*'
    }

    It 'Rejects invalid -Drive values' {
        { Invoke-DiskBenchmark -Drive '123' } | Should -Throw
    }
}