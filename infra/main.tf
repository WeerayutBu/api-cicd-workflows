terraform {
  required_version = ">= 1.5.0"
}

variable "environment" {
  description = "Target deployment stage (staging or production)."
  type        = string

  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "environment must be 'staging' or 'production'."
  }
}

variable "image_ref" {
  description = "Immutable OCI image reference built once in CI (tag or @sha256 digest)."
  type        = string

  validation {
    condition     = can(regex("(@sha256:[0-9a-f]{64}|:sha-[0-9a-f]{7,40})$", var.image_ref))
    error_message = "image_ref must be pinned to an immutable git SHA tag or @sha256 digest (never :latest)."
  }
}

variable "min_instances" {
  description = "Warm instance floor per environment."
  type        = number
  default     = 0
}

locals {
  service_name  = "api-cicd-${var.environment}"
  effective_min = var.environment == "production" ? max(1, var.min_instances) : var.min_instances
}

# Built-in terraform_data resource lets CI/CD run `terraform init`, `validate`, and `plan`
# deterministically without external cloud credentials; swap or pair with google_cloud_run_v2_service
# or aws_ecs_task_definition using GitHub OIDC in a live cloud account.
resource "terraform_data" "release" {
  input = {
    service       = local.service_name
    environment   = var.environment
    image_ref     = var.image_ref
    min_instances = local.effective_min
    health_path   = "/health"
  }
}

output "release_plan" {
  description = "Immutable release manifest promoted to the target environment."
  value       = terraform_data.release.output
}
