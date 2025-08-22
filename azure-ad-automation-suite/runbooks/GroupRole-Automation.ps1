<#
.SYNOPSIS
  Adds a user to groups and/or assigns Azure RBAC role to a principal at a given scope.
.PARAMETER UserPrincipalName
.PARAMETER Groups
.PARAMETER RoleDefinitionName
.PARAMETER Scope
#>
param(
  [string]$UserPrincipalName = "",
  [string[]]$Groups = @(),
  [string]$RoleDefinitionName = "",
  [string]$Scope = ""
)
$ErrorActionPreference = "Stop"

Connect-MgGraph -Identity -NoWelcome -Scopes "User.ReadWrite.All,Group.ReadWrite.All,Directory.ReadWrite.All"

$user = $null
if ($UserPrincipalName) { $user = Get-MgUser -UserId $UserPrincipalName -Property Id,DisplayName }
if ($user -and $Groups.Count -gt 0) {
  foreach ($g in $Groups) {
    $grp = Get-MgGroup -Filter "displayName eq '$g'"
    if ($grp) {
      $gid = $grp.Value[0].Id
      New-MgGroupMemberByRef -GroupId $gid -OdataId "https://graph.microsoft.com/v1.0/directoryObjects/$($user.Id)"
      Write-Output "Added $($user.DisplayName) to $g"
    } else { Write-Warning "Group not found: $g" }
  }
}

if ($RoleDefinitionName -and $Scope) {
  # Assign Azure RBAC role using Az module. Scope example: /subscriptions/{subId}/resourceGroups/{rg}
  Connect-AzAccount -Identity | Out-Null
  $role = Get-AzRoleDefinition -Name $RoleDefinitionName
  if (-not $role) { throw "RoleDefinition not found: $RoleDefinitionName" }
  $principalId = if ($user) { $user.Id } else { throw "No principal to assign role to." }
  New-AzRoleAssignment -ObjectId $principalId -RoleDefinitionName $RoleDefinitionName -Scope $Scope -ErrorAction Stop | Out-Null
  Write-Output "Assigned RBAC role '$RoleDefinitionName' at scope '$Scope' to $UserPrincipalName"
}
