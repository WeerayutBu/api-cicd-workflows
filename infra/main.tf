# The deploy target for steps 5 and 6.
#
# terraform_data is a stand-in "release", so the pipeline runs a real
# terraform apply without cloud credentials. In a real account, replace it
# with e.g. google_cloud_run_v2_service and keep the same two variables.

variable "environment" {
  type = string

  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "environment must be staging or production."
  }
}

variable "image_ref" {
  type        = string
  description = "The image built once in CI, pinned by its @sha256 digest."

  # FOCUS: refuse anything not pinned by digest, so ":latest" can never be deployed.
  validation {
    condition     = can(regex("@sha256:[0-9a-f]{64}$", var.image_ref))
    error_message = "image_ref must be pinned by @sha256 digest, never :latest."
  }
}

resource "terraform_data" "release" {
  input = {
    service = "api-${var.environment}"
    image   = var.image_ref
  }
}

output "release" {
  value = terraform_data.release.output
}
