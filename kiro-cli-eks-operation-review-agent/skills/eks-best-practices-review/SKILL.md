---
name: eks-best-practices-review
description: Comprehensive EKS operational review aligned with the AWS EKS Best Practices Guide. Covers Security, Reliability, Networking, Scalability, Cost Optimization, Cluster Upgrades, Karpenter, Auto Mode, and Workload Configuration. Generates MD + HTML reports.
---

## Report Formats

This skill produces: markdown, html

- **Markdown report**: Detailed findings per best-practices section with severity ratings, current state, recommendations, and implementation guidance.
- **HTML dashboard**: Interactive single-file report with tabs per best-practices category, severity filters, and executive summary.

## Service Info

- Best Practices Guide: https://docs.aws.amazon.com/eks/latest/best-practices/introduction.html
- MCP servers: eks-mcp (local, EKS-specific), k8s-mcp (local, multi-cluster K8s via kubeconfig), cloudwatch-mcp (local), aws-mcp, aws-docs-mcp, billing-mcp
- Output path: `~/Desktop/eks-operation-reviews/<account-id>/<cluster-name>/run_<YYYYMMDD_HHMMSS>/`

## Phase 0: User Input

Ask the user for:
1. **Account ID(s)** — one or more 12-digit AWS account IDs
2. **Regions** — specific regions or `all` (default scan: us-east-1, us-east-2, us-west-1, us-west-2, eu-west-1, eu-west-2, eu-central-1, ap-southeast-1, ap-northeast-1)
3. **Cluster names** — specific cluster names or `all`

Validate account ID format. Confirm parameters before starting.

## Phase 1: Discovery

### Step 1: List Clusters

**Use @aws-mcp with --region for discovery** (works for any region):
```
@aws-mcp: call_aws("aws eks list-clusters --region us-east-1")
@aws-mcp: call_aws("aws eks list-clusters --region us-east-2")
... (one per region requested)
```
Build mapping: `{cluster_name: region}`. Filter to user-requested clusters if not `all`.

### Step 2: Cluster Details

**EKS API data: use @aws-mcp with --region** (works for ALL regions):
```
@aws-mcp: call_aws("aws eks describe-cluster --name <cluster> --region <region>")
@aws-mcp: call_aws("aws eks list-nodegroups --cluster-name <cluster> --region <region>")
@aws-mcp: call_aws("aws eks describe-nodegroup --cluster-name <cluster> --nodegroup-name <ng> --region <region>")
@aws-mcp: call_aws("aws eks list-addons --cluster-name <cluster> --region <region>")
@aws-mcp: call_aws("aws eks describe-addon --cluster-name <cluster> --addon-name <addon> --region <region>")
```

**K8s-level data: use @eks-mcp ONLY if cluster is in the @eks-mcp configured region.**
If cluster is in a different region, note "K8s inspection unavailable" and skip K8s tools for that cluster.
Per nodegroup:
```
describe_eks_resource(resource_type="nodegroup", cluster_name=<name>, resource_name=<ng>)
```

Per EKS managed addon (get version, status, health):
```
describe_eks_resource(resource_type="addon", cluster_name=<name>, resource_name=<addon-name>)
```

For self-managed addons, list all Deployments and DaemonSets in kube-system to build full inventory:
```
list_k8s_resources(cluster_name, kind="Deployment", api_version="apps/v1", namespace="kube-system")
list_k8s_resources(cluster_name, kind="DaemonSet", api_version="apps/v1", namespace="kube-system")
```

Build an **Add-ons Inventory Table** with:
- Name, version (from addon describe or container image tag), type (EKS-managed / self-managed), status, health issues
- Flag: outdated versions, DEGRADED status, recommended add-ons missing (vpc-cni, coredns, kube-proxy, ebs-csi-driver, metrics-server)

### Step 3: Kubernetes Resources

**Preferred: Use @k8s-mcp** (kubernetes-mcp-server) — works across ALL regions via kubeconfig contexts.
First list contexts: `@k8s-mcp: configuration_contexts_list`

