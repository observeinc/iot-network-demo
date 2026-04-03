# Trulieve Dispensary & Facility Network Health Demo

Simulates Trulieve's multi-facility network and application infrastructure sending telemetry into Observe. Deploys 8 facilities across Florida (dispensaries, cultivation, distribution, HQ) with ~68 network devices and ~19 POS terminals on EKS. The Observe Agent DaemonSet auto-collects container stdout logs, Kubernetes metrics, and cluster metadata.

## Demo Scenario

A cluster of 3 Tampa-area dispensaries experiences WAN flapping caused by a Meraki MX firmware update. POS terminals behind affected gateways fail with payment timeouts. The investigation path follows business impact to root cause:

**Facility** (transactions failing) → **POS Terminal** (which ones?) → **Gateway Device** (what do they have in common?) → **Syslog Events** (what's happening on that device?) → **Firmware Version** (why?)

## Facilities

| ID | Name | Type | Region | Devices | POS | State |
|----|------|------|--------|---------|-----|-------|
| TPA-001 | Tampa Bay Dispensary | Dispensary | Tampa | 6 | 4 | **Degraded** |
| TPA-002 | Clearwater Dispensary | Dispensary | Tampa | 5 | 3 | **Degraded** |
| TPA-003 | St. Pete Dispensary | Dispensary | Tampa | 5 | 3 | **Degraded** |
| JAX-001 | Jacksonville Dispensary | Dispensary | Jacksonville | 8 | 5 | Healthy |
| MIA-001 | Miami Dispensary | Dispensary | Miami | 7 | 4 | Healthy |
| ORL-001 | Orlando Cultivation | Cultivation | Orlando | 15 | 0 | Healthy |
| TLH-001 | Tallahassee Distribution | Distribution | Tallahassee | 10 | 0 | Healthy |
| TPA-HQ | Tampa HQ | Corporate | Tampa | 12 | 0 | Healthy |

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.2
- Docker
- kubectl
- Helm 3
- Observe account with: Customer ID, Ingest token, API token

## Quick Start

1. Configure Terraform variables:
   ```bash
   cp terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform.tfvars with your Observe credentials
   ```

2. Deploy infrastructure and generators:
   ```bash
   ./scripts/setup-eks.sh
   ```

3. Provision Observe datasets and dashboards:
   ```bash
   cd terraform/observe
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your Observe API token
   terraform init && terraform apply
   ```

## Fault Injection

Update the ConfigMap to control which facilities are degraded:

```bash
# Trigger Tampa firmware WAN flap fault (default)
kubectl -n trulieve-demo create configmap fault-config \
  --from-literal=fault-state.json='{"degraded_facilities":["TPA-001","TPA-002","TPA-003"],"fault_mode":"firmware_wan_flap","affected_firmware":"v18.107","flap_interval_seconds":120,"affected_pos_pct":0.70}' \
  --dry-run=client -o yaml | kubectl apply -f -

# Clear all faults
kubectl -n trulieve-demo create configmap fault-config \
  --from-literal=fault-state.json='{"degraded_facilities":[],"fault_mode":"none","affected_firmware":"","flap_interval_seconds":0,"affected_pos_pct":0}' \
  --dry-run=client -o yaml | kubectl apply -f -
```

ConfigMap volume auto-updates pods within ~60 seconds (no restart needed).

## Teardown

```bash
./scripts/teardown.sh
```

## Estimated Cost

~$5.50/day: EKS control plane ($2.40) + 2x t3.medium nodes ($2.00) + NAT Gateway ($1.10)
