output "aws_region" {
  value = var.aws_region
}

output "eks_cluster_endpoint" {
  value = aws_eks_cluster.main.endpoint
}

output "eks_cluster_name" {
  value = aws_eks_cluster.main.name
}

output "ecr_log_generator_url" {
  value = aws_ecr_repository.log_generator.repository_url
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.aws_region} --name ${aws_eks_cluster.main.name}"
}

output "observe_ingest_token" {
  value     = var.observe_ingest_token
  sensitive = true
}

output "observe_collection_endpoint" {
  value     = local.observe_collection_endpoint
  sensitive = true
}

output "vpc_id" {
  value = aws_vpc.main.id
}