Per cluster (pass `context` parameter matching the cluster):
```
@k8s-mcp: resources_list(apiVersion="v1", kind="Namespace")
@k8s-mcp: resources_list(apiVersion="v1", kind="Node")
@k8s-mcp: resources_list(apiVersion="v1", kind="Pod", namespace="kube-system")
@k8s-mcp: resources_list(apiVersion="apps/v1", kind="Deployment")
@k8s-mcp: resources_list(apiVersion="apps/v1", kind="DaemonSet", namespace="kube-system")
@k8s-mcp: resources_list(apiVersion="apps/v1", kind="StatefulSet")
@k8s-mcp: resources_list(apiVersion="v1", kind="Service")
@k8s-mcp: resources_list(apiVersion="networking.k8s.io/v1", kind="NetworkPolicy")
@k8s-mcp: resources_list(apiVersion="autoscaling/v2", kind="HorizontalPodAutoscaler")
@k8s-mcp: resources_list(apiVersion="policy/v1", kind="PodDisruptionBudget")
@k8s-mcp: resources_list(apiVersion="storage.k8s.io/v1", kind="StorageClass")
@k8s-mcp: resources_list(apiVersion="v1", kind="PersistentVolumeClaim")
@k8s-mcp: resources_list(apiVersion="rbac.authorization.k8s.io/v1", kind="ClusterRoleBinding")
@k8s-mcp: resources_list(apiVersion="v1", kind="ResourceQuota")
@k8s-mcp: resources_list(apiVersion="v1", kind="LimitRange")
```

Deep inspection:
```
@k8s-mcp: resources_get(apiVersion="karpenter.sh/v1", kind="NodePool", name=<name>)
@k8s-mcp: resources_get(apiVersion="karpenter.k8s.aws/v1", kind="EC2NodeClass", name=<name>)
@k8s-mcp: resources_get(apiVersion="apps/v1", kind="Deployment", name=<name>, namespace=<ns>)
@k8s-mcp: resources_get(apiVersion="apps/v1", kind="DaemonSet", name="aws-node", namespace="kube-system")
@k8s-mcp: resources_get(apiVersion="v1", kind="ConfigMap", name="coredns", namespace="kube-system")
@k8s-mcp: pods_log(name=<pod>, namespace=<ns>)
@k8s-mcp: pods_top(namespace=<ns>)
@k8s-mcp: nodes_top
@k8s-mcp: events_list(namespace=<ns>)
```

**Fallback: @eks-mcp** — use for EKS-specific tools only (get_eks_insights, get_eks_vpc_config, get_cloudwatch_logs/metrics, search_eks_troubleshoot_guide, get_policies_for_role). Only works for clusters in its configured region.

### Step 4: AWS Infrastructure

Via @aws-mcp (call_aws):
```
aws ec2 describe-vpcs --vpc-ids <vpc-id>
aws ec2 describe-subnets --subnet-ids <subnet-ids>
aws ec2 describe-security-groups --group-ids <sg-ids>
aws ec2 describe-vpc-endpoints --filters Name=vpc-id,Values=<vpc-id>
aws ec2 describe-instances --filters Name=tag:eks:cluster-name,Values=<cluster> Name=instance-state-name,Values=running
aws iam get-role --role-name <cluster-role>
aws iam list-attached-role-policies --role-name <cluster-role>
aws ecr describe-repositories
aws cloudwatch describe-alarms
aws logs describe-log-groups --log-group-name-prefix /aws/eks/<cluster>
```

### Step 5: Observability Data — 7-Day Historical (MANDATORY — collect automatically, NEVER ask)

Via @cloudwatch-mcp and @eks-mcp, collect 7 days of historical data:

