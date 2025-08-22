<#
.SYNOPSIS
  Assigns licenses based on Department using a KV JSON map or provided SKU.
.PARAMETER Department
.PARAMETER UserPrincipalName
.PARAMETER LicenseSkuId
#>
param(
  [string]$Department = "",
  [string]$UserPrincipalName = "",
  [string]$LicenseSkuId = ""
)
$ErrorActionPreference = "Stop"

Connect-MgGraph -Identity -NoWelcome -Scopes "User.ReadWrite.All,Directory.ReadWrite.All"

function Get-LicenseMap {
  # Try to read KeyVaultUri Automation variable and secret 'LicenseSkuMap' (JSON)
  try {
    $kvUrl = Get-AutomationVariable -Name "KeyVaultUri"
    if (-not $kvUrl) { return $null }
    $tokenResp = Invoke-RestMethod -Headers @{ "X-IDENTITY-HEADER" = $env:IDENTITY_HEADER } -Uri "$env:IDENTITY_ENDPOINT?resource=https://vault.azure.net&api-version=2019-08-01"
    $token = $tokenResp.access_token
    $secret = Invoke-RestMethod -Headers @{ Authorization = "Bearer $token" } -Uri "$kvUrl/secrets/LicenseSkuMap?api-version=7.3"
    return ($secret.value | ConvertFrom-Json)
  } catch { return $null }
}

$map = Get-LicenseMap

if ($UserPrincipalName) {
  $user = Get-MgUser -UserId $UserPrincipalName -Property Id,Department
  if (-not $user) { throw "User not found: $UserPrincipalName" }
  $dept = if ($Department) { $Department } else { $user.Department }
  if ($LicenseSkuId) {
    $assign = @{ addLicenses=@(@{skuId=$LicenseSkuId}); removeLicenses=@() }
    Set-MgUserLicense -UserId $user.Id -BodyParameter $assign | Out-Null
    Write-Output "Assigned $LicenseSkuId to $UserPrincipalName"
    return
  }
  if ($map -and $dept -and $map.$dept) {
    foreach ($sku in $map.$dept) {
      $assign = @{ addLicenses=@(@{skuId=$sku}); removeLicenses=@() }
      Set-MgUserLicense -UserId $user.Id -BodyParameter $assign | Out-Null
      Write-Output "Assigned $sku to $UserPrincipalName (dept: $dept)"
    }
  } else {
    Write-Warning "No mapping found for department '$dept'"
  }
} else {
  Write-Output "No user provided; nothing to do."
}
