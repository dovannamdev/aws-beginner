output "bucket_name" {
  description = "S3 bucket used by the resize image lab."
  value       = aws_s3_bucket.images.bucket
}

output "lambda_function_name" {
  description = "Lambda function created by Terraform."
  value       = aws_lambda_function.resize_image.function_name
}

output "lambda_layer_arn" {
  description = "Pillow Lambda layer version ARN."
  value       = aws_lambda_layer_version.pillow.arn
}

output "upload_test_command" {
  description = "PowerShell command to upload a sample image from the repo root images folder."
  value       = "aws s3 cp ..\\..\\..\\images\\20230408_010527653_iOS.jpg s3://${aws_s3_bucket.images.bucket}/${var.input_prefix}sample.jpg --profile ${var.aws_profile} --region ${var.aws_region}"
}

output "list_output_command" {
  description = "PowerShell command to list resized images."
  value       = "aws s3 ls s3://${aws_s3_bucket.images.bucket}/resized_500/ --profile ${var.aws_profile} --region ${var.aws_region}"
}
