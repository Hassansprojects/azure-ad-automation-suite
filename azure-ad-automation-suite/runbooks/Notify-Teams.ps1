<#
.SYNOPSIS
  Sends a simple Teams message via Incoming Webhook (URL stored in Key Vault as 'TeamsWebhookUrl').
.PARAMETER Text
#>
param([Parameter(Mandatory=$true)][string]$Text)
$ErrorActionPreference = "Stop"

$kvUrl = Get-AutomationVariable -Name "KeyVaultUri"
if (-not $kvUrl) { throw "Automation variable 'KeyVaultUri' not set." }

$tokenResp = Invoke-RestMethod -Headers @{ "X-IDENTITY-HEADER" = $env:IDENTITY_HEADER } -Uri "$env:IDENTITY_ENDPOINT?resource=https://vault.azure.net&api-version=2019-08-01"
$token = $tokenResp.access_token
$secret = Invoke-RestMethod -Headers @{ Authorization = "Bearer $token" } -Uri "$kvUrl/secrets/TeamsWebhookUrl?api-version=7.3"
$webhook = $secret.value
if (-not $webhook) { throw "Teams webhook not found in Key Vault" }

Invoke-RestMethod -Method POST -Uri $webhook -ContentType "application/json" -Body (@{{text=$Text}} | ConvertTo-Json)
