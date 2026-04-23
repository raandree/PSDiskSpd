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
}