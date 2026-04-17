// ============================================================================
// Azure Control Plane — top-level Bicep entrypoint
// ----------------------------------------------------------------------------
// Deploys: resource group scope — AKS (GPU + system node pools), Key Vault,
// Log Analytics, Application Insights, Container Registry, Managed Identity,
// Cosmos DB (MongoDB API), Service Bus.
// ============================================================================

targetScope = 'resourceGroup'

@description('Environment tag (dev, staging, prod).')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Azure region for all resources.')
param location string = resourceGroup().location

@description('Short workload identifier used for naming.')
@minLength(3)
@maxLength(10)
param workload string = 'algoinfra'

@description('AKS system node VM size.')
param aksSystemVmSize string = 'Standard_D4s_v5'

@description('AKS GPU node VM size.')
param aksGpuVmSize string = 'Standard_NC6s_v3'

var tags = {
  workload:    workload
  environment: environment
  managedBy:   'bicep'
  costCenter:  'research'
}

var nameSuffix = '${workload}-${environment}-${uniqueString(resourceGroup().id)}'

// ----------------------------------------------------------------------------
// Module: observability (Log Analytics + App Insights)
// ----------------------------------------------------------------------------
// module observability 'modules/observability.bicep' = {
//   name: 'observability'
//   params: { name: 'log-${nameSuffix}', location: location, tags: tags }
// }

// ----------------------------------------------------------------------------
// Module: identity + Key Vault
// ----------------------------------------------------------------------------
// module identity 'modules/identity.bicep'   = { ... }
// module keyvault 'modules/keyvault.bicep'  = { ... }

// ----------------------------------------------------------------------------
// Module: AKS (system + GPU node pools)
// ----------------------------------------------------------------------------
// module aks 'modules/aks.bicep' = {
//   name: 'aks'
//   params: {
//     clusterName:     'aks-${nameSuffix}'
//     location:        location
//     systemVmSize:    aksSystemVmSize
//     gpuVmSize:       aksGpuVmSize
//     logAnalyticsId:  observability.outputs.workspaceId
//     tags:            tags
//   }
// }

output nameSuffix string = nameSuffix
output tags object      = tags
