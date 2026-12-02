# ==============================================================================
# 1. IAM Role untuk Aplikasi (EC2 Instance Profile — Least Privilege)
# ==============================================================================

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${var.name_prefix}-app-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
  description        = "Least-privilege IAM role untuk workload aplikasi EC2"
}

data "aws_iam_policy_document" "app_permissions" {
  # Hanya izinkan baca/tulis pada bucket aplikasi spesifik
  statement {
    sid    = "AllowAppBucketReadWrite"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:ListBucket",
    ]
    resources = [
      var.app_bucket_arn,
      "${var.app_bucket_arn}/*",
    ]
  }

  # Izinkan membaca parameter konfigurasi aplikasi di SSM Parameter Store
  statement {
    sid    = "AllowReadAppParameters"
    effect = "Allow"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
    ]
    resources = [
      "arn:aws:ssm:*:*:parameter/${var.name_prefix}/*",
    ]
  }
}

resource "aws_iam_policy" "app_least_privilege" {
  name        = "${var.name_prefix}-app-policy"
  description = "Policy least-privilege S3 & SSM untuk aplikasi"
  policy      = data.aws_iam_policy_document.app_permissions.json
}

resource "aws_iam_role_policy_attachment" "app_custom" {
  role       = aws_iam_role.app.name
  policy_arn = aws_iam_policy.app_least_privilege.arn
}

# Izinkan akses shell aman via AWS Systems Manager Session Manager (tanpa buka port 22 SSH!)
resource "aws_iam_role_policy_attachment" "app_ssm_core" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "app" {
  name = "${var.name_prefix}-app-profile"
  role = aws_iam_role.app.name
}

# ==============================================================================
# 2. IAM Group untuk Tim Auditor / Read-Only Developer (RBAC Berbasis Group)
# ==============================================================================

resource "aws_iam_group" "readonly_developers" {
  name = "${var.name_prefix}-readonly-devs"
}

resource "aws_iam_group_policy_attachment" "readonly_access" {
  group      = aws_iam_group.readonly_developers.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ==============================================================================
# 3. GitHub Actions OIDC Provider & Role (CI/CD Tanpa Static Access Key)
# ==============================================================================

resource "aws_iam_openid_connect_provider" "github" {
  count = var.enable_github_oidc ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

data "aws_iam_policy_document" "github_assume_role" {
  count = var.enable_github_oidc ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github[0].arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Batasi hanya repository tertentu (dan branch main) yang boleh assume role!
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "github_deployer" {
  count = var.enable_github_oidc ? 1 : 0

  name               = "${var.name_prefix}-github-deployer"
  assume_role_policy = data.aws_iam_policy_document.github_assume_role[0].json
  description        = "Role CI/CD GitHub Actions via OIDC untuk repo ${var.github_repo}"
}
