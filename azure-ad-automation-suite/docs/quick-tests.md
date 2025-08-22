# Quick Tests

- **CSV Onboarding**: Import `data/new_hires.csv` and run `NewHire-Provision.ps1` for each row via Start-AutomationRunbook or by calling the Logic App.
- **Offboarding**: Run `Offboard-User.ps1 -UserPrincipalName user@contoso.com`.
- **License Reclaim**: Run `License-Reclaim.ps1 -DryRun` first; review Teams report; then without `-DryRun`.
- **Backup**: Run `Backup-AAD.ps1 -StorageAccountName <name>` after setting Automation variable `ResourceGroup` to your RG name.
