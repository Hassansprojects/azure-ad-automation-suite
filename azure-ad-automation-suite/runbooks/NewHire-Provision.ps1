<#
.SYNOPSIS
  Creates a new Entra ID (Azure AD) user, assigns licenses, and adds groups/roles.
.DESCRIPTION
  Intended to run in Azure Automation with Managed Identity. Grants required Graph permissions to MI.
.PARAMETER FirstName
.PARAMETER LastName
.PARAMETER UserPrincipalName
.PARAMETER Department
.PARAMETER JobTitle
.PARAMETER ManagerUPN
.PARAMETER LicenseSkuId
#>
param(
  [Parameter(Mandatory=$true)][string]$FirstName,
  [Parameter(Mandatory=$true)][string]$LastName,
  [Parameter(Mandatory=$true)][string]$UserPrincipalName,
  [Parameter(Mandatory=$true)][string]$Department,
  [string]$JobTitle = "",
  [string]$ManagerUPN = "",
  [string]$LicenseSkuId = ""
)

$ErrorActionPreference = "Stop"

function Connect-GraphWithMI {
  try {
    Write-Output "Connecting to Microsoft Graph with Managed Identity..."
    Connect-MgGraph -Identity -NoWelcome -Scopes "User.ReadWrite.All,Group.ReadWrite.All,Directory.ReadWrite.All"
  } catch {
    throw "Failed to connect to Graph using Managed Identity. Ensure MI has proper app roles."
  }
}

function Get-DeptGroups {
  # TODO: Customize mapping. Could be stored in Key Vault secret 'DeptGroupMap' (JSON).
  $map = @{
    "IT"       = @("IT-General","All-Staff")
    "Finance"  = @("FIN-Read","All-Staff")
    "HR"       = @("HR-Confidential","All-Staff")
    "Default"  = @("All-Staff")
  }
  if ($map.ContainsKey($Department)) { return $map[$Department] } else { return $map["Default"] }
}

Connect-GraphWithMI

$displayName = "$FirstName $LastName"
$passwordProfile = @{
  ForceChangePasswordNextSignIn = $true
  Password = ([System.Web.Security.Membership]::GeneratePassword(16,3))
}

Write-Output "Creating user $displayName ($UserPrincipalName)..."
$newUser = New-MgUser -AccountEnabled:$true -DisplayName $displayName `
  -MailNickname ($UserPrincipalName.Split("@")[0]) `
  -UserPrincipalName $UserPrincipalName `
  -PasswordProfile $passwordProfile `
  -GivenName $FirstName -Surname $LastName `
  -Department $Department -JobTitle $JobTitle

Write-Output "User created: $($newUser.Id)"

if ($ManagerUPN) {
  try {
    $mgr = Get-MgUser -UserId $ManagerUPN
    if ($mgr) {
      Write-Output "Setting manager to $ManagerUPN"
      Set-MgUserManagerByRef -UserId $newUser.Id -OdataId "https://graph.microsoft.com/v1.0/users/$($mgr.Id)"
    }
  } catch { Write-Warning "Could not set manager: $_" }
}

# Assign License if provided
if ($LicenseSkuId -and $LicenseSkuId.Trim().Length -gt 0) {
  Write-Output "Assigning license $LicenseSkuId"
  $assign = @{
    addLicenses    = @(@{ skuId = $LicenseSkuId })
    removeLicenses = @()
  }
  Set-MgUserLicense -UserId $newUser.Id -BodyParameter $assign | Out-Null
}

# Add to groups based on Department mapping
$groups = Get-DeptGroups
foreach ($g in $groups) {
  try {
    $grp = Get-MgGroup -Filter "displayName eq '$g'"
    if ($grp) {
      Write-Output "Adding to group: $g"
      New-MgGroupMemberByRef -GroupId $grp.Value[0].Id -OdataId "https://graph.microsoft.com/v1.0/directoryObjects/$($newUser.Id)"
    } else {
      Write-Warning "Group not found: $g"
    }
  } catch { Write-Warning "Failed adding to $g : $_" }
}

# Send a Teams notification via Incoming Webhook (optional)
try {
  $kvSecretName = "TeamsWebhookUrl"
  Write-Output "Attempting Teams notification via Key Vault secret '$kvSecretName' (optional)..."
  # In Automation, use Managed Identity to access Key Vault via REST
  $identityEndpoint = $env:IDENTITY_ENDPOINT
  $identityHeader = $env:IDENTITY_HEADER
  if ($identityEndpoint -and $identityHeader) {
    $resource = "https://vault.azure.net"
    $tokenResp = Invoke-RestMethod -Method GET -Headers @{ "X-IDENTITY-HEADER" = $identityHeader } -Uri "$identityEndpoint?resource=$resource&api-version=2019-08-01"
    $token = $tokenResp.access_token

    $kvUrl = (Get-AutomationVariable -Name "KeyVaultUri")
    if (-not $kvUrl) { throw "Automation variable 'KeyVaultUri' not set. Create one with your KV URI." }
    $secret = Invoke-RestMethod -Method GET -Headers @{ "Authorization" = "Bearer $token" } -Uri "$kvUrl/secrets/$kvSecretName?api-version=7.3"
    $webhook = $secret.value
    if ($webhook) {
      $card = @{
        "@type"="MessageCard"; "@context"="https://schema.org/extensions"; "summary"="New Hire Provisioned";
        "themeColor"="0078D7"; "title"="✅ New Hire Provisioned";
        "sections"=@[ @{ "facts" = @(
          @{ "name"="Name"; "value"=$displayName },
          @{ "name"="UPN"; "value"=$UserPrincipalName },
          @{ "name"="Department"; "value"=$Department },
          @{ "name"="Job Title"; "value"=$JobTitle }
        ) } ]
      } | ConvertTo-Json -Depth 5
      Invoke-RestMethod -Method POST -ContentType "application/json" -Body $card -Uri $webhook | Out-Null
      Write-Output "Teams notification sent."
    }
  }
} catch { Write-Warning "Teams notification failed: $_" }

Write-Output "Provisioning complete for $displayName."
