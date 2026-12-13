output "ecr_repository_url" {
  description = "Docker-compatible URL for the ECR repository."
  value       = aws_ecr_repository.app.repository_url
}
