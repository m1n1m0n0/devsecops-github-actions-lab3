# Static scanning exercise only: nothing here is deployed and no AWS credentials are used.

data "aws_caller_identity" "current" {}

# Customer-managed KMS key for bucket encryption (CKV_AWS_145), with rotation and an explicit key policy.
resource "aws_kms_key" "app_logs" {
  description             = "Encrypts the devsecops-lab3 log bucket"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AccountAdministration"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      }
    ]
  })
}

resource "aws_s3_bucket" "app_logs" {
  #checkov:skip=CKV_AWS_18:This bucket is the log destination itself; logging it into itself would loop
  #checkov:skip=CKV_AWS_144:Single-region training bucket; cross-region replication is out of scope
  #checkov:skip=CKV2_AWS_62:No consumer for event notifications in this lab
  bucket = "devsecops-lab3-example-logs"
}

resource "aws_s3_bucket_public_access_block" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.app_logs.arn
    }
    bucket_key_enabled = true
  }
}

# Expire old log objects and clean up failed uploads (CKV2_AWS_61, CKV_AWS_300).
resource "aws_s3_bucket_lifecycle_configuration" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id

  rule {
    id     = "expire-old-logs"
    status = "Enabled"

    filter {}

    expiration {
      days = 365
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
