<#
.SYNOPSIS
    Gets bad password attempts
.DESCRIPTION
    Long description
.EXAMPLE
    PS C:\> Get-ADUserBadPasswords -StartTime (Get-Date).AddDays(-1) -Identity tonyb -DomainController DC0001
    Gets bad passwords for a user within the last day on DC DC0001
.EXAMPLE
    PS C:\> Get-ADUserBadPasswords -StartTime (Get-Date).AddDays(-1)
    Gets all bad passwords, by default it checks on the PDC if you don't specify a DC
.INPUTS
    Inputs (if any)
.OUTPUTS
    Output (if any)
.NOTES
    General notes
#>
Function Get-ADUserBadPasswords {
    [CmdletBinding(
        DefaultParameterSetName = 'All'
    )]
    Param (
        [Parameter(
            ValueFromPipeline = $true,
            ParameterSetName = 'ByUser'
        )]
        [Microsoft.ActiveDirectory.Management.ADUser]$Identity
        ,
        [string]$DomainController = (Get-ADDomain).PDCEmulator
        ,
        [datetime]$StartTime
        ,
        [datetime]$EndTime
    )
    Begin {
        $LogonType = @{
            '2' = 'Interactive'
            '3' = 'Network'
            '4' = 'Batch'
            '5' = 'Service'
            '7' = 'Unlock'
            '8' = 'Networkcleartext'
            '9' = 'NewCredentials'
            '10' = 'RemoteInteractive'
            '11' = 'CachedInteractive'
        }
        $filterHt = @{
            LogName = 'Security'
            ID = 4625
        }
        if ($PSBoundParameters.ContainsKey('StartTime')){
            $filterHt['StartTime'] = $StartTime
        }
        if ($PSBoundParameters.ContainsKey('EndTime')){
            $filterHt['EndTime'] = $EndTime
        }
        # Query the event log just once instead of for each user if using the pipeline
        $events = Get-WinEvent -ComputerName $DomainController -FilterHashtable $filterHt
    }
    Process {
        if ($PSBoundParameters.ContainsKey('Identity')){
            $user = Get-ADUser $Identity
            # Filter for the user
            $output = $events | Where-Object {$_.Properties[5].Value -eq $user.SamAccountName}
        } else {
            Write-Verbose "No User specified, returning all bad password attempts"
            $output = $events
        }
        foreach ($record in $output){
            [pscustomobject]@{
                TargetAccount = $record.properties.Value[5]
                LogonType = $LogonType["$($record.properties.Value[10])"]
                CallingComputer = $record.Properties.Value[13]
                IPAddress = $record.Properties.Value[19]
                TimeStamp = $record.TimeCreated
            }
        }
    }
    End{}
}