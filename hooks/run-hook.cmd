<#
.SYNOPSIS
Cross-platform hook runner for agentmemory plugin.
.DESCRIPTION
Runs the appropriate hook script based on event type.
On Windows uses Git Bash, on macOS/Linux uses bash directly.
#>
param(
    [Parameter(Mandatory=$true)]
    [string]$Event,
    
    [Parameter(ValueFromRemainingArguments=$true)]
    [string[]]$Args
)

$ErrorActionPreference = 'SilentlyContinue'

# Detect OS and run appropriate shell
if ($IsWindows -or $env:OS -eq 'Windows_NT') {
    # Windows: try Git Bash first, fallback to WSL
    $bashPaths = @(
        'C:\Program Files\Git\bin\bash.exe',
        'C:\Program Files (x86)\Git\bin\bash.exe'
    )
    
    $bash = $null
    foreach ($path in $bashPaths) {
        if (Test-Path $path) {
            $bash = $path
            break
        }
    }
    
    if (-not $bash) {
        # Try wsl
        $wsl = Get-Command wsl -ErrorAction SilentlyContinue
        if ($wsl) {
            $bash = 'wsl bash'
        }
    }
    
    if (-not $bash) {
        Write-Error "No bash found. Install Git Bash or WSL."
        exit 1
    }
    
    $scriptPath = "$PSScriptRoot/run-hook"
    $argsString = $Args -join ' '
    if ($bash -eq 'wsl bash') {
        & wsl bash "$scriptPath" "$Event" $Args
    } else {
        & $bash "$scriptPath" "$Event" $Args
    }
} else {
    # macOS/Linux: run bash directly
    $scriptPath = "$PSScriptRoot/run-hook"
    & bash "$scriptPath" "$Event" $Args
}
