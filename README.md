# 📘 Beginners Reference: Free Tier Kubernetes Lab Automation

This document serves as your manual guide for understanding and running your AWS Kubernetes lab environment.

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
