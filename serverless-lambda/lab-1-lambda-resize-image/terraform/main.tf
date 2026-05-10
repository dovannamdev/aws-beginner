data "aws_caller_identity" "current" {}

resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  bucket_name       = var.bucket_name != "" ? var.bucket_name : "${var.project_name}-${data.aws_caller_identity.current.account_id}-${random_id.suffix.hex}"
  layer_zip_path    = "${path.module}/build/pillow-layer.zip"
  function_zip_path = "${path.module}/build/function.zip"
  image_sizes_csv   = join(",", var.image_sizes)
}

resource "aws_s3_bucket" "images" {
  bucket = local.bucket_name
}

resource "aws_s3_bucket_public_access_block" "images" {
  bucket = aws_s3_bucket.images.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "lambda" {
  name_prefix        = "${var.project_name}-lambda-"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

resource "aws_iam_role_policy_attachment" "lambda_basic_logs" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "aws_iam_policy_document" "lambda_s3_access" {
  statement {
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.images.arn}/${var.input_prefix}*"]
  }

  statement {
    effect  = "Allow"
    actions = ["s3:PutObject"]
    resources = [
      for size in var.image_sizes : "${aws_s3_bucket.images.arn}/resized_${size}/*"
    ]
  }
}

resource "aws_iam_role_policy" "lambda_s3_access" {
  name   = "${var.project_name}-s3-access"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda_s3_access.json
}

resource "aws_lambda_layer_version" "pillow" {
  filename                 = local.layer_zip_path
  layer_name               = "${var.project_name}-pillow"
  compatible_runtimes      = ["python3.12"]
  compatible_architectures = ["x86_64"]
  source_code_hash         = filebase64sha256(local.layer_zip_path)
}

resource "aws_lambda_function" "resize_image" {
  filename         = local.function_zip_path
  function_name    = "${var.project_name}-resize-image"
  role             = aws_iam_role.lambda.arn
  handler          = "lambda_function.lambda_handler"
  runtime          = "python3.12"
  architectures    = ["x86_64"]
  layers           = [aws_lambda_layer_version.pillow.arn]
  memory_size      = var.lambda_memory_size
  timeout          = var.lambda_timeout
  source_code_hash = filebase64sha256(local.function_zip_path)

  environment {
    variables = {
      INPUT_PREFIX = var.input_prefix
      IMAGE_SIZES  = local.image_sizes_csv
    }
  }

  depends_on = [
    aws_iam_role_policy.lambda_s3_access,
    aws_iam_role_policy_attachment.lambda_basic_logs,
  ]
}

resource "aws_lambda_permission" "allow_s3" {
  statement_id   = "AllowExecutionFromS3Bucket"
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.resize_image.function_name
  principal      = "s3.amazonaws.com"
  source_arn     = aws_s3_bucket.images.arn
  source_account = data.aws_caller_identity.current.account_id
}

resource "aws_s3_bucket_notification" "images" {
  bucket = aws_s3_bucket.images.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.resize_image.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = var.input_prefix
  }

  depends_on = [aws_lambda_permission.allow_s3]
}
