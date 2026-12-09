data "aws_iam_roles" "eks_cluster" {
  name_regex = ".*LabEksClusterRole.*"
}
data "aws_iam_roles" "eks_node" {
  name_regex = ".*LabEksNodeRole.*"
}
resource "aws_eks_cluster" "main" {
  name                          = "${var.project_name}-cluster"
  version                       = var.eks_version
  role_arn                      = one(data.aws_iam_roles.eks_cluster.arns)
  bootstrap_self_managed_addons = false
  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }
  vpc_config {
    subnet_ids              = [aws_subnet.app_1a.id, aws_subnet.app_1b.id]
    endpoint_public_access  = true
    endpoint_private_access = true
  }
  compute_config {
    enabled    = true
    node_pools = []
  }
  kubernetes_network_config {
    elastic_load_balancing {
      enabled = true
    }
  }
  storage_config {
    block_storage {
      enabled = true
    }
  }
}
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "vpc-cni"
}
resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "kube-proxy"
}
resource "aws_launch_template" "eks_nodes" {
  name_prefix = "${var.project_name}-eks-nodes-"
  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
}
resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${var.project_name}-nodes"
  node_role_arn   = one(data.aws_iam_roles.eks_node.arns)
  subnet_ids      = [aws_subnet.app_1a.id, aws_subnet.app_1b.id]
  instance_types  = ["t3.medium"]
  ami_type        = "AL2023_x86_64_STANDARD"
  launch_template {
    id      = aws_launch_template.eks_nodes.id
    version = aws_launch_template.eks_nodes.latest_version
  }
  scaling_config {
    desired_size = 2
    min_size     = 2
    max_size     = 4
  }
  update_config {
    max_unavailable = 1
  }
  depends_on = [aws_route_table_association.app_1a, aws_route_table_association.app_1b, aws_route_table_association.public_1a]
}
resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.main.name
  addon_name   = "coredns"
  depends_on   = [aws_eks_node_group.main]
}
data "aws_eks_addon_version" "metrics_server" {
  addon_name         = "metrics-server"
  kubernetes_version = var.eks_version
  most_recent        = false
}
resource "aws_eks_addon" "metrics_server" {
  cluster_name  = aws_eks_cluster.main.name
  addon_name    = "metrics-server"
  addon_version = data.aws_eks_addon_version.metrics_server.version
  depends_on    = [aws_eks_node_group.main, aws_eks_addon.coredns, aws_eks_addon.vpc_cni, aws_eks_addon.kube_proxy]
}
