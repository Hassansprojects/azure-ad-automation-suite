# Monitoring Setup

1. **Send Entra sign-in logs to Log Analytics**:
   - Entra admin center → **Diagnostic settings** → send **Sign-in Logs**, **Audit Logs** to the Log Analytics workspace created by this deployment.
2. Import the KQL queries in `monitoring/kql/` into Azure Monitor Workbooks or Power BI.
3. (Optional) Connect the LAW to Microsoft Sentinel for incident management.
