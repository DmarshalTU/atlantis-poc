variable "region" {
  description = "AWS region. LocalStack defaults to us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project name used as a prefix for all resources."
  type        = string
  default     = "localstack-poc"
}

variable "environment" {
  description = "Logical environment name (dev/qa/prod/...)."
  type        = string
  default     = "dev"
}
