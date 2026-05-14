variable "bucket_name" {
  description = "Globally-unique bucket name. Inside LocalStack this only needs to be unique per instance."
  type        = string
}

variable "enable_versioning" {
  description = "Whether to enable S3 object versioning."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to the bucket."
  type        = map(string)
  default     = {}
}
