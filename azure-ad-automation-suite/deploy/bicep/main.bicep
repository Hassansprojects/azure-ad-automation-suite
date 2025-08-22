
targetScope = 'resourceGroup'

@description('Environment name (e.g., dev, prod)')
param environmentName string = 'dev'

@description('Location for resources')
param location string = resourceGroup().location

@description('Automation account name')
param automationAccountName string = 'aadauto-${environmentName}'

@description('Log Analytics workspace name')
param lawName string = 'aadauto-law-${environmentName}'

@description('Storage account name (lowercase, 3-24 chars)')
param storageName string = 'aadautostg${uniqueString(resourceGroup().id)}'

@description('Key Vault name')
param kvName string = 'aadauto-kv-${environmentName}'

@description('Logic App workflow name (HTTP handler)')
param logicAppName string = 'aadauto-onboard-${environmentName}'

resource law 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: lawName
  location: location
  properties: {
    retentionInDays: 30
    features: {
      searchVersion: 1
    }
  }
}

resource stg 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    supportsHttpsTrafficOnly: true
  }
}

resource kv 'Microsoft.KeyVault/vaults@2023-02-01' = {
  name: kvName
  location: location
  properties: {
    enableRbacAuthorization: true
    tenantId: subscription().tenantId
    sku: {
      name: 'standard'
      family: 'A'
    }
    enabledForDeployment: true
    enabledForTemplateDeployment: true
  }
}

resource auto 'Microsoft.Automation/automationAccounts@2023-11-01' = {
  name: automationAccountName
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    sku: {
      name: 'Basic'
    }
    publicNetworkAccess: 'Enabled'
  }
}

resource logLink 'Microsoft.OperationalInsights/workspaces/linkedServices@2020-08-01' = {
  name: '${law.name}/Automation'
  properties: {
    resourceId: auto.id
  }
}

@description('Install Automation modules from gallery')
resource modules 'Microsoft.Automation/automationAccounts/modules@2023-11-01' = [ 
  {
    name: '${automationAccountName}/Az.Accounts'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Az.Accounts'
      }
    }
  }
  {
    name: '${automationAccountName}/Az.KeyVault'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Az.KeyVault'
      }
    }
  }
  {
    name: '${automationAccountName}/Az.Resources'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Az.Resources'
      }
    }
  }
  {
    name: '${automationAccountName}/Az.Storage'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Az.Storage'
      }
    }
  }
  {
    name: '${automationAccountName}/Microsoft.Graph.Authentication'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Microsoft.Graph.Authentication'
      }
    }
  }
  {
    name: '${automationAccountName}/Microsoft.Graph.Users'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Microsoft.Graph.Users'
      }
    }
  }
  {
    name: '${automationAccountName}/Microsoft.Graph.Groups'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Microsoft.Graph.Groups'
      }
    }
  }
  {
    name: '${automationAccountName}/Microsoft.Graph.Identity.SignIns'
    properties: {
      contentLink: {
        uri: 'https://www.powershellgallery.com/api/v2/package/Microsoft.Graph.Identity.SignIns'
      }
    }
  }
]

// Logic App (Consumption) with HTTP trigger to create Automation job
resource logicApp 'Microsoft.Logic/workflows@2019-05-01' = {
  name: logicAppName
  location: location
  properties: {
    definition: {
      '$schema': 'https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#'
      contentVersion: '1.0.0.0'
      parameters: {
        automationAccountName: {
          type: 'String'
          defaultValue: automationAccountName
        }
        resourceGroupName: {
          type: 'String'
          defaultValue: resourceGroup().name
        }
        runbookName: {
          type: 'String'
          defaultValue: 'NewHire-Provision'
        }
      }
      triggers: {
        manual: {
          type: 'Request'
          kind: 'Http'
          inputs: {
            method: 'POST'
            schema: {
              type: 'object'
              properties: {
                FirstName: { type: 'string' }
                LastName: { type: 'string' }
                UserPrincipalName: { type: 'string' }
                Department: { type: 'string' }
                JobTitle: { type: 'string' }
                ManagerUPN: { type: 'string' }
                LicenseSkuId: { type: 'string' }
              }
              required: ['FirstName','LastName','UserPrincipalName','Department']
            }
          }
        }
      }
      actions: {
        Create_job: {
          runAfter: {}
          type: 'ApiConnection'
          inputs: {
            host: {
              connection: {
                name: '@parameters(\'azure_automation_connection\')'
              }
            }
            method: 'post'
            path: '/subscriptions/@{workflow().subscriptionId}/resourceGroups/@{parameters(\'resourceGroupName\')}/providers/Microsoft.Automation/automationAccounts/@{parameters(\'automationAccountName\')}/createJob'
            queries: {
              apiVersion: '2015-10-31'
            }
            body: {
              properties: {
                runbook: {
                  name: '@parameters(\'runbookName\')'
                }
                parameters: {
                  FirstName: '@triggerBody()?[''FirstName'']'
                  LastName: '@triggerBody()?[''LastName'']'
                  UserPrincipalName: '@triggerBody()?[''UserPrincipalName'']'
                  Department: '@triggerBody()?[''Department'']'
                  JobTitle: '@triggerBody()?[''JobTitle'']'
                  ManagerUPN: '@triggerBody()?[''ManagerUPN'']'
                  LicenseSkuId: '@triggerBody()?[''LicenseSkuId'']'
                }
              }
            }
          }
        }
      }
      outputs: {}
    }
    parameters: {
      azure_automation_connection: {
        value: '@appsetting(\'azure_automation_connection\')'
      }
    }
  }
}

// Diagnostic settings for Key Vault to LAW
resource kvDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'send-to-law'
  scope: kv
  properties: {
    workspaceId: law.id
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
      }
    ]
  }
}
