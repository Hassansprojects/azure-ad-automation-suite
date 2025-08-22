<#
.SYNOPSIS
  Offboards a user: disable sign-in, remove licenses, move to Disabled group, revoke sessions.
.PARAMETER UserPrincipalName
#>
param(
  [Parameter(Mandatory=$true)][string]$UserPrincipalName
)
$ErrorActionPreference = "Stop"

Connect-MgGraph -Identity -NoWelcome -Scopes "User.ReadWrite.All,Group.ReadWrite.All,Directory.ReadWrite.All"

$user = Get-MgUser -UserId $UserPrincipalName -Property Id,DisplayName,AccountEnabled
if (-not $user) { throw "User not found: $UserPrincipalName" }

Write-Output "Disabling account sign-in..."
Update-MgUser -UserId $user.Id -AccountEnabled:$false

Write-Output "Revoking refresh tokens (sign out everywhere)..."
Revoke-MgUserSignInSession -UserId $user.Id | Out-Null

Write-Output "Removing licenses..."
$assign = @{
  addLicenses    = @()
  removeLicenses = @((Get-MgUserLicenseDetail -UserId $user.Id).SkuId)
}
Set-MgUserLicense -UserId $user.Id -BodyParameter $assign | Out-Null

Write-Output "Adding to 'Disabled Users' group (create if missing)..."
$grp = Get-MgGroup -Filter "displayName eq 'Disabled Users'"
if (-not $grp) {
  $grp = New-MgGroup -DisplayName "Disabled Users" -MailEnabled:$false -MailNickname "disabled-users" -SecurityEnabled:$true
} else { $grp = $grp.Value[0] }
New-MgGroupMemberByRef -GroupId $grp.Id -OdataId "https://graph.microsoft.com/v1.0/directoryObjects/$($user.Id)"

Write-Output "Offboarding complete for $($user.DisplayName)."