#### 5a: Container Insights Metrics (7 days, period=3600)
```
get_cloudwatch_metrics(cluster_name, metric_name="node_cpu_utilization", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="node_cpu_utilization", namespace="ContainerInsights", stat="Maximum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="node_memory_utilization", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="node_memory_utilization", namespace="ContainerInsights", stat="Maximum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="pod_cpu_utilization", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="pod_memory_utilization", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="node_filesystem_utilization", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="cluster_node_count", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="cluster_failed_node_count", namespace="ContainerInsights", stat="Maximum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="pod_number_of_container_restarts", namespace="ContainerInsights", stat="Sum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="node_number_of_running_pods", namespace="ContainerInsights", stat="Average", minutes=10080, period=3600)
```

#### 5b: EKS Control Plane Metrics (7 days, period=3600)
```
get_cloudwatch_metrics(cluster_name, metric_name="apiserver_request_total", namespace="AWS/EKS", stat="Sum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="apiserver_request_duration_seconds", namespace="AWS/EKS", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="apiserver_admission_webhook_rejection_count", namespace="AWS/EKS", stat="Sum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="apiserver_storage_objects", namespace="AWS/EKS", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="rest_client_requests_total", namespace="AWS/EKS", stat="Sum", minutes=10080, period=3600)
get_cloudwatch_metrics(cluster_name, metric_name="scheduler_pending_pods", namespace="AWS/EKS", stat="Maximum", minutes=10080, period=3600)
```

#### 5c: Control Plane Logs (7 days — sample recent errors)
```
get_cloudwatch_logs(resource_type="cluster", cluster_name=<name>, log_type="control-plane", minutes=10080, filter_pattern="ERROR", limit=100)
get_cloudwatch_logs(resource_type="cluster", cluster_name=<name>, log_type="control-plane", minutes=10080, filter_pattern="429", limit=50)
get_cloudwatch_logs(resource_type="cluster", cluster_name=<name>, log_type="control-plane", minutes=10080, filter_pattern="OOMKilled", limit=50)
get_cloudwatch_logs(resource_type="cluster", cluster_name=<name>, log_type="control-plane", minutes=10080, filter_pattern="FailedScheduling", limit=50)
get_cloudwatch_logs(resource_type="cluster", cluster_name=<name>, log_type="control-plane", minutes=10080, filter_pattern="Evicted", limit=50)
```

#### 5d: CloudTrail — EKS API Events (7 days)

Via @aws-mcp:
```
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventSource,AttributeValue=eks.amazonaws.com --start-time <7-days-ago> --end-time <now> --max-results 50
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventSource,AttributeValue=eks.amazonaws.com --start-time <7-days-ago> --end-time <now> --max-results 50 --lookup-attributes AttributeKey=EventName,AttributeValue=DeleteCluster
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventSource,AttributeValue=eks.amazonaws.com --start-time <7-days-ago> --end-time <now> --max-results 50 --lookup-attributes AttributeKey=EventName,AttributeValue=UpdateClusterConfig
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventSource,AttributeValue=eks.amazonaws.com --start-time <7-days-ago> --end-time <now> --max-results 50 --lookup-attributes AttributeKey=EventName,AttributeValue=UpdateNodegroupConfig
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventSource,AttributeValue=eks.amazonaws.com --start-time <7-days-ago> --end-time <now> --max-results 50 --lookup-attributes AttributeKey=EventName,AttributeValue=CreateAccessEntry
```

Also check for unauthorized/denied API calls:
```
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventSource,AttributeValue=eks.amazonaws.com --start-time <7-days-ago> --end-time <now> --max-results 50 --lookup-attributes AttributeKey=ReadOnly,AttributeValue=false
```

#### 5e: EC2 Node Metrics (7 days, period=3600)

Per node instance (from ec2 describe-instances):
```
get_cloudwatch_metrics(dimensions={"InstanceId": "<id>"}, metric_name="CPUUtilization", namespace="AWS/EC2", stat="Average", minutes=10080, period=3600)
get_cloudwatch_metrics(dimensions={"InstanceId": "<id>"}, metric_name="CPUUtilization", namespace="AWS/EC2", stat="Maximum", minutes=10080, period=3600)
get_cloudwatch_metrics(dimensions={"InstanceId": "<id>"}, metric_name="NetworkIn", namespace="AWS/EC2", stat="Sum", minutes=10080, period=3600)
get_cloudwatch_metrics(dimensions={"InstanceId": "<id>"}, metric_name="NetworkOut", namespace="AWS/EC2", stat="Sum", minutes=10080, period=3600)
get_cloudwatch_metrics(dimensions={"InstanceId": "<id>"}, metric_name="StatusCheckFailed", namespace="AWS/EC2", stat="Maximum", minutes=10080, period=3600)
```

