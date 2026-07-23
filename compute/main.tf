provider "aws" {
  region = "us-east-1"
}

data "terraform_remote_state" "network" {
  backend = "local"
  config  = { path = "../network/terraform.tfstate" }
}

locals {
  base_bootstrap = <<-EOF
    #!/bin/bash
    sudo swapoff -a
    sudo sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

    cat <<EOT | sudo tee /etc/modules-load.d/k8s.conf
    overlay
    br_netfilter
    EOT

    sudo modprobe overlay
    sudo modprobe br_netfilter

    cat <<EOT | sudo tee /etc/sysctl.d/k8s.conf
    net.bridge.bridge-nf-call-iptables  = 1
    net.bridge.bridge-nf-call-ip6tables = 1
    net.ipv4.ip_forward                 = 1
    EOT

    sudo sysctl --system

    sudo apt-get update
    sudo apt-get install -y containerd unzip
    sudo mkdir -p /etc/containerd
    containerd config default | sudo tee /etc/containerd/config.toml
    sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml
    sudo systemctl restart containerd

    curl "https://amazonaws.com" -o "awscliv2.zip"
    unzip awscliv2.zip && sudo ./aws/install

    sudo apt-get update && sudo apt-get install -y apt-transport-https curl
    curl -fsSL https://k8s.io | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
    echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://k8s.io /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
    sudo apt-get update
    sudo apt-get install -y kubelet kubeadm kubectl
    sudo apt-mark hold kubelet kubeadm kubectl
  EOF
}

resource "aws_instance" "master" {
  ami                  = "ami-0fc5d935ebf8bc3bc" # Ubuntu 24.04 LTS
  instance_type        = "t2.micro"
  subnet_id            = data.terraform_remote_state.network.outputs.subnet_id
  vpc_security_group_ids = [data.terraform_remote_state.network.outputs.security_group_id]
  iam_instance_profile = data.terraform_remote_state.network.outputs.iam_profile
  key_name             = "your-aws-key" # <--- MAKE SURE TO CHANGE THIS

  user_data = <<-EOF
    ${local.base_bootstrap}
    sudo kubeadm init --ignore-preflight-errors=NumCPU,Mem --pod-network-cidr=192.168.0.0/16

    mkdir -p /home/ubuntu/.kube
    cp -i /etc/kubernetes/admin.conf /home/ubuntu/.kube/config
    chown ubuntu:ubuntu /home/ubuntu/.kube/config

    export KUBECONFIG=/etc/kubernetes/admin.conf
    kubectl create -f https://githubusercontent.com
    kubectl create -f https://githubusercontent.com

    JOIN_CMD=$(kubeadm token create --print-join-command)
    aws ssm put-parameter --name "/k8s/join_command" --value "$JOIN_CMD" --type "String" --overwrite --region us-east-1
  EOF

  tags = { Name = "k8s-master" }
}

resource "aws_instance" "workers" {
  count                = 2
  ami                  = "ami-0fc5d935ebf8bc3bc"
  instance_type        = "t2.micro"
  subnet_id            = data.terraform_remote_state.network.outputs.subnet_id
  vpc_security_group_ids = [data.terraform_remote_state.network.outputs.security_group_id]
  iam_instance_profile = data.terraform_remote_state.network.outputs.iam_profile
  key_name             = "your-aws-key" # <--- MAKE SURE TO CHANGE THIS

  user_data = <<-EOF
    ${local.base_bootstrap}
    JOIN_CMD=""
    while [ -z "$JOIN_CMD" ]; do
      sleep 15
      JOIN_CMD=$(aws ssm get-parameter --name "/k8s/join_command" --query "Parameter.Value" --output text --region us-east-1 2>/dev/null)
    done
    eval "sudo $JOIN_CMD --ignore-preflight-errors=NumCPU,Mem"
  EOF

  tags = { Name = "k8s-worker-${count.index}" }
}

resource "aws_eip_association" "master_link" {
  instance_id   = aws_instance.master.id
  allocation_id = data.terraform_remote_state.network.outputs.eip_alloc_id
}
