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

Describe 'Invoke-DiskSpdRun (internal)' -Tag 'Unit' {
    It 'Is covered indirectly - direct testing requires diskspd.exe on a real drive' {
        # See tests/Integration/PSDiskSpd.Integration.tests.ps1 for a live run.
        Get-Command -Module PSDiskSpd -Name Invoke-DiskBenchmark | Should -Not -BeNullOrEmpty
    }

    Context 'When the caller has $ErrorActionPreference = ''Stop''' {
        BeforeAll {
            # Simulates the remote scenario: DiskSpd writes a preamble warning
            # to stderr and a valid <Results> XML block to stdout. The fake
            # executable is a .cmd so PowerShell's call operator spawns it via
            # the native cmd.exe host, reproducing the NativeCommandError
            # behaviour that the fix in Invoke-DiskSpdRun guards against.
            $script:fakeExe = Join-Path -Path $PSScriptRoot -ChildPath 'Fixtures/diskspd-fake.cmd'
            $script:testPath = Join-Path -Path ([System.IO.Path]::GetTempPath()) `
                -ChildPath ("psdiskspd-eaptest-" + [Guid]::NewGuid().ToString('N') + ".dat")
            $script:profile = [pscustomobject]@{
                Name    = 'SEQ1M Q8T1'
                Block   = '1M'
                Queue   = 8
                Threads = 1
                Random  = $false
            }
        }

        It 'Returns benchmark results without aborting on the DiskSpd stderr warning' {
            $results = & (Get-Module PSDiskSpd) {
                param($exe, $tp, $prof)
                $ErrorActionPreference = 'Stop'
                Invoke-DiskSpdRun -DiskSpdExePath $exe -TestPath $tp -TestSizeGB 1 `
                    -DurationSeconds 1 -Profiles @($prof) -Operations @('Read')
            } $script:fakeExe $script:testPath $script:profile

            $results | Should -Not -BeNullOrEmpty
            $results.Count | Should -Be 1
            $results[0].PSTypeNames | Should -Contain 'PSDiskSpd.BenchmarkResult'
        }
    }
}
