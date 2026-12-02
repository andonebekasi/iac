# ==============================================================================
# Root Module AWS: Menggabungkan Module Network (Infra), Module IAM, & Compute
# ==============================================================================

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# 1. Infrastructure Layer (VPC, Subnets, Route Tables, Security Group)
module "network" {
  source = "./modules/network"

  name_prefix          = local.name_prefix
  vpc_cidr             = var.vpc_cidr
  availability_zones   = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
}

# 2. IAM / RBAC Layer (App Role, Instance Profile, Auditor Group, GitHub OIDC Role)
module "iam" {
  source = "./modules/iam"

  name_prefix        = local.name_prefix
  app_bucket_arn     = var.app_bucket_arn
  github_repo        = var.github_repo
  enable_github_oidc = var.enable_github_oidc
}

# 3. Compute Layer (EC2 yang menempel ke Subnet, Security Group, & IAM Instance Profile)
resource "aws_instance" "app" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = module.network.private_subnet_ids[0]
  vpc_security_group_ids = [module.network.app_security_group_id]
  iam_instance_profile   = module.iam.app_instance_profile_name

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required" # Wajibkan IMDSv2 untuk keamanan
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    volume_size = 20
  }

  tags = {
    Name = "${local.name_prefix}-app-ec2"
  }
}
