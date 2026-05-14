output "vpc_id" {
  value = module.network.vpc_id
}

output "buckets" {
  description = "Map of dev-defined bucket key -> bucket name."
  value       = { for k, m in module.buckets : k => m.bucket_id }
}

output "servers" {
  description = "Map of dev-defined server key -> instance id."
  value       = { for k, m in module.servers : k => m.instance_id }
}
