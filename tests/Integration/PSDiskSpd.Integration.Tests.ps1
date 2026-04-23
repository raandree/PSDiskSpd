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

Describe 'PSDiskSpd end-to-end' -Tag 'Integration' {
    It 'Returns at least one PSDiskSpd.BenchmarkResult from a short local run' {
        $results = Invoke-DiskBenchmark -Drive C -TestSizeGB 1 -DurationSeconds 5
        $results | Should -Not -BeNullOrEmpty
        $results[0].PSTypeNames | Should -Contain 'PSDiskSpd.BenchmarkResult'
    }
}