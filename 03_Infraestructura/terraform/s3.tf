# S3 frontend managed by AWS CLI because Learner Lab denies Object Lock reads.
locals {
  frontend_bucket_name = "${var.project_name}-frontend-${data.aws_caller_identity.current.account_id}"
}