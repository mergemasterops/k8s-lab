provider "aws" {
  region = "us-east-1" 
}

resource "aws_vpc" "k8s_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "k8s-persistent-vpc" }
}

resource "aws_subnet" "k8s_subnet" {
  vpc_id                  = aws_vpc.k8s_vpc.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  tags                 = { Name = "k8s-public-subnet" }
}

resource "aws_internet_gateway" "igw" { 
  vpc_id = aws_vpc.k8s_vpc.id 
}

resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.k8s_vpc.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.k8s_subnet.id
  route_table_id = aws_route_table.rt.id
}

resource "aws_security_group" "k8s_sg" {
  name        = "k8s-cluster-sg"
  vpc_id      = aws_vpc.k8s_vpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["10.0.0.0/16"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_role" "k8s_ssm_role" {
  name = "k8s-ssm-token-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "://amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "ssm_policy" {
  name = "k8s-ssm-policy"
  role = aws_iam_role.k8s_ssm_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ssm:PutParameter", "ssm:GetParameter"]
        Resource = "arn:aws:ssm:*:*:parameter/k8s/*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "k8s_profile" {
  name = "k8s-ssm-profile"
  role = aws_iam_role.k8s_ssm_role.name
}

resource "aws_eip" "master_eip" {
  domain = "vpc"
}

output "subnet_id"         { value = aws_subnet.k8s_subnet.id }
output "security_group_id" { value = aws_security_group.k8s_sg.id }
output "iam_profile"       { value = aws_iam_instance_profile.k8s_profile.name }
output "eip_alloc_id"      { value = aws_eip.master_eip.id }
output "master_static_ip"  { value = aws_eip.master_eip.public_ip }
