#requires -Version 5.1
<#
.SYNOPSIS
    Build AutoFight once and run the established offline acceptance suites.
.DESCRIPTION
    The same command is used on a Windows development machine and in hosted CI.
    No game install, credentials, deployed addon, VMware, or other checkout is
    required. A failing native command terminates the validation immediately.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-CheckedDotnet {
    param(
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][string[]]$CommandArguments
    )

    Write-Host "`n=== $Label ==="
    & dotnet @CommandArguments
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "$Label failed (dotnet exit $exitCode)."
    }
}

if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or
    -not [Environment]::Is64BitProcess) {
    throw 'AutoFight offline acceptance requires an x64 Windows PowerShell process.'
}

# Use repository-relative paths even when invoked from outside the checkout.
# Running each test with --no-build avoids rebuilding shared assemblies in
# parallel or accidentally validating a different configuration.
Push-Location -LiteralPath (Join-Path $PSScriptRoot '..')
try {
    Invoke-CheckedDotnet -Label 'Pinned SDK' -CommandArguments @('--version')
    Invoke-CheckedDotnet -Label 'Release solution build' -CommandArguments @(
        'build', 'Rift.Automation.slnx', '-c', 'Release', '--nologo'
    )
    Invoke-CheckedDotnet -Label 'Core synthetic specs' -CommandArguments @(
        'run', '--no-build', '--project',
        'tests/Rift.Automation.Specs/Rift.Automation.Specs.csproj',
        '-c', 'Release', '--', 'selftest'
    )
    Invoke-CheckedDotnet -Label 'Windows synthetic specs' -CommandArguments @(
        'run', '--no-build', '--project',
        'tests/Rift.Automation.Windows.Specs/Rift.Automation.Windows.Specs.csproj',
        '-c', 'Release'
    )
    Invoke-CheckedDotnet -Label 'GuestReader synthetic specs' -CommandArguments @(
        'run', '--no-build', '--project',
        'tests/Rift.Automation.Guest.Specs/Rift.Automation.Guest.Specs.csproj',
        '-c', 'Release'
    )
    Invoke-CheckedDotnet -Label 'Nonshown WPF smoke' -CommandArguments @(
        'run', '--no-build', '--project',
        'src/Rift.Automation.Desktop/Rift.Automation.Desktop.csproj',
        '-c', 'Release', '--', '--smoke-test'
    )
    Write-Host 'PASS: all offline acceptance commands completed successfully.'
}
finally {
    Pop-Location
}
