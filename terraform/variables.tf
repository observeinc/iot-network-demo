variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "project_name" {
  type    = string
  default = "trulieve-demo"
}

variable "observe_customer_id" {
  type        = string
  description = "Observe customer ID (numeric)"
  sensitive   = true
}

variable "observe_ingest_token" {
  type        = string
  description = "Observe ingest token from Add Data portal"
  sensitive   = true
}

variable "eks_node_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "eks_node_count" {
  type    = number
  default = 2
}
