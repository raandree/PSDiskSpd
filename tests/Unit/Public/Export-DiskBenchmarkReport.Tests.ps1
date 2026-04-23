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

Describe 'Export-DiskBenchmarkReport' -Tag 'Unit' {
    BeforeAll {
        $script:tempDir = Join-Path $env:TEMP ("PSDiskSpdTest_" + [guid]::NewGuid().ToString('N'))
        New-Item -Path $script:tempDir -ItemType Directory -Force | Out-Null
        $script:sample = @(
            [pscustomobject]@{ PSTypeName='PSDiskSpd.BenchmarkResult'; ComputerName='a'; Profile='SEQ1M Q8T1'; Operation='Read';  MBps=1000; IOPS=1000; AvgLatencyMs=5.0 }
            [pscustomobject]@{ PSTypeName='PSDiskSpd.BenchmarkResult'; ComputerName='a'; Profile='SEQ1M Q8T1'; Operation='Write'; MBps=800;  IOPS=800;  AvgLatencyMs=6.0 }
        )
    }

    AfterAll {
        if (Test-Path -LiteralPath $script:tempDir) { Remove-Item -LiteralPath $script:tempDir -Recurse -Force }
    }

    It 'Writes a CSV file' {
        $csv = $script:sample | Export-DiskBenchmarkReport -OutputFolder $script:tempDir -BaseName 'csvtest'
        $csv.FullName | Should -Exist
        $csv.Name | Should -Be 'csvtest.csv'
    }

    It 'Writes CSV + HTML when -Html is specified' {
        $files = $script:sample | Export-DiskBenchmarkReport -OutputFolder $script:tempDir -BaseName 'htmltest' -Html
        ($files.Name -contains 'htmltest.csv')  | Should -BeTrue
        ($files.Name -contains 'htmltest.html') | Should -BeTrue
    }
}