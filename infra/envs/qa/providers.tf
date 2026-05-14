terraform {
  # Pinned to the version bundled in the Atlantis image so Atlantis does
  # not try to auto-download terraform on every run. Bump this together
  # with the Atlantis image version.
  required_version = "1.9.8"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# When applied via `tflocal`, LocalStack endpoints, dummy credentials,
# path-style S3, and the standard skip_* flags are injected automatically.
provider "aws" {
  region = var.region
}
