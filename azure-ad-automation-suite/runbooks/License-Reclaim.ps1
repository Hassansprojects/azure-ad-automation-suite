<#
.SYNOPSIS
  Finds accounts inactive for 30+ days and (optionally) removes licenses; posts a report.
.PARAMETER DryRun
#>
param([switch]$DryRun)
$ErrorActionPreference = "Stop"

Connect-MgGraph -Identity -NoWelcome -Scopes "User.Read.All,AuditLog.Read.All,Directory.ReadWrite.All"

$threshold = (Get-Date).AddDays(-30)
Write-Output "Scanning users inactive since $threshold ..."

# signInActivity requires specific permissions; ensure enabled.
$users = Get-MgUser -All -Property "id,displayName,userPrincipalName,signInActivity,accountEnabled" `
  | Where-Object {
      $_.AccountEnabled -eq $true -and $_.signInActivity.lastSignInDateTime -and
      (Get-Date $_.signInActivity.lastSignInDateTime) -lt $threshold
    }

$result = @()
foreach ($u in $users) {
  $licenses = (Get-MgUserLicenseDetail -UserId $u.Id)
  $licenseSkus = ($licenses | ForEach-Object { $_.SkuId })
  $result += [pscustomobject]@{
    DisplayName = $u.DisplayName
    UPN         = $u.UserPrincipalName
    LastSignIn  = $u.signInActivity.lastSignInDateTime
    LicenseCount= $licenseSkus.Count
  }
  if (-not $DryRun -and $licenseSkus.Count -gt 0) {
    $body = @{ addLicenses=@(); removeLicenses=$licenseSkus }
    Set-MgUserLicense -UserId $u.Id -BodyParameter $body | Out-Null
    Write-Output "Removed {0} licenses from {1}" -f $licenseSkus.Count, $u.UserPrincipalName
  }
}

# Post summary to Teams (optional)
try {
  $kvUrl = Get-AutomationVariable -Name "KeyVaultUri"
  $identityEndpoint = $env:IDENTITY_ENDPOINT
  $identityHeader = $env:IDENTITY_HEADER
  $tokenResp = Invoke-RestMethod -Headers @{ "X-IDENTITY-HEADER" = $identityHeader } -Uri "$identityEndpoint?resource=https://vault.azure.net&api-version=2019-08-01"
  $token = $tokenResp.access_token
  $secret = Invoke-RestMethod -Headers @{ Authorization = "Bearer $token" } -Uri "$kvUrl/secrets/TeamsWebhookUrl?api-version=7.3"
  $webhook = $secret.value
  if ($webhook) {
    $lines = ($result | Select-Object -First 10 | ForEach-Object { "- {0} ({1}) last sign-in: {2}" -f $_.DisplayName, $_.UPN, $_.LastSignIn })
    $text = "License Reclaim Report`n" + ($lines -join "`n")
    Invoke-RestMethod -Method POST -Uri $webhook -ContentType "application/json" -Body (@{{'text'=$text}} | ConvertTo-Json)
  }
} catch {}
