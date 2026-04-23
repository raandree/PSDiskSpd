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

Describe 'Measure-DiskBenchmark' -Tag 'Unit' {
    BeforeAll {
        $script:sample = @(
            [pscustomobject]@{ PSTypeName='PSDiskSpd.BenchmarkResult'; ComputerName='vm1'; Profile='SEQ1M Q8T1'; Operation='Read';  MBps=1000; IOPS=1000; AvgLatencyMs=5.0; ReadLatencyP95Ms=8.0;  ReadLatencyP99Ms=12.0 }
            [pscustomobject]@{ PSTypeName='PSDiskSpd.BenchmarkResult'; ComputerName='vm2'; Profile='SEQ1M Q8T1'; Operation='Read';  MBps=2000; IOPS=2000; AvgLatencyMs=3.0; ReadLatencyP95Ms=5.0;  ReadLatencyP99Ms=9.0 }
            [pscustomobject]@{ PSTypeName='PSDiskSpd.BenchmarkResult'; ComputerName='vm1'; Profile='SEQ1M Q8T1'; Operation='Write'; MBps=800;  IOPS=800;  AvgLatencyMs=6.0; WriteLatencyP95Ms=9.0; WriteLatencyP99Ms=15.0 }
            [pscustomobject]@{ PSTypeName='PSDiskSpd.BenchmarkResult'; ComputerName='vm2'; Profile='SEQ1M Q8T1'; Operation='Write'; MBps=1200; IOPS=1200; AvgLatencyMs=4.0; WriteLatencyP95Ms=7.0; WriteLatencyP99Ms=11.0 }
        )
    }

    It 'Produces one summary row per Profile/Operation pair' {
        ($script:sample | Measure-DiskBenchmark).Count | Should -Be 2
    }

    It 'Aggregates min/avg/max across machines' {
        $row = $script:sample | Measure-DiskBenchmark | Where-Object Operation -eq 'Read'
        $row.MinMBps | Should -Be 1000
        $row.MaxMBps | Should -Be 2000
        $row.AvgMBps | Should -Be 1500
    }

    It 'Computes IOPS-weighted average latency (VMFleet pattern)' {
        # Read: (1000*5 + 2000*3) / (1000+2000) = 11000/3000 = 3.667
        $row = $script:sample | Measure-DiskBenchmark | Where-Object Operation -eq 'Read'
        $row.AvgLatencyMs | Should -Be 3.667
    }

    It 'Reports worst-case P95 / P99 across machines' {
        $row = $script:sample | Measure-DiskBenchmark | Where-Object Operation -eq 'Read'
        $row.MaxP95Ms | Should -Be 8
        $row.MaxP99Ms | Should -Be 12
    }

    It 'Returns objects of type PSDiskSpd.BenchmarkSummary' {
        ($script:sample | Measure-DiskBenchmark)[0].PSTypeNames |
            Should -Contain 'PSDiskSpd.BenchmarkSummary'
    }
}