### Step 5f: External Observability (if MCP servers enabled)

Check which optional observability MCP servers are available. For each enabled server, collect K8s/EKS metrics automatically:
- **@prometheus-mcp**: node CPU/memory, container restarts, CoreDNS rates, Karpenter node counts, unavailable replicas
- **@datadog-mcp**: kubernetes.cpu.usage, kubernetes.memory.usage, error logs, monitor status
- **@coralogix-mcp**: kubernetes error logs, active alerts
- **@elasticsearch-mcp / @opensearch-mcp**: kubernetes error logs, OOMKilled/CrashLoopBackOff/FailedScheduling events

Merge results into CW Metrics/Logs tabs and relevant finding sections.

### Step 6: Cost Data (MANDATORY — collect automatically, NEVER ask)

Try these approaches in order until one succeeds:

**Approach 1: @billing-mcp (preferred)**
First discover available tools from @billing-mcp, then call cost/usage tool:
- Time period: last 3 months, Granularity: MONTHLY, Metrics: UnblendedCost
- Filter: SERVICE = "Amazon Elastic Container Service for Kubernetes"
- Group by: USAGE_TYPE (call 1), REGION (call 2)
- Also get forecast if tool available: next 3 months

**Approach 2: @aws-mcp (fallback — MUST use --region us-east-1)**
```
aws ce get-cost-and-usage --region us-east-1 --time-period Start=<3mo-ago>,End=<today> --granularity MONTHLY --metrics UnblendedCost --filter '{"Dimensions":{"Key":"SERVICE","Values":["Amazon Elastic Container Service for Kubernetes"]}}' --group-by Type=DIMENSION,Key=USAGE_TYPE
aws ce get-cost-and-usage --region us-east-1 --time-period Start=<3mo-ago>,End=<today> --granularity MONTHLY --metrics UnblendedCost --filter '{"Dimensions":{"Key":"SERVICE","Values":["Amazon Elastic Container Service for Kubernetes"]}}' --group-by Type=DIMENSION,Key=REGION
```

**Approach 3: Smaller time windows (if 3-month query times out)**
Run 3 separate 1-month calls and merge results.

**If ALL fail**: Set costData={}, usageRaw={} and note "Cost data unavailable" in report. Do NOT block the review.

## Phase 2: Analysis

Analyze collected data against the 12 EKS Best Practices Guide sections. For each section, evaluate every applicable check and assign severity.

### Best Practices Sections (aligned with AWS docs)

