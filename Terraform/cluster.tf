module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = ">= 19.0.0"

  cluster_name    = var.cluster_name
  cluster_version = "1.27"   # choose a stable supported version in your account
  subnets         = concat(aws_subnet.public[*].id, aws_subnet.private[*].id)
  vpc_id          = aws_vpc.this.id

  node_groups = {
    default = {
      desired_capacity = var.desired_capacity
      max_capacity     = var.desired_capacity + 1
      min_capacity     = 1

      instance_type = var.node_group_instance_type

      # If you want spot:
      # capacity_type = "SPOT"
    }
  }

  tags = {
    "Project" = "mern-eks"
  }
}
