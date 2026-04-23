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

Describe 'Get-DiskSpdProfile' -Tag 'Unit' {
    Context 'When invoked without parameters' {
        BeforeAll { $script:profiles = Get-DiskSpdProfile }

        It 'Returns the four standard CrystalDiskMark profiles' {
            $script:profiles.Count | Should -Be 4
            $script:profiles.Name | Should -Contain 'SEQ1M Q8T1'
            $script:profiles.Name | Should -Contain 'SEQ1M Q1T1'
            $script:profiles.Name | Should -Contain 'RND4K Q32T1'
            $script:profiles.Name | Should -Contain 'RND4K Q1T1'
        }

        It 'Marks SEQ profiles as sequential with 1M block size' {
            ($script:profiles | Where-Object Name -like 'SEQ*').Random | Should -Not -Contain $true
            ($script:profiles | Where-Object Name -like 'SEQ*').Block  | Should -Not -Contain '4K'
        }

        It 'Marks RND profiles as random with 4K block size' {
            ($script:profiles | Where-Object Name -like 'RND*').Random | Should -Not -Contain $false
            ($script:profiles | Where-Object Name -like 'RND*').Block  | Should -Not -Contain '1M'
        }
    }
}