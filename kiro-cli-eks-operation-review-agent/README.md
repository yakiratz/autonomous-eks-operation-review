# EKS Operation Review — Kiro CLI Agent

A comprehensive Amazon EKS operational review agent for [Kiro CLI](https://kiro.dev/docs/cli/). Conducts best-practices assessments aligned with the [EKS Best Practices Guide](https://docs.aws.amazon.com/eks/latest/best-practices/introduction.html) and generates interactive HTML dashboards + Markdown reports per cluster.

## Prerequisites

- [Kiro CLI](https://kiro.dev/docs/cli/) installed
- AWS credentials configured (`~/.aws/credentials` or environment variables)
- [`uv`](https://docs.astral.sh/uv/) package manager (`pip install uv` or `brew install uv`)
- [`npm`](https://nodejs.org/) (for kubernetes-mcp-server)
- `kubeconfig` contexts for target clusters:
  ```bash
  aws eks update-kubeconfig --name <cluster> --region <region>
  ```

## Deploy

```bash
./deploy.sh
```

This installs:
- `~/.kiro/agents/eks-operation-review.json` — agent config
- `~/.kiroresources/agents/eks-operation-review/prompt.md` — agent instructions
- `~/.kiroresources/agents/eks-operation-review/eks-report-template.html` — HTML template
- `~/.kiroresources/agents/eks-operation-review/skills/eks-best-practices-review/SKILL.md` — skill definition

## Run

```bash
kiro-cli chat --agent eks-operation-review
```

Example prompts:
```
Review EKS clusters in account 123456789012, regions us-east-1 and us-east-2, all clusters
Review cluster prod in us-west-2
Audit all EKS clusters in all regions
```

## Output

Per cluster, generates 3 files in `~/Desktop/eks-operation-reviews/<account>/<cluster>/run_<timestamp>/`:

| File | Description |
|------|-------------|
| `eks-<cluster>-<region>-dashboard.html` | Interactive HTML dashboard (14 tabs) |
| `eks-<cluster>-<region>-report.md` | Full Markdown report |
| `eks-<cluster>-<region>-raw.json` | Raw collected data |

The HTML dashboard opens automatically in your browser after generation.

### HTML Dashboard Tabs

Summary · Cluster Info · Add-ons · Security · Reliability · Networking · Scaling · Upgrades · Cost · CW Metrics · CW Logs · CloudTrail · Priority Matrix · Next Steps

## MCP Servers

### Core (always enabled)

| Server | Package | Purpose |
|--------|---------|---------|
| `eks-mcp` | `awslabs.eks-mcp-server` | EKS insights, VPC config, CloudWatch, troubleshooting |
| `k8s-mcp` | `kubernetes-mcp-server` | K8s resources across all regions via kubeconfig |
| `aws-mcp` | `awslabs.aws-api-mcp-server` | AWS CLI (EC2, IAM, EKS API, CloudTrail) |
| `cloudwatch-mcp` | `awslabs.cloudwatch-mcp-server` | 7-day historical metrics and logs |
| `billing-mcp` | `awslabs.billing-cost-management-mcp-server` | Cost and usage data |
| `aws-docs-mcp` | `awslabs.aws-documentation-mcp-server` | Up-to-date best practices |

### Optional (disabled by default)

Enable in `eks-operation-review.json` by setting `"disabled": false` and filling in env vars:

| Server | Package | Enable when |
|--------|---------|-------------|
| `prometheus-mcp` | `awslabs.prometheus-mcp-server` | Customer uses Prometheus/AMP |
| `datadog-mcp` | Datadog MCP | Customer uses Datadog |
| `coralogix-mcp` | `@coralogix/mcp-server` | Customer uses Coralogix |
| `elasticsearch-mcp` | Elasticsearch MCP | Customer uses ELK stack |
| `opensearch-mcp` | `opensearch-mcp-server` | Customer uses OpenSearch |

## Multi-Region Support

- **K8s API access**: `k8s-mcp` uses kubeconfig contexts — works across all regions
- **EKS API access**: `aws-mcp` with `--region` flag — works for any region
- **EKS-specific tools** (insights, VPC config): `eks-mcp` — bound to `AWS_REGION` env var
- **CloudWatch**: `cloudwatch-mcp` — bound to `AWS_REGION` env var

For clusters outside the `eks-mcp` configured region, the agent collects EKS API data via `aws-mcp` and K8s data via `k8s-mcp`. EKS-specific tools (insights, VPC config) require re-running with the matching `AWS_REGION`.

## Files

```
├── eks-operation-review.json                  # Agent config (MCP servers, model, tools)
├── prompt.md                                  # Main agent instructions (workflow, checks, report format)
├── eks-report-template.html                   # HTML dashboard template (14 tabs, dark theme)
├── skills/eks-best-practices-review/
│   └── SKILL.md                               # Skill definition (phases, data collection, thresholds)
├── deploy.sh                                  # One-command deploy script
└── README.md                                  # This file
```

## Best Practices Sections

1. Security (IAM, Pod Identity, IRSA, RBAC, Pod Security, Network, Encryption)
2. Reliability (Probes, PDBs, TopologySpread, Multi-AZ)
3. Karpenter (NodePools, EC2NodeClasses, consolidation, disruption)
4. Cluster Autoscaler
5. EKS Auto Mode
6. Networking (VPC CNI, subnet IPs, CoreDNS, VPC endpoints)
7. Scalability + Data Plane Scaling
8. Cluster Upgrades (version currency, upgrade insights)
9. Cost Optimization (utilization, Spot, Graviton, right-sizing)
10–12. Windows / Hybrid / AI-ML (conditional)

## References

- [EKS Best Practices Guide](https://docs.aws.amazon.com/eks/latest/best-practices/introduction.html)
- [Kiro CLI Docs](https://kiro.dev/docs/cli/)
- [AWS MCP Servers](https://awslabs.github.io/mcp/)
- [kubernetes-mcp-server](https://github.com/containers/kubernetes-mcp-server)
