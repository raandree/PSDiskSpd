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

Describe 'Get-DiskSpdBinary' -Tag 'Unit' {
    Context 'When -Path points at a non-existent file' {
        It 'Throws a descriptive error' {
            { Get-DiskSpdBinary -Path 'C:\does\not\exist.exe' } |
                Should -Throw -ExpectedMessage '*not found*'
        }
    }

    Context 'When -Path points at a real file' {
        BeforeAll { $script:tempFile = New-TemporaryFile }
        AfterAll  { Remove-Item $script:tempFile -Force -ErrorAction SilentlyContinue }

        It 'Returns the resolved path' {
            Get-DiskSpdBinary -Path $script:tempFile.FullName | Should -Be $script:tempFile.FullName
        }
    }
}