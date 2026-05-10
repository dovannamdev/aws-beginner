# Terraform Lab: Resize image uploaded to S3

This folder recreates the resize image lab with Terraform.

Terraform will create:

- S3 bucket
- IAM role and policies for Lambda
- Lambda Layer with Pillow
- Lambda function
- Permission for S3 to invoke Lambda
- S3 bucket notification for the `images/` prefix

## Prerequisites

- AWS CLI configured with the `admin-lab` profile
- Terraform installed
- Python and pip available

Check:

```powershell
aws sts get-caller-identity --profile admin-lab
terraform version
python --version
```

## Build packages

Run from this `terraform` folder:

```powershell
.\build-layer.ps1
.\build-function.ps1
```

The scripts create:

```text
build/pillow-layer.zip
build/function.zip
```

## Unit test

Run from the repo root:

```powershell
python -m unittest discover -s serverless-lambda/lab-1-lambda-resize-image/tests
```

## Deploy

```powershell
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
```

## Test

After `terraform apply`, copy the `upload_test_command` output and run it.

Then copy the `list_output_command` output to check resized files.

Expected output folders:

```text
resized_100/
resized_200/
resized_500/
resized_1000/
```

## Cleanup

Empty the S3 bucket first, then destroy:

```powershell
aws s3 rm s3://<bucket-name> --recursive --profile admin-lab --region us-east-1
terraform destroy
```
