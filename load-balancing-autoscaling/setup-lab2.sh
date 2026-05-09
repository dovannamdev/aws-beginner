#!/bin/bash
# =============================================================
# Lab2: Auto Scaling
# =============================================================
set -e
echo "🚀 Bắt đầu setup Lab2 Auto Scaling..."

# Đọc ID từ Lab1
source .lab1-resources

# Step 1 & 2: Tạo AMI từ Instance A
echo "📦 Tạo AMI từ Instance A ($INSTANCE_A)..."
AMI_ID=$(aws ec2 create-image --instance-id $INSTANCE_A --name "Lab2-WebServer-AMI-$(date +%s)" --query 'ImageId' --output text)
echo "Đang chờ AMI available ($AMI_ID)..."
aws ec2 wait image-available --image-ids $AMI_ID
echo "✅ AMI $AMI_ID đã sẵn sàng!"

# Step 3: Tạo Launch Template
echo "📦 Tạo Launch Template..."
USER_DATA=$(base64 -i asg-user-data.sh | tr -d '\n')
LT_ID=$(aws ec2 create-launch-template \
  --launch-template-name Lab2-LT-$(date +%s) \
  --version-description "Initial Version" \
  --launch-template-data '{
    "ImageId":"'"$AMI_ID"'",
    "InstanceType":"t2.micro",
    "SecurityGroupIds":["'"$SG_ID"'"],
    "UserData":"'"$USER_DATA"'"
  }' --query 'LaunchTemplate.LaunchTemplateId' --output text)
echo "✅ Launch Template: $LT_ID"

# Step 4: Tạo Auto Scaling Group
echo "📦 Tạo Auto Scaling Group..."
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=is-default,Values=true" --query 'Vpcs[0].VpcId' --output text)
SUBNETS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" --query 'Subnets[*].SubnetId' --output text | tr '\t' ',')

aws autoscaling create-auto-scaling-group \
  --auto-scaling-group-name Lab2-ASG \
  --launch-template LaunchTemplateId=$LT_ID,Version=\$Default \
  --min-size 1 --max-size 3 --desired-capacity 1 \
  --vpc-zone-identifier "$SUBNETS" \
  --target-group-arns "$TG01_ARN" \
  --health-check-type ELB \
  --health-check-grace-period 300

echo "✅ Auto Scaling Group 'Lab2-ASG' created!"

echo "Lưu thông tin vào .lab2-resources"
echo "AMI_ID=$AMI_ID" > .lab2-resources
echo "LT_ID=$LT_ID" >> .lab2-resources
echo "ASG_NAME=Lab2-ASG" >> .lab2-resources
echo "✅ Lab2 Setup Hoàn Tất!"
