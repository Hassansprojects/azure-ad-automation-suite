<#
.SYNOPSIS
  Exports Users and Groups metadata to Storage (JSON).
.PARAMETER Container
.PARAMETER StorageAccountName
#>
param(
  [string]$StorageAccountName,
  [string]$Container = "aadauto-backups"
)
$ErrorActionPreference = "Stop"

Connect-MgGraph -Identity -NoWelcome -Scopes "User.Read.All,Group.Read.All,Directory.Read.All"
Connect-AzAccount -Identity | Out-Null

$rg = (Get-AutomationVariable -Name "ResourceGroup")
if (-not $rg) { throw "Automation variable 'ResourceGroup' not set." }

$sa = Get-AzStorageAccount -ResourceGroupName $rg -Name $StorageAccountName
$ctx = $sa.Context

$date = Get-Date -Format "yyyyMMdd-HHmmss"
$tmp = New-Item -ItemType Directory -Path "$env:TEMP\aadauto-$date" -Force

Write-Output "Exporting users and groups to $($tmp.FullName) ..."

(Get-MgUser -All -Property "id,displayName,mail,userPrincipalName,department,jobTitle") | ConvertTo-Json -Depth 5 | Out-File "$($tmp.FullName)\users.json" -Encoding utf8
(Get-MgGroup -All -Property "id,displayName,securityEnabled,mailEnabled") | ConvertTo-Json -Depth 5 | Out-File "$($tmp.FullName)\groups.json" -Encoding utf8

New-AzStorageContainer -Name $Container -Context $ctx -ErrorAction SilentlyContinue | Out-Null
Set-AzStorageBlobContent -File "$($tmp.FullName)\users.json" -Container $Container -Blob "users-$date.json" -Context $ctx -Force | Out-Null
Set-AzStorageBlobContent -File "$($tmp.FullName)\groups.json" -Container $Container -Blob "groups-$date.json" -Context $ctx -Force | Out-Null

Write-Output "Backup complete: storage://${StorageAccountName}/{Container}/users-{date}.json"
