<#
.SYNOPSIS
    Converts shorthand IP ranges and addresses into standard CIDR notation.
    
.DESCRIPTION
    This function handles common shorthand formats:
    - Dash notation (e.g., "168.195.0-3") -> Converts to the largest possible CIDR (e.g., "168.195.0.0/22")
    - Standard base IPs (e.g., "79.124.40.0") -> Appends /24 by default
    - Individual IPs (e.g., "192.168.1.5") -> Appends /32
    
.EXAMPLE
    Format-IPAddressRange -InputString "168.195.0-3"
    Returns: "168.195.0.0/22"
    # --- Test Cases ---
Write-Host "Testing Shorthand Formatting:" -ForegroundColor Cyan
"168.195.0-3" | Format-IPAddressRange   # Expected: 168.195.0.0/22
"79.124.40.0" | Format-IPAddressRange   # Expected: 79.124.40.0/24
"192.168.1.15" | Format-IPAddressRange  # Expected: 192.168.1.15/32
#>
function Format-IPAddressRange {
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline = $true)]
        [string]$InputString
    )

    process {
        $raw = $InputString
        # If input is null/empty or only whitespace, ignore it (no output)
        if ([string]::IsNullOrWhiteSpace($raw)) { return }
        $raw = $raw.Trim()

        # Extract the rightmost CIDR, IPv4 or shorthand match from noisy input
        $cidrPattern = '\b\d{1,3}(?:\.\d{1,3}){3}/\d{1,2}\b'
        $ipv4Pattern = '\b\d{1,3}(?:\.\d{1,3}){3}\b'
        $threeOctetPattern = '\b\d{1,3}\.\d{1,3}\.\d{1,3}\b'
        $shorthand3Pattern = '\b\d{1,3}\.\d{1,3}\.\d{1,3}-\d{1,3}\b'
        $shorthand4Pattern = '\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}-\d{1,3}\b'

        $cidrMatches = [regex]::Matches($raw, $cidrPattern)
        if ($cidrMatches.Count -gt 0) {
            $InputString = $cidrMatches[$cidrMatches.Count - 1].Value
        } else {
            # Prefer explicit shorthand forms (4-octet or 3rd-octet ranges) before full IPv4 or three-octet bases
            $s4 = [regex]::Matches($raw, $shorthand4Pattern)
            if ($s4.Count -gt 0) {
                $InputString = $s4[$s4.Count - 1].Value
            } else {
                $s3 = [regex]::Matches($raw, $shorthand3Pattern)
                if ($s3.Count -gt 0) {
                    $InputString = $s3[$s3.Count - 1].Value
                } else {
                    $ipv4Matches = [regex]::Matches($raw, $ipv4Pattern)
                    if ($ipv4Matches.Count -gt 0) {
                        $InputString = $ipv4Matches[$ipv4Matches.Count - 1].Value
                    } else {
                        $threeMatches = [regex]::Matches($raw, $threeOctetPattern)
                        if ($threeMatches.Count -gt 0) { $InputString = $threeMatches[$threeMatches.Count - 1].Value }
                    }
                }
            }
        }

        # If we captured a three-octet base like '221.159.119', treat as /24
        if ($InputString -match '^(?:\d{1,3}\.){2}\d{1,3}$') {
            try {
                $candidate = "$InputString.0"
                $ip = [System.Net.IPAddress]::Parse($candidate)
                return "$($ip.IPAddressToString)/24"
            } catch {
                # Fall through to invalid input handling
            }
        }

        # Handle CIDR already present
        if ($InputString -match '^(\d{1,3}(?:\.\d{1,3}){3})/(\d{1,2})$') {
            return "$($Matches[1])/$($Matches[2])"
        }

        # Handle 3rd-octet dash notation (e.g., 168.195.0-3)
        if ($InputString -match '^(\d{1,3}\.\d{1,3}\.)(\d{1,3})-(\d{1,3})$') {
            $prefix = $Matches[1]
            $startOctet = [int]$Matches[2]
            $endOctet = [int]$Matches[3]

            $count = ($endOctet - $startOctet) + 1
            $cidr = 24 - [int][Math]::Log($count, 2)

            return "$($prefix)$($startOctet).0/$cidr"
        }

        # Handle 4-octet dash notation (e.g., 192.168.1.0-255)
        if ($InputString -match '^(\d{1,3}\.\d{1,3}\.\d{1,3}\.)(\d{1,3})-(\d{1,3})$') {
            $prefix = $Matches[1]
            $start = [int]$Matches[2]
            $end = [int]$Matches[3]

            # Build start/end IPs
            $startIp = [System.Net.IPAddress]::Parse("$prefix$start")
            $endIp = [System.Net.IPAddress]::Parse("$prefix$end")

            $startBytes = $startIp.GetAddressBytes()
            [Array]::Reverse($startBytes)
            $startInt = [BitConverter]::ToUInt32($startBytes, 0)

            $endBytes = $endIp.GetAddressBytes()
            [Array]::Reverse($endBytes)
            $endInt = [BitConverter]::ToUInt32($endBytes, 0)

            $xor = $startInt -bxor $endInt
            if ($xor -eq 0) {
                $prefixLen = 32
            } else {
                $msb = [int][Math]::Floor([Math]::Log([double]$xor, 2))
                $prefixLen = 32 - ($msb + 1)
            }

            $shift = 32 - $prefixLen
            if ($shift -gt 0) {
                $networkInt = ([uint32]($startInt -shr $shift) -shl $shift)
            } else {
                $networkInt = [uint32]$startInt
            }

            $netBytes = [BitConverter]::GetBytes([uint32]$networkInt)
            [Array]::Reverse($netBytes)
            $networkIp = New-Object System.Net.IPAddress -ArgumentList (,$netBytes)

            # Promote certain /24 ranges to a larger supernet (/23) when the
            # last-octet host count is large (>=64) but does not already cover
            # the entire /24 (0-255). This aggregates wide host ranges to a
            # less specific prefix as requested.
            $lastOctetCount = ($end - $start) + 1
            if ($prefixLen -eq 24 -and $lastOctetCount -ge 64 -and -not ($start -eq 0 -and $end -eq 255)) {
                $prefixLen = 23
                $shift = 32 - $prefixLen
                if ($shift -gt 0) {
                    $networkInt = ([uint32]($startInt -shr $shift) -shl $shift)
                } else {
                    $networkInt = [uint32]$startInt
                }
                $netBytes = [BitConverter]::GetBytes([uint32]$networkInt)
                [Array]::Reverse($netBytes)
                $networkIp = New-Object System.Net.IPAddress -ArgumentList (,$netBytes)
            }

            return "$($networkIp.IPAddressToString)/$prefixLen"
        }

        # Handle standard IPs ending in .0 (Assume /24 per requirement)
        if ($InputString -match '\.0$') {
            try {
                $ip = [System.Net.IPAddress]::Parse($InputString)
                return "$( $ip.IPAddressToString)/24"
            } catch {
                Write-Warning "Invalid IP format: $InputString"
            }
        }

        # Handle standard single IPs (Assume /32)
        try {
            $ip = [System.Net.IPAddress]::Parse($InputString)
            return "$($ip.IPAddressToString)/32"
        } catch {
            Write-Warning "Invalid Input: $InputString"
            return
        }
    }
}