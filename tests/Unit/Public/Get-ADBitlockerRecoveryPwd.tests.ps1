# tests/Unit/Public/Get-ADBitlockerRecoveryPwd.tests.Tests.ps1
Describe "Get-ADBitlockerRecoveryPwd" -Tags Unit {

    BeforeAll {
        import-module $PSScriptRoot\..\..\..\source\PSInfraTools.psm1 -force
        # Ensure the Active Directory module is available for mocking
    }

    AfterAll {
        Remove-Module PSInfraTools -Force -ErrorAction SilentlyContinue
    }
    
    Context "Functionality" {
        BeforeAll {
            # Mocking Active Directory cmdlets
            InModuleScope -ModuleName "PSInfraTools" {
                function Get-ADComputer {  }
                function Get-ADObject { }
            }
        }
        it "Returns bitlocker properties for a valid computer" {
            InModuleScope -ModuleName "PSInfraTools" {
                function Get-ADComputer {  }
                function Get-ADObject { }
                Mock Get-ADComputer { return [PSCustomObject]@{ DistinguishedName = 'CN=TestPC,OU=Computers,DC=example,DC=com' } }
                Mock Get-ADObject { return [PSCustomObject]@{
                    'msFVE-RecoveryPassword' = '1234-5678-9012-3456-7890-1234-5678-9012' 
                    CN = 'GUID-EXAMPLE-1234'
                    whenCreated = (Get-Date)
                } }
                mock Get-BitlockerGuidFromString { return 'GUID-EXAMPLE-1234' }
                $result =Get-ADBitlockerRecoveryPwd -ComputerName "TestPC"

                Should -Invoke Get-ADComputer -Exactly -Times 1
                Should -Invoke Get-ADObject -Exactly -Times 1
                $result | Should -Not -BeNullOrEmpty
                $result.RecoveryPassword | Should -Be '1234-5678-9012-3456-7890-1234-5678-9012'
                $result.PasswordID | Should -Be 'GUID-EXAMPLE-1234'
                $result.WhenCreated | Should -BeOfType [DateTime]
            }
        }
        it "Handles no computer found" {
            InModuleScope -ModuleName "PSInfraTools" {
                function Get-ADComputer ($Identity) {  }
                function Get-ADObject { }
                Mock Get-ADComputer { return $null } # Simulate computer not found
                Mock Get-ADObject { return $null }
                Mock Write-Host {}
                
                $result = Get-ADBitlockerRecoveryPwd -ComputerName "TestPC"

                Should -Invoke Get-ADComputer -Exactly -Times 1 -ParameterFilter { $Identity -eq "TestPC" }
                Should -Invoke Get-ADObject -Exactly -Times 0 # if computer not found, ADObject won't be called
                Should -Invoke Write-Host -Exactly -Times 1 -ParameterFilter { $object -eq "No BitLocker recovery information found for TestPC" }
                $result | Should -BeNullOrEmpty
            }
        }
    }
}