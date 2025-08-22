# Azure AD Automation Suite (Enterprise Edition)

**Tagline:** Enterprise-grade identity automation with zero-touch provisioning, real-time monitoring, and self-healing workflows.

## What’s included
- **Bicep/ARM** to deploy: Resource Group scoped resources (Automation Account, Key Vault, Log Analytics, Storage), Logic Apps (Consumption), and diagnostic settings.
- **Automation Runbooks (PowerShell)** for onboarding, offboarding, license management, role/group automation, license reclamation, backups, and Teams notifications.
- **Logic App** to accept new-hire payloads via HTTP and schedule nightly license reclamation.
- **KQL queries** for dashboards (Power BI / Azure Monitor).
- **Teams Adaptive Cards** for approvals and notifications.
- **GitHub Actions** CI/CD pipeline to deploy infrastructure.
- **Docs** with architecture, prerequisites, and quickstart.
- **Sample Data** CSV to test onboarding.

> **Note:** Some Azure AD/Entra objects require **tenant-level permissions and admin consent**. This suite assumes you’ll enable a **Managed Identity** for the Automation Account and grant Microsoft Graph permissions (Directory.ReadWrite.All, Group.ReadWrite.All, User.ReadWrite.All, AuditLog.Read.All, Reports.Read.All).

## Quickstart
1. **Create a resource group** (or choose an existing one):
   ```bash
   az group create -n aadauto-rg -l eastus
   ```
2. **Deploy the Bicep template**:
   ```bash
   az deployment group create -g aadauto-rg -f deploy/bicep/main.bicep -p environmentName=dev location=eastus
   ```
3. **Grant permissions** to the **Automation Account Managed Identity**:
   - Microsoft Graph app roles: `Directory.ReadWrite.All`, `User.ReadWrite.All`, `Group.ReadWrite.All`, `AuditLog.Read.All`, `Reports.Read.All`.
   - Azure RBAC (if you plan to assign subscriptions/resource roles via runbook): at least `User Access Administrator` on target scopes.
4. **Import modules** (the template will attempt to add modules; verify versions in the Automation Account):
   - `Microsoft.Graph.*` (Authentication, Users, Groups, Identity.SignIns)
   - `Az.Accounts`, `Az.KeyVault`, `Az.Resources`, `Az.Storage`
5. **Configure Key Vault secrets**:
   - `TeamsWebhookUrl` (optional if using Teams incoming webhook)
   - `LicenseSkuMap` (JSON string mapping Department → SKU id list)
6. **Trigger onboarding**:
   - EITHER post JSON to the Logic App HTTP endpoint (see **docs/logicapp-endpoints.md**)
   - OR run the sample: `NewHire-Provision.ps1` with `data/new_hires.csv`
7. **Dashboards / Monitoring**:
   - Connect Entra sign-in logs to Log Analytics (see **docs/monitoring-setup.md**).

## Structure
```
deploy/bicep/           # infra as code
runbooks/               # PowerShell runbooks for Azure Automation
integrations/teams/     # Adaptive Cards JSON payloads
monitoring/kql/         # Kusto queries
scripts/                # helper scripts to deploy and test
data/                   # sample CSVs
docs/                   # guides + architecture
.github/workflows/      # CI/CD
```

## Legal
MIT License. No warranty; use at your own risk.
