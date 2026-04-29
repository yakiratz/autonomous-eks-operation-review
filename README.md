# EKS Operation Review

Comprehensive Amazon EKS operational review aligned with the [EKS Best Practices Guide](https://docs.aws.amazon.com/eks/latest/best-practices/introduction.html). Available as two deployment options:

| | Kiro CLI Agent | AWS DevOps Agent Skill |
|---|---|---|
| **Location** | `kiro-cli-eks-operation-review-agent/` | `aws-devops-agant-eks-operation-review-skill/` |
| **Output** | Interactive HTML dashboard + Markdown report + JSON per cluster | Chat artifact (Markdown) per cluster |
| **K8s Access** | Local MCP servers (eks-mcp, k8s-mcp) | Agent Space EKS integration (AmazonAIOpsAssistantPolicy) |
| **Observability** | CloudWatch + Prometheus/Datadog/Coralogix/Elastic MCP servers | CloudWatch + connected telemetry sources |
| **Cost Data** | Billing MCP + Cost Explorer CLI | Agent Space built-in |
| **Multi-region** | K8s-mcp (kubeconfig) + aws-mcp (--region) | Agent Space multi-account |
| **Best for** | TAMs/SAs running reviews from their laptop | Teams using DevOps Agent for ongoing operations |

## Best Practices Sections Covered

Both options analyze against the same 12 sections:

1. **Security** — IAM, Pod Identity, IRSA, RBAC, Pod Security, Network Security, Encryption, IMDSv2
2. **Reliability** — Probes, PDBs, TopologySpread, Multi-AZ, Auto-scaling
3. **Karpenter** — NodePools, EC2NodeClasses, consolidation, disruption, instance diversity
4. **Cluster Autoscaler** — Expander, scale-down, balance-similar-node-groups
5. **EKS Auto Mode** — Configuration, node pools, disruption controls
6. **Networking** — VPC CNI, subnet IP availability, CoreDNS, VPC endpoints, NAT
7. **Scalability** — Control plane, data plane scaling, instance types, AMI updates
8. **Cluster Upgrades** — Version currency, EKS upgrade insights, addon compatibility
9. **Cost Optimization** — Utilization analysis, Spot, Graviton, right-sizing, Karpenter cost review
10. **Windows Containers** (conditional)
11. **Hybrid Deployments** (conditional)
12. **AI/ML Workloads** (conditional)

---

## Option 1: Kiro CLI Agent

### Prerequisites

- [Kiro CLI](https://kiro.dev/docs/cli/) installed
- AWS credentials configured (`~/.aws/credentials` or env vars)
- `uv` package manager (`pip install uv` or `brew install uv`)
- `npm` (for kubernetes-mcp-server)
- `kubeconfig` contexts for target clusters (`aws eks update-kubeconfig --name <cluster> --region <region>`)

### Deploy

```bash
cd kiro-cli-eks-operation-review-agent
./deploy.sh
```

This copies:
- Agent config → `~/.kiro/agents/eks-operation-review.json`
- Prompt + SKILL + HTML template → `~/.kiroresources/agents/eks-operation-review/`

### Run

```bash
kiro-cli chat --agent eks-operation-review
```

Then tell the agent:
> Review EKS clusters in account 123456789012, regions us-east-1 and us-east-2, all clusters

### Output

Per cluster, generates 3 files in `~/Desktop/eks-operation-reviews/<account>/<cluster>/run_<timestamp>/`:
- `eks-<cluster>-<region>-dashboard.html` — Interactive HTML with 14 tabs
- `eks-<cluster>-<region>-report.md` — Full Markdown report
- `eks-<cluster>-<region>-raw.json` — Raw collected data

### MCP Servers Used

| Server | Package | Purpose |
|--------|---------|---------|
| eks-mcp | `awslabs.eks-mcp-server` | EKS insights, VPC config, CloudWatch, troubleshooting |
| k8s-mcp | `kubernetes-mcp-server` | K8s resources across all regions via kubeconfig |
| aws-mcp | `awslabs.aws-api-mcp-server` | AWS CLI (EC2, IAM, EKS API, CloudTrail) |
| cloudwatch-mcp | `awslabs.cloudwatch-mcp-server` | 7-day metrics and logs |
| billing-mcp | `awslabs.billing-cost-management-mcp-server` | Cost and usage data |
| aws-docs-mcp | `awslabs.aws-documentation-mcp-server` | Up-to-date best practices |

Optional (disabled by default — enable in agent JSON):
- `prometheus-mcp`, `datadog-mcp`, `coralogix-mcp`, `elasticsearch-mcp`, `opensearch-mcp`

### Files

```
kiro-cli-eks-operation-review-agent/
├── eks-operation-review.json              # Agent config (MCP servers, tools, model)
├── prompt.md                              # Main agent instructions
├── eks-report-template.html               # HTML dashboard template (14 tabs)
├── skills/eks-best-practices-review/
│   └── SKILL.md                           # Skill definition (phases, checks, thresholds)
└── deploy.sh                              # One-command deploy script
```

---

## Option 2: AWS DevOps Agent Skill

### Prerequisites

- [AWS DevOps Agent Space](https://docs.aws.amazon.com/devopsagent/latest/userguide/getting-started-with-aws-devops-agent-creating-an-agent-space.html) with target account configured
- EKS clusters with **EKS API authentication mode** enabled

### Setup EKS Access

For **each cluster** you want to review:

1. Find your Agent Space IAM role ARN:
   - Agent Space → **Capabilities** → **Cloud** → **Primary Source** → **Edit** → copy ARN

2. In the [EKS console](https://console.aws.amazon.com/eks), for each cluster:
   - **Access** tab → verify **Authentication mode** includes **EKS API**
   - **Create access entry** → paste Agent Space IAM role ARN
   - Attach **AmazonAIOpsAssistantPolicy** → scope: **Cluster**
   - **Create**

3. Verify: ask in Chat *"list pods in default namespace on cluster \<name\>"*

> Full guide: [AWS EKS access setup](https://docs.aws.amazon.com/devopsagent/latest/userguide/configuring-capabilities-for-aws-devops-agent-aws-eks-access-setup.html)

### Upload Skill

```bash
cd aws-devops-agant-eks-operation-review-skill
zip -r ../eks-operation-review-skill.zip SKILL.md references/ assets/
```

Then in the DevOps Agent Operator Web App:
1. **Skills** → **Add skill** → **Upload skill**
2. Upload `eks-operation-review-skill.zip`
3. Agent types: **Generic** + **On-demand**
4. **Upload**

### Use

In DevOps Agent Chat:
> "Run an EKS operational review for all clusters"
> "Review EKS cluster prod for best practices"
> "Audit EKS security and cost optimization"

The agent generates a report artifact per cluster: `eks-review-<cluster>-<YYYY-MM-DD>.md`

### Files

```
aws-devops-agant-eks-operation-review-skill/
├── SKILL.md                               # Main skill instructions
├── references/
│   ├── metrics-thresholds.md              # CloudWatch metrics thresholds
│   └── best-practices-checklist.md        # Best practices checklist
├── assets/                                # (reserved for diagrams)
└── README.md                              # Detailed setup guide
```

---

## References

- [EKS Best Practices Guide](https://docs.aws.amazon.com/eks/latest/best-practices/introduction.html)
- [AWS DevOps Agent Docs](https://docs.aws.amazon.com/devopsagent/latest/userguide/about-aws-devops-agent.html)
- [DevOps Agent Skills](https://docs.aws.amazon.com/devopsagent/latest/userguide/about-aws-devops-agent-devops-agent-skills.html)
- [Kiro CLI Docs](https://kiro.dev/docs/cli/)
- [AWS MCP Servers](https://awslabs.github.io/mcp/)
- [kubernetes-mcp-server](https://github.com/containers/kubernetes-mcp-server)
