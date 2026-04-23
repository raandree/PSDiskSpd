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

Describe 'Test-DiskBenchmarkTarget (internal)' -Tag 'Unit' {
    It 'Rejects a non-existent drive when invoked via Invoke-DiskBenchmark' {
        { Invoke-DiskBenchmark -Drive Z -TestSizeGB 1 -DurationSeconds 5 -DiskSpdPath (Join-Path $env:TEMP 'noop.exe') } |
            Should -Throw -ExpectedMessage '*does not exist*'
    }
}