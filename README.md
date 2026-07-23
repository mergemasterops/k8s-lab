# 📘 Beginners Reference: Free Tier Kubernetes Lab Automation

This document serves as your manual guide for understanding and running your AWS Kubernetes lab environment.

## Architecture Flow

```mermaid
flowchart LR
	Internet --> IGW[Internet Gateway]
	IGW --> Subnet[Public Subnet]
	Subnet --> Master[Control Plane EC2]
	Subnet --> Worker1[Worker EC2 1]
	Subnet --> Worker2[Worker EC2 2]
	Master --> EIP[Elastic IP]
	Master --> SSM[AWS Systems Manager Parameter]
	SSM --> Worker1
	SSM --> Worker2
```

The network configuration creates the VPC, public subnet, route table, security group, IAM instance profile, and Elastic IP. The compute configuration reads those outputs through Terraform remote state and launches one control-plane node plus two worker nodes.

## Deployment Flow

```mermaid
flowchart TD
	Start([Start]) --> NetworkInit[Initialize network Terraform]
	NetworkInit --> NetworkApply[Apply network layer]
	NetworkApply --> NetworkState[(Network Terraform state)]
	NetworkState --> ComputeInit[Initialize compute Terraform]
	ComputeInit --> ComputeApply[Apply compute layer]
	ComputeApply --> MasterInit[Initialize Kubernetes control plane]
	MasterInit --> PublishJoin[Publish worker join command to SSM]
	PublishJoin --> WorkerInit[Workers read join command]
	WorkerInit --> JoinCluster[Workers join Kubernetes cluster]
	JoinCluster --> Ready([Cluster ready])
```

## Destroy Flow

```mermaid
flowchart TD
	Start([Finish studying]) --> DestroyCompute[Destroy compute layer]
	DestroyCompute --> DestroyNetwork[Destroy network layer]
	DestroyNetwork --> Done([AWS resources removed])
```

## 🛠️ Operational Steps (Your Daily Routine)

### 1. Build the Network Layer (Do this ONCE)
```bash
cd network
terraform init
terraform apply -auto-approve
```

### 2. Launch your Cluster (Every time you want to study)
```bash
cd ../compute
# Open main.tf and update 'your-aws-key' with your actual AWS Keypair name!
terraform init
terraform apply -auto-approve
```

### 3. Connect to your Cluster
Look at your console output inside the `network` directory to see your static public IP address. Connect using:
```bash
ssh ubuntu@<YOUR_PERMANENT_IP>
```

### 4. Tear it Down (Every time you finish studying)
```bash
cd ../compute
terraform destroy -auto-approve
```
