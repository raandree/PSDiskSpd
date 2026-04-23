BeforeAll {
    $script:moduleName = 'PSDiskSpd'
    if (-not (Get-Module -Name $script:moduleName -ListAvailable))
    {
        & "$PSScriptRoot/../../../build.ps1" -Tasks 'noop' 2>&1 4>&1 5>&1 6>&1 > $null
    }
    Import-Module -Name $script:moduleName -Force -ErrorAction Stop
    $script:fixtureXml = Get-Content -LiteralPath "$PSScriptRoot/Fixtures/diskspd-read.xml" -Raw
}

AfterAll {
    Remove-Module -Name $script:moduleName -Force -ErrorAction SilentlyContinue
}

Describe 'ConvertFrom-DiskSpdXml' -Tag 'Unit' {
    BeforeAll {
        $script:invoke = {
            param($xml, $op = 'Read')
            & (Get-Module PSDiskSpd) {
                param($x, $o)
                ConvertFrom-DiskSpdXml -Xml $x -ProfileName 'SEQ1M Q8T1' -Operation $o `
                    -BlockSize '1M' -QueueDepth 8 -Threads 2 -Random $false `
                    -ComputerName 'TESTBOX' -TestPath 'C:\t.dat'
            } $xml $op
        }
    }

    It 'Parses preamble followed by <Results> block' {
        $r = & $script:invoke ("Warning line`r`n" + $script:fixtureXml)
        $r.PSTypeNames | Should -Contain 'PSDiskSpd.BenchmarkResult'
    }

    It 'Aggregates bytes/IOs across threads and targets' {
        $r = & $script:invoke $script:fixtureXml
        $r.TotalBytes | Should -Be 1048576000
        $r.TotalIOs   | Should -Be 1000
        $r.IOPS       | Should -Be 100
        $r.MBps       | Should -Be 100
    }

    It 'Extracts read latency percentiles' {
        $r = & $script:invoke $script:fixtureXml
        $r.ReadLatencyP50Ms  | Should -Be 0.9
        $r.ReadLatencyP95Ms  | Should -Be 1.8
        $r.ReadLatencyP99Ms  | Should -Be 2.4
        $r.ReadLatencyP999Ms | Should -Be 5.1
    }

    It 'Extracts average CPU utilisation' {
        $r = & $script:invoke $script:fixtureXml
        $r.CpuUsagePercent | Should -Be 25.5
        $r.CpuIdlePercent  | Should -Be 74.5
    }

    It 'Uses the operation-specific average latency field' {
        $r = & $script:invoke $script:fixtureXml
        $r.AvgLatencyMs     | Should -Be 1.1
        $r.AvgReadLatencyMs | Should -Be 1.1
    }

    It 'Throws when no <Results> block is present' {
        { & $script:invoke 'no xml here' } | Should -Throw -ExpectedMessage '*no <Results> XML block*'
    }

    It 'Throws when <TimeSpan> contains <Error>' {
        $bad = '<Results><TimeSpan><Error>file not found</Error></TimeSpan></Results>'
        { & $script:invoke $bad } | Should -Throw -ExpectedMessage '*DiskSpd reported an error*'
    }
}