#### 1. Security
- **IAM** (Ref: https://docs.aws.amazon.com/eks/latest/best-practices/identity-and-access-management.html):
  - Authentication mode: API (recommended) vs API_AND_CONFIG_MAP vs CONFIG_MAP (legacy)
  - Access Entries: review each principal's access policy, minimize AmazonEKSClusterAdminPolicy usage
  - aws-auth ConfigMap: still in use? → migrate to Access Entries. system:masters mappings? → HIGH
  - **EKS Pod Identity**: list associations, verify least-privilege roles, preferred over IRSA for new workloads
  - **IRSA**: check ServiceAccount annotations for eks.amazonaws.com/role-arn, OIDC provider configured, role policies
  - Cluster/node role policies: least-privilege, no admin/wildcard
  - RBAC: ClusterRoleBindings to cluster-admin minimized, no system:anonymous bindings, namespace-scoped roles
  - Regional STS endpoint used (not global sts.amazonaws.com)
  - Cluster creator admin permissions removed (bootstrapClusterCreatorAdminPermissions=false)
- **Pod Security**: Pod Security Standards/Admission enforcement, privileged containers
- **Runtime Security**: Read-only root filesystem, non-root containers, seccomp profiles
- **Network Security**: Network policies present, security groups for pods, VPC endpoints
- **Multi-tenancy**: Namespace isolation, RBAC per namespace, resource quotas
- **Detective Controls**: Audit logging enabled, CloudTrail EKS events, GuardDuty EKS
- **Infrastructure Security**: Private endpoint, IMDSv2 enforced, node AMI currency
- **Data Encryption**: KMS envelope encryption for secrets, EBS encryption, in-transit TLS
- **Compliance**: Tagging strategy, config rules, backup plans
- **Incident Response**: Logging completeness, alerting pipeline, runbooks
- **Image Security**: ECR scan-on-push, image pull policies, admission controllers

#### 2. Reliability
- **Applications**: Health probes (liveness/readiness/startup), graceful shutdown, PDBs, topology spread
- **Control Plane**: Version currency, logging enabled, insights status
- **Data Plane**: Multi-AZ distribution, managed node groups, auto-scaling configured

#### 3. Cluster Autoscaling — Karpenter
- NodePool/EC2NodeClass presence, consolidation policy, instance diversity, spot usage

#### 4. Cluster Autoscaling — Cluster Autoscaler
- Deployment present, expander strategy, scale-down settings, balance-similar-node-groups

#### 5. EKS Auto Mode
- Auto mode enabled, node pool configuration, disruption controls

#### 6. Networking
- VPC CNI version and config: ENABLE_PREFIX_DELEGATION, WARM_IP_TARGET, WARM_ENI_TARGET, MINIMUM_IP_TARGET, ENABLE_SUBNET_DISCOVERY, custom networking
- **VPC Size & IP Availability**: Per-subnet AvailableIpAddressCount from describe-subnets
  - CRITICAL if any subnet <50 IPs
  - HIGH if any subnet <20% of CIDR available
  - MEDIUM if total available IPs < 2x current node count
  - Check VPC CIDR size (/16 recommended for large clusters)
- Security groups for pods, load balancer controller version
- **CoreDNS**: replicas vs cluster size, dns-autoscaler/HPA config, dedicated nodepool, Corefile (cache TTL, prefer_udp), NodeLocalDNS, ndots config, monitoring
- VPC endpoints for ECR/S3/STS/CloudWatch Logs, NAT gateway redundancy (multi-AZ)
- VPC DNS resolver limits, ENA conntrack limits monitoring (ask customer)

#### 7. Scalability
- Control plane: API priority/fairness, watch bookmarks, CRD count
- Data plane: Node scaling headroom, instance type diversity
- Cluster services: CoreDNS replicas, metrics-server, addon versions
- Workloads: HPA configured, resource requests set, namespace quotas

#### 7a. Data Plane Scaling (scale-data-plane best practices)
Ref: https://docs.aws.amazon.com/eks/latest/best-practices/scale-data-plane.html

**Automatic Node Autoscaling**
- Check: Is Karpenter OR Cluster Autoscaler (with MNG) configured?
- Karpenter preferred for large-scale clusters (avoids 450-node-per-group quota)
- For CAS: verify MNG ASG scaling config (min < desired < max, not all equal)
- Severity: HIGH if no autoscaler configured

**Instance Type Diversity**
- Check: Are node groups / Karpenter NodePools using multiple instance types?
- Single instance type = capacity risk (region exhaustion)
- For CAS+MNG: multiple groups with similarly-sized instances (use ec2-instance-selector logic)
- For Karpenter: verify `karpenter.k8s.aws/instance-category` allows broad selection
- Severity: MEDIUM if single instance type, HIGH if single type + large cluster

**Node Sizing Strategy**
- Check: Are nodes large enough to reduce API server load? (fewer kubelets/DaemonSets)
- Prefer larger instances that can be fully utilized over many small ones
- Severity: LOW (informational recommendation)

**Consistent Node Sizes**
- Check: Are burstable T-series instances used for production workloads?
- T-series = inconsistent CPU performance, avoid for production
- For Karpenter: check if `karpenter.k8s.aws/instance-size` constraints are set
- For MNG: check if node groups use consistent instance families
- Severity: MEDIUM if T-series in production node groups

**Compute Efficiency (Karpenter)**
- Check: Is Karpenter consolidation enabled? (`consolidationPolicy: WhenEmptyOrUnderutilized`)
- Under-utilized nodes waste cost and capacity
- Severity: LOW if Karpenter present but consolidation not enabled

**AMI Update Automation**
- Check: Are nodes using EKS optimized AMI or Bottlerocket?
- For MNG: is AMI current with latest patch? (compare via SSM parameter)
- For Karpenter: auto-uses latest AMI — verify EC2NodeClass amiFamily set
- For self-managed: check AMI age, warn if >90 days old
- Severity: HIGH if AMI >90 days old, MEDIUM if not using EKS optimized/Bottlerocket

**Multiple EBS Volumes**
- Check: Do nodes have separate volumes for container state (/var/lib/containerd)?
- Single root volume = I/O exhaustion risk under load
- Check launch template for additionalVolumes or blockDeviceMappings
- Severity: MEDIUM for high-I/O workloads

**EBS Attach Limits**
- Check: Are instance types with low EBS attach limits used with EBS-heavy workloads?
- Cross-reference instance type EBS limits with PVC count per node
- Severity: MEDIUM if PVC-heavy workloads on low-attach-limit instances

**Disk Logging**
- Check: Is syslog disabled in favor of journald?
- Unnecessary disk logging wastes I/O and storage
- Severity: LOW (informational)

**Patching Strategy**
- Check: Is SSM Patch Manager configured for nodes? (ask customer)
- For Bottlerocket: is bottlerocket-update-operator deployed?
- Severity: MEDIUM if no patching strategy identified

#### 8. Cluster Upgrades
**Fetch EKS Upgrade Insights** (MANDATORY):
- `@eks-mcp: get_eks_insights(cluster_name, category="UPGRADE_READINESS")` or `@aws-mcp: aws eks list-insights --region`
- List ALL insights with status (PASSING/WARNING/ERROR), description, recommendations, affected resources
- Version currency (N-2 check), addon compatibility, deprecated API usage
- Node group update strategy, PDB coverage for safe drains, control plane vs data plane version skew

#### 9. Cost Optimization

**Resource Utilization Summary** — build from 7-day metrics:
| Metric | 7-Day Avg | 7-Day Max | Assessment |
| Node CPU | X% | X% | Under(<30%)/Optimal(30-70%)/Over(>70%) |
| Node Memory | X% | X% | Under(<40%)/Optimal(40-80%)/Over(>80%) |
| Pod CPU | X% | X% | Under(<10%)/Optimal(10-60%)/Over(>60%) |
| Pod Memory | X% | X% | Under(<20%)/Optimal(20-70%)/Over(>70%) |

**Specific Recommendations** (generate based on actual data):
1. Instance right-sizing: compare per-instance CPU/mem usage vs capacity, recommend specific type changes
2. Spot adoption: check NodePool capacity-type, calculate potential savings for stateless workloads
3. Graviton migration: identify x86 nodes where arm64 alternatives exist, estimate ~20% savings
4. Storage: gp2→gp3 migration, unused PV cleanup
5. Karpenter consolidation: WhenEmpty→WhenEmptyOrUnderutilized upgrade
6. Overprovisioning tuning: replica count vs scaling patterns
7. Cost allocation tags: missing tags = cannot attribute costs
8. Idle resources: 0-replica Deployments, orphaned PVCs
9. Savings Plans: recommend based on 3-month cost trend from @billing-mcp
10. Namespace quotas: prevent over-provisioning without accountability

#### 10. Windows Containers (if applicable)
- Windows node group configuration, gmsa setup, networking considerations

#### 11. Hybrid Deployments (if applicable)
- Remote node/pod CIDR configuration, connectivity validation

#### 12. AI/ML Workloads (if applicable)
- GPU node groups, device plugins, scheduling constraints, training job patterns

### Severity Ratings

- **CRITICAL**: Immediate risk to availability, security, or data. Fix now.
- **HIGH**: Significant gap. Address within days.
- **MEDIUM**: Notable improvement. Plan within weeks.
- **LOW**: Minor optimization. Address when convenient.
- **INFO**: Observation. No action required.

### Historical Data Analysis Thresholds (7-day window)

When analyzing the 7-day metrics and logs, apply these thresholds to generate findings:

**Container Insights Metrics:**
- node_cpu_utilization avg >70% → MEDIUM (right-size or add capacity)
- node_cpu_utilization max >90% → HIGH (CPU saturation risk)
- node_memory_utilization avg >80% → MEDIUM (memory pressure risk)
- node_memory_utilization max >95% → HIGH (OOM risk)
- node_filesystem_utilization avg >70% → MEDIUM (disk pressure)
- node_filesystem_utilization max >85% → HIGH (disk exhaustion risk)
- cluster_failed_node_count max >0 → HIGH (node failures detected in past week)
- pod_number_of_container_restarts sum >50 in 7d → MEDIUM (unstable pods)
- pod_number_of_container_restarts sum >200 in 7d → HIGH (widespread instability)
- pod_cpu_utilization avg <10% with high requests → MEDIUM (over-provisioned, cost waste)
- pod_memory_utilization avg <20% with high requests → MEDIUM (over-provisioned)

**EKS Control Plane Metrics:**
- apiserver_request_duration_seconds avg >1s → HIGH (API server latency)
- apiserver_admission_webhook_rejection_count sum >0 → MEDIUM (webhook rejections — check webhook configs)
- scheduler_pending_pods max >0 sustained → HIGH (scheduling failures — capacity or constraints)
- apiserver_storage_objects avg growing trend → MEDIUM (etcd growth — check for resource leaks)

**Control Plane Logs:**
- 429 (throttling) errors found → HIGH (API server throttling — reduce API call rate, check controllers)
- OOMKilled events found → HIGH (pods being OOM killed — increase memory limits)
- FailedScheduling events found → MEDIUM (insufficient resources or constraint issues)
- Evicted events found → HIGH (node pressure evictions — check node resources)
- ERROR count >100 in 7d → MEDIUM (elevated error rate — investigate root cause)

**CloudTrail Events:**
- DeleteCluster events → INFO (cluster deletion activity — verify intentional)
- UpdateClusterConfig events → INFO (configuration changes — audit trail)
- UpdateNodegroupConfig events → INFO (node group changes — audit trail)
- CreateAccessEntry events → MEDIUM (new access granted — verify authorized)
- Unauthorized/AccessDenied events → HIGH (potential security issue — investigate)
- High volume of write events from single principal → MEDIUM (unusual activity pattern)

**EC2 Node Metrics:**
- CPUUtilization avg >80% → MEDIUM (node hot — consider larger instance or more nodes)
- CPUUtilization max >95% → HIGH (CPU saturation)
- StatusCheckFailed max >0 → CRITICAL (hardware/system failure detected)
- Network spikes (>2x average) → INFO (traffic anomaly — correlate with events)

## Phase 3: Report Generation

### Output Files

**ALWAYS generate separate files per cluster** — never combine multiple clusters into one report.

Per cluster, generate 3 files:
1. `eks-<cluster>-<region>-report.md` — Full markdown report
2. `eks-<cluster>-<region>-dashboard.html` — Interactive HTML dashboard
3. `eks-<cluster>-<region>-raw.json` — Raw collected data

Output path: `~/Desktop/eks-operation-reviews/<account-id>/<cluster-name>/run_<YYYYMMDD_HHMMSS>/`

### Markdown Report Structure

```
# EKS Operational Review — <cluster-name>
Account: <id> | Region: <region> | Date: <date> | Version: <k8s-version>

## Executive Summary
- Cluster health scorecard
- Finding counts by severity
- Top 3 critical/high items

## AWS EKS Insights
- Automated recommendations from get_eks_insights

## Add-ons Inventory
| Add-on | Version | Type (EKS-managed/Self-managed) | Status | Health Issues |
- Include ALL add-ons: EKS managed + self-managed from kube-system
- Flag outdated versions, DEGRADED status, missing recommended add-ons

## Findings by Best Practices Section

### 1. Security
#### 1.1 IAM
| # | Finding | Severity | Current State | Recommendation |
#### 1.2 Pod Security
...
#### 1.11 Image Security

### 2. Reliability
#### 2.1 Applications
#### 2.2 Control Plane
#### 2.3 Data Plane

### 3. Karpenter
### 4. Cluster Autoscaler
### 5. EKS Auto Mode
### 6. Networking
### 7. Scalability
### 8. Cluster Upgrades
### 9. Cost Optimization
### 10. Windows Containers (if applicable)
### 11. Hybrid Deployments (if applicable)
### 12. AI/ML Workloads (if applicable)

## CloudWatch Metrics (7-Day)
| Metric | Category | 7-Day Avg | 7-Day Max | Status | Finding |
- Control Plane: apiserver_request_total, apiserver_request_duration_seconds, scheduler_pending_pods, webhook rejections
- Container Insights: node CPU/mem/disk, pod CPU/mem, failed nodes, container restarts
- EC2 Node: per-instance CPUUtilization, StatusCheckFailed

## CloudWatch Logs Analysis (7-Day)
| Pattern | Occurrences | Severity | Finding | Samples |
- ERROR, 429 (throttling), OOMKilled, FailedScheduling, Evicted

## CloudTrail — EKS API Events (7-Day)
- Event summary table (event name, count, read/write)
- Recent events detail (time, event, user, source IP, errors)
- Findings: AccessDenied events, configuration changes, unusual patterns

## Priority Matrix
| # | Finding | Severity | Section | Effort | Impact |

## Next Steps
### Immediate (CRITICAL/HIGH — 7 days)
### Short-term (MEDIUM — 30 days)
### Long-term (LOW — 90 days)

## Appendix
- Reference links to EKS Best Practices Guide sections
- Raw metrics summary
```

### HTML Dashboard

**🚨 ALWAYS use `eks-report-template.html`. NEVER generate HTML from scratch. NEVER simplify or reduce tabs.**

1. `fs_read` the template once at the start
2. For EACH cluster, copy the full template and replace placeholders:
   - `{{RAW_CLUSTERS}}`, `{{COST_DATA}}`, `{{USAGE_RAW}}`, `{{FINDINGS}}`, `{{RECOMMENDATIONS}}`
   - `{{ADDONS}}`, `{{UTILIZATION_SUMMARY}}`, `{{SUBNET_DATA}}`
   - `{{CW_METRICS}}`, `{{CW_LOGS}}`, `{{CLOUDTRAIL_EVENTS}}`
   - `{{ACCOUNT_ID}}`, `{{GENERATED_DATE}}`
3. For missing data, use `[]` or `{}` — template handles empty data gracefully
4. Write complete file in ONE `fs_write` call — never split the HTML structure
5. Every cluster dashboard MUST have ALL tabs (Summary, Clusters, Add-ons, Security, Reliability, Networking, Scaling, Upgrades, Cost, CW Metrics, CW Logs, CloudTrail, Priority Matrix, Next Steps)

After saving, auto-open:
```bash
open <path-to-dashboard.html>
```

## Known API Notes

- `list_eks_resources(resource_type="cluster")` returns names only — need describe for details
- Container Insights metrics only available if CloudWatch agent/addon installed
- `get_eks_insights` may return empty for some clusters — note as "No automated insights available"
- Node group health issues in describe response `.health.issues[]`
- For Karpenter: check for NodePool and EC2NodeClass CRDs via `list_api_versions`
- Cost Explorer always call from us-east-1 region (`--region us-east-1`) — it is a global service, other regions will fail
- Cost Explorer API frequently times out on 3-month queries — use @billing-mcp first, or split into 1-month windows
- @billing-mcp tool names must be discovered at runtime — list tools first before calling
