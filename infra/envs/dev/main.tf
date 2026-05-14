locals {
  name_prefix = "${var.project}-${var.environment}"

  common_tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "Terraform"
  }

  # Dev-facing manifests: every *.yaml under services/ is read and merged.
  # Devs only ever touch files in services/. Platform owns everything else.
  service_files = fileset("${path.module}/services", "*.yaml")
  service_data = merge([
    for f in local.service_files :
    yamldecode(file("${path.module}/services/${f}"))
  ]...)

  buckets = try(local.service_data.buckets, {})
  servers = try(local.service_data.servers, {})
}

module "network" {
  source = "../../modules/network"

  name_prefix        = local.name_prefix
  vpc_cidr           = "10.10.0.0/16"
  public_subnet_cidr = "10.10.1.0/24"
  availability_zone  = "${var.region}a"
  tags               = local.common_tags
}

module "buckets" {
  source   = "../../modules/s3"
  for_each = local.buckets

  bucket_name       = "${local.name_prefix}-${each.key}"
  enable_versioning = try(each.value.versioning, false)
  tags              = local.common_tags
}

module "servers" {
  source   = "../../modules/ec2"
  for_each = local.servers

  name_prefix   = "${local.name_prefix}-${each.key}"
  vpc_id        = module.network.vpc_id
  subnet_id     = module.network.public_subnet_id
  instance_type = try(each.value.instance_type, "t3.micro")
  tags          = local.common_tags
}
