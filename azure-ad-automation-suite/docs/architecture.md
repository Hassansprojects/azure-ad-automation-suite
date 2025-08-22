# Architecture

```
[Input Sources: HR CSV • SharePoint • ServiceNow API]
                │
                ▼
        Logic App (HTTP)
                │ creates job
                ▼
     Azure Automation Runbooks
        │     │      │
   Graph  KV  Az*  Storage
    │      │   │       │
 Entra   Secrets  RBAC   Backups
    │
  Logs ─────────► Log Analytics ──► (KQL) ──► Power BI / Azure Monitor
                │
                └── Alerts/Incidents ─► (optional) Microsoft Sentinel
               
Teams (webhook/adaptive cards) ⇆ Notifications & Approvals

```

- **Managed Identity** everywhere for secrets and tokens.
- **Least privilege** roles + app roles for Graph.
- **IaC** with Bicep and CI/CD.
