#Requires -Version 5.1
<#
.SYNOPSIS
    Execute PowerShell commands on remote servers via Invoke-Command.
.PARAMETER Server
    Remote server hostname.
.PARAMETER ScriptBlock
    Inline PowerShell commands to execute remotely.
.PARAMETER FilePath
    Local .ps1 file to execute on the remote server.
.PARAMETER ArgumentList
    Arguments to pass to the script block or file.
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Server,

    [Parameter(Mandatory = $false)]
    [string]$ScriptBlock,

    [Parameter(Mandatory = $false)]
    [string]$FilePath,

    [Parameter(Mandatory = $false)]
    [object[]]$ArgumentList
)

$ErrorActionPreference = 'Stop'

if (-not $ScriptBlock -and -not $FilePath) {
    Write-Error "Provide either -ScriptBlock or -FilePath."
    exit 1
}

if ($FilePath -and -not (Test-Path $FilePath)) {
    Write-Error "File not found: $FilePath"
    exit 1
}

# --- Resolve credential via shared helper ---
$resolveScript = Join-Path $PSScriptRoot 'resolve-credential.ps1'
$cred = & $resolveScript -Server $Server

# --- Connect and execute ---
$sessionParams = @{ ComputerName = $Server }
if ($cred) { $sessionParams.Credential = $cred }

try {
    $session = New-PSSession @sessionParams
}
catch {
    Write-Error "Failed to connect to ${Server}: $($_.Exception.Message)"
    exit 1
}

try {
    $invokeParams = @{ Session = $session }

    if ($FilePath) {
        $invokeParams.FilePath = $FilePath
    }
    else {
        $invokeParams.ScriptBlock = [scriptblock]::Create($ScriptBlock)
    }

    if ($ArgumentList) {
        $invokeParams.ArgumentList = $ArgumentList
    }

    Invoke-Command @invokeParams
}
finally {
    Remove-PSSession $session -ErrorAction SilentlyContinue
}
