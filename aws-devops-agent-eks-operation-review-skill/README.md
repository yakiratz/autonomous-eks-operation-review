# EKS Operation Review — AWS DevOps Agent Skill

A comprehensive Amazon EKS operational review skill for [AWS DevOps Agent](https://docs.aws.amazon.com/devopsagent/latest/userguide/about-aws-devops-agent.html). Conducts best-practices assessments aligned with the [EKS Best Practices Guide](https://docs.aws.amazon.com/eks/latest/best-practices/introduction.html) and generates a shareable report artifact per cluster.

## What It Does

When activated via Chat, this skill instructs the DevOps Agent to:

1. Discover EKS clusters in the configured account/regions
2. Collect cluster configuration, K8s resources, node groups, add-ons, networking, security, and workloads
3. Collect 7-day historical CloudWatch metrics, logs, and CloudTrail events
4. Analyze against 12 EKS best practices sections (Security, Reliability, Networking, Scalability, Cost Optimization, Karpenter, Cluster Upgrades, etc.)
5. Generate a shareable report artifact per cluster named `eks-review-<cluster>-<YYYY-MM-DD>.md`

## Prerequisites

1. An [AWS DevOps Agent Space](https://docs.aws.amazon.com/devopsagent/latest/userguide/getting-started-with-aws-devops-agent-creating-an-agent-space.html) with the target AWS account configured as a cloud source
2. EKS clusters with **EKS API authentication mode** enabled (required for K8s API access)

## Setup

### Step 1: Connect Your EKS Clusters to the Agent Space

This grants the DevOps Agent read-only K8s API access to your clusters. Repeat for **each cluster** you want to review.

1. Find your Agent Space IAM role ARN:
   - Open your Agent Space → **Capabilities** → **Cloud** → **Primary Source** → **Edit**
   - Copy the **IAM role ARN**

2. In the [Amazon EKS console](https://console.aws.amazon.com/eks), for each cluster:
   - Go to the **Access** tab
   - Verify the **Authentication mode** includes **EKS API** (if not, update it — this cannot be reverted)
   - Click **Create access entry**
   - Paste the Agent Space IAM role ARN as the **IAM principal**
   - Click **Next**
   - Select the **AmazonAIOpsAssistantPolicy** access policy
   - Set access scope to **Cluster** (or specific namespaces if preferred)
   - Click **Add Policy** → **Next** → **Create**

3. Verify by asking the agent in Chat: *"list all pods in the default namespace on cluster \<name\>"*

> **Ref**: [AWS EKS access setup](https://docs.aws.amazon.com/devopsagent/latest/userguide/configuring-capabilities-for-aws-devops-agent-aws-eks-access-setup.html)

### Step 2: Upload the Skill

1. Package the skill (or use the pre-built zip):
   ```bash
   cd eks-operation-review-skill
   zip -r ../eks-operation-review-skill.zip SKILL.md references/ assets/
   ```

2. In the DevOps Agent Operator Web App:
   - Navigate to **Skills**
   - Click **Add skill** → **Upload skill**
   - Upload `eks-operation-review-skill.zip`
   - Select agent types: **Generic** and **On-demand**
   - Click **Upload**

### Step 3 (Optional): Connect Additional Observability Sources

For richer analysis, connect your observability tools:

| Tool | Setup Guide |
|------|------------|
| CloudWatch | Built-in (no setup needed) |
| Datadog | [Connecting Datadog](https://docs.aws.amazon.com/devopsagent/latest/userguide/connecting-telemetry-sources-connecting-datadog.html) |
| Dynatrace | [Connecting Dynatrace](https://docs.aws.amazon.com/devopsagent/latest/userguide/connecting-telemetry-sources-connecting-dynatrace.html) |
| New Relic | [Connecting New Relic](https://docs.aws.amazon.com/devopsagent/latest/userguide/connecting-telemetry-sources-connecting-new-relic.html) |
| Splunk | [Connecting Splunk](https://docs.aws.amazon.com/devopsagent/latest/userguide/connecting-telemetry-sources-connecting-splunk.html) |
| Custom MCP | [Connecting MCP Servers](https://docs.aws.amazon.com/devopsagent/latest/userguide/configuring-capabilities-for-aws-devops-agent-connecting-mcp-servers.html) |

## Usage

In the DevOps Agent Chat, use natural language:

```
"Run an EKS operational review for all clusters"
"Review my EKS cluster prod in us-east-1 for best practices"
"Audit EKS security and cost optimization"
"Generate an EKS best practices report for cluster genai-workshop"
```

The agent will:
- Collect all data automatically (no prompts for confirmation)
- Use K8s API first when available, AWS APIs as fallback
- Generate a report artifact per cluster in the artifact panel
- Artifact name: `eks-review-<cluster-name>-<YYYY-MM-DD>.md`

## Skill Contents

```
eks-operation-review-skill/
├── SKILL.md                                  # Main skill instructions
├── references/
│   ├── metrics-thresholds.md                 # CloudWatch metrics thresholds
│   └── best-practices-checklist.md           # Best practices checklist
└── assets/                                   # (reserved for diagrams)
```

## Best Practices Sections Covered

| # | Section | Reference |
|---|---------|-----------|
| 1 | Security (IAM, Pod Security, Network, Encryption, etc.) | [security.html](https://docs.aws.amazon.com/eks/latest/best-practices/security.html) |
| 2 | Reliability (Applications, Control Plane, Data Plane) | [reliability.html](https://docs.aws.amazon.com/eks/latest/best-practices/reliability.html) |
| 3 | Karpenter | [karpenter.html](https://docs.aws.amazon.com/eks/latest/best-practices/karpenter.html) |
| 4 | Cluster Autoscaler | [cas.html](https://docs.aws.amazon.com/eks/latest/best-practices/cas.html) |
| 5 | EKS Auto Mode | [automode.html](https://docs.aws.amazon.com/eks/latest/best-practices/automode.html) |
| 6 | Networking | [networking.html](https://docs.aws.amazon.com/eks/latest/best-practices/networking.html) |
| 7 | Scalability + Data Plane Scaling | [scalability.html](https://docs.aws.amazon.com/eks/latest/best-practices/scalability.html), [scale-data-plane.html](https://docs.aws.amazon.com/eks/latest/best-practices/scale-data-plane.html) |
| 8 | Cluster Upgrades | [cluster-upgrades.html](https://docs.aws.amazon.com/eks/latest/best-practices/cluster-upgrades.html) |
| 9 | Cost Optimization | [cost-opt.html](https://docs.aws.amazon.com/eks/latest/best-practices/cost-opt.html) |
| 10-12 | Windows / Hybrid / AI-ML (conditional) | |

## Severity Definitions

| Severity | Definition | SLA |
|----------|-----------|-----|
| CRITICAL | Immediate risk to availability, security, or data | 24-48 hours |
| HIGH | Significant gap | 1 week |
| MEDIUM | Notable improvement opportunity | 30 days |
| LOW | Minor optimization | When convenient |
| INFO | Observation | N/A |

## License

Internal use.
