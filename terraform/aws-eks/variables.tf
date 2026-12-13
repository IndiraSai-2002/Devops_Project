variable "aws_region" {
  description = "AWS region for the learning EKS cluster."
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Name for the EKS cluster and related resources."
  type        = string
  default     = "devops-flask-learning"
}

variable "vpc_cidr" {
  description = "IPv4 CIDR range for the learning VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "cluster_admin_cidr" {
  description = "Your public IPv4 CIDR allowed to reach the EKS API, usually your-ip/32."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.cluster_admin_cidr)) && var.cluster_admin_cidr != "0.0.0.0/0"
    error_message = "Set a valid, restricted IPv4 CIDR such as your public address with a /32 mask; do not expose the API to 0.0.0.0/0."
  }
}
