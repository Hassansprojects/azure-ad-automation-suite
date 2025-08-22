# Logic App Endpoints

- **Onboarding HTTP endpoint**: created by `deploy/bicep/main.bicep`.
- After deployment, open the Logic App blade → **Workflow settings** → **'When an HTTP request is received'** to copy the URL with SAS token.
- POST sample:
```http
POST /... HTTP/1.1
Content-Type: application/json

{
  "FirstName": "Ava",
  "LastName": "Lopez",
  "UserPrincipalName": "ava.lopez@contoso.com",
  "Department": "IT",
  "JobTitle": "SysAdmin",
  "ManagerUPN": "j.smith@contoso.com",
  "LicenseSkuId": "ENTERPRISEPREMIUM"
}
```
