param(
  [Parameter(Mandatory = $true)][string]$SourcePath,
  [Parameter(Mandatory = $true)][string]$OutputPath
)

$ErrorActionPreference = 'Stop'
$source = Get-Content -Raw -LiteralPath $SourcePath
Add-Type -TypeDefinition $source -OutputAssembly $OutputPath -OutputType ConsoleApplication
if (-not (Test-Path -LiteralPath $OutputPath -PathType Leaf)) {
  throw "The wget shim was not created: $OutputPath"
}
