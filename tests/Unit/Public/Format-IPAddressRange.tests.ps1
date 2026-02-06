# tests/Unit/Public/
Describe "Format-IPAddressRange" -Tags Unit {

    BeforeAll {
        Import-Module $PSScriptRoot\..\..\..\source\PSInfraTools.psm1 -Force
    }

    AfterAll {
        Remove-Module PSInfraTools -Force -ErrorAction SilentlyContinue
    }

    Context "IPv4 shorthand ranges and formatting" {

        It "Converts 3rd-octet shorthand to CIDR" {
            $result = "168.195.0-3" | Format-IPAddressRange
            $result | Should -Be '168.195.0.0/22'
        }

        It "Converts 4th-octet range to CIDR" {
            $result = "192.168.1.0-255" | Format-IPAddressRange
            $result | Should -Be '192.168.1.0/24'
        }

        It "Appends /24 for addresses ending in .0" {
            $result = "79.124.40.0" | Format-IPAddressRange
            $result | Should -Be '79.124.40.0/24'
        }

        It "Appends /32 for single IPs" {
            $result = "192.168.1.15" | Format-IPAddressRange
            $result | Should -Be '192.168.1.15/32'
        }

        It "Handles input with surrounding whitespace (pipeline)" {
            $result = " 168.195.0-3 " | Format-IPAddressRange
            $result | Should -Be '168.195.0.0/22'
        }

        It "Requires sufficiently large subnet for short host range" {
            # Range 192.168.0.7-9 spans hosts 7..9; smallest containing network is /28 (0..15)
            $result = "192.168.0.7-9" | Format-IPAddressRange
            $result | Should -Be '192.168.0.0/28'
        }

        it "Handles input with multiple IP-like patterns, extracting the rightmost valid one" {
            $result = "Start 	192.168.250.115-200" | Format-IPAddressRange
            $result | Should -Be '192.168.250.0/23'
        }

        It "Extracts CIDR from noisy strings containing other text at start" {
            $result = "Ban 192.241.128.0/17" | Format-IPAddressRange
            $result | Should -Be '192.241.128.0/17'
        }

        It "Extracts CIDR from noisy strings containing other text at end" {
            $result = "221.159.119 Korea Scanner" | Format-IPAddressRange
            $result | Should -Be '221.159.119.0/24'
        }

        It "Returns an invalid input message for non-IP strings" {
            $result = "notanip" | Format-IPAddressRange
            $result | Should -Be 'Invalid Input: notanip'
        }

        It "Processes list of addresses from a text file" {
            # Create test data inside Pester's TestDrive
            $tdFile = Join-Path $TestDrive 'ip-list.txt'
            $linesToWrite = @(
                '168.195.0-3',
                '79.124.40.0',
                ' ',
                '192.241.128.0/17',
                '221.159.119 Korea Scanner',
                'notanip'
            )
            Set-Content -Path $tdFile -Value $linesToWrite -Force

            # Read raw lines (including whitespace-only); function should ignore whitespace-only inputs
            $lines = Get-Content -Path $tdFile -ErrorAction Stop

            $expected = @(
                '168.195.0.0/22',
                '79.124.40.0/24',
                '192.241.128.0/17',
                '221.159.119.0/24',
                'Invalid Input: notanip'
            )

            # Pass each line through the function, collect non-empty results for comparison
            $results = foreach ($l in $lines) { $out = $l | Format-IPAddressRange; if ($out -ne $null -and $out -ne '') { $out } }
            $results | Should -Be $expected
        }


    }

}
