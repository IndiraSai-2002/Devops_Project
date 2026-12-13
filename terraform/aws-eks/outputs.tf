output "cluster_name" {
  description = "Name of the managed Kubernetes cluster."
  value       = aws_eks_cluster.learning.name
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint; access is restricted to cluster_admin_cidr."
  value       = aws_eks_cluster.learning.endpoint
}

output "vpc_id" {
  description = "ID of the VPC created for the learning cluster."
  value       = aws_vpc.learning.id
}

output "node_group_name" {
  description = "Name of the managed worker node group (EC2 instances)."
  value       = aws_eks_node_group.learning.node_group_name
}
