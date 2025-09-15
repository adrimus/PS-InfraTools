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
                
        }
        it "should run once" {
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
                Get-ADBitlockerRecoveryPwd -ComputerName "TestPC"

                Should -Invoke Get-ADComputer -Exactly -Times 1

            }
        }  
    }
}