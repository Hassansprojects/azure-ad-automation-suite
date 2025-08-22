param(
  [string]$ResourceGroup = "aadauto-rg",
  [string]$Location = "eastus",
  [string]$Env = "dev"
)

az group create -n $ResourceGroup -l $Location
az deployment group create -g $ResourceGroup -f deploy/bicep/main.bicep -p environmentName=$Env location=$Location

Write-Host "After deployment, set Automation variables:" -ForegroundColor Cyan
Write-Host " - KeyVaultUri = https://<your-kv-name>.vault.azure.net"
Write-Host " - ResourceGroup = $ResourceGroup"
