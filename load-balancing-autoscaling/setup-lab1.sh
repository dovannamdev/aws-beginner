#!/bin/bash
# =============================================================
# Lab1: Tạo 2 EC2 + ALB + 2 Target Groups + 2 Listeners
# Chạy: bash setup-lab1.sh
# Cleanup: bash cleanup-lab1.sh
# =============================================================
set -e

REGION="us-east-1"
echo "🚀 Bắt đầu setup Lab1 ALB..."
echo ""

# --- Step 1: Security Group ---
echo "📦 Step 1: Tạo Security Group..."
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=is-default,Values=true" \
  --query 'Vpcs[0].VpcId' --output text --region $REGION)

SG_ID=$(aws ec2 create-security-group \
  --group-name lab1-alb-sg \
  --description "Security group for ALB lab" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text --region $REGION)

aws ec2 authorize-security-group-ingress --group-id $SG_ID \
  --protocol tcp --port 80 --cidr 0.0.0.0/0 --region $REGION > /dev/null
aws ec2 authorize-security-group-ingress --group-id $SG_ID \
  --protocol tcp --port 8080 --cidr 0.0.0.0/0 --region $REGION > /dev/null
echo "  ✅ SG: $SG_ID (port 80 + 8080)"

# --- Step 2: Tạo 2 EC2 ---
echo "📦 Step 2: Tạo 2 EC2 Instances..."
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

AMI_ID=$(aws ec2 describe-images --owners amazon \
  --filters "Name=name,Values=al2023-ami-2023*-x86_64" "Name=state,Values=available" \
  --query 'sort_by(Images, &CreationDate)[-1].ImageId' \
  --output text --region $REGION)

INSTANCE_A=$(aws ec2 run-instances \
  --image-id $AMI_ID --instance-type t2.micro \
  --security-group-ids $SG_ID \
  --user-data "file://$SCRIPT_DIR/user-data-instance-a.sh" \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=Instance-A}]' \
  --query 'Instances[0].InstanceId' --output text --region $REGION)

INSTANCE_B=$(aws ec2 run-instances \
  --image-id $AMI_ID --instance-type t2.micro \
  --security-group-ids $SG_ID \
  --user-data "file://$SCRIPT_DIR/user-data-instance-b.sh" \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=Instance-B}]' \
  --query 'Instances[0].InstanceId' --output text --region $REGION)

echo "  Instance A: $INSTANCE_A"
echo "  Instance B: $INSTANCE_B"
echo "  ⏳ Đợi instances running..."
aws ec2 wait instance-running --instance-ids $INSTANCE_A $INSTANCE_B --region $REGION
echo "  ✅ Cả 2 instances đang chạy"

# --- Step 3: Target Groups ---
echo "📦 Step 3: Tạo Target Groups..."
TG01_ARN=$(aws elbv2 create-target-group --name tg-01 \
  --protocol HTTP --port 80 --vpc-id $VPC_ID \
  --target-type instance --health-check-path "/" \
  --query 'TargetGroups[0].TargetGroupArn' --output text --region $REGION)

TG02_ARN=$(aws elbv2 create-target-group --name tg-02 \
  --protocol HTTP --port 80 --vpc-id $VPC_ID \
  --target-type instance --health-check-path "/" \
  --query 'TargetGroups[0].TargetGroupArn' --output text --region $REGION)

aws elbv2 register-targets --target-group-arn $TG01_ARN \
  --targets Id=$INSTANCE_A --region $REGION
aws elbv2 register-targets --target-group-arn $TG02_ARN \
  --targets Id=$INSTANCE_B --region $REGION
echo "  ✅ tg-01 (Instance A) + tg-02 (Instance B)"

# --- Step 4: ALB + Listeners ---
echo "📦 Step 4: Tạo ALB + Listeners..."
SUBNETS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" \
  --query 'Subnets[*].SubnetId' --output json --region $REGION \
  | python3 -c "import sys,json; print(' '.join(json.load(sys.stdin)))")

ALB_ARN=$(aws elbv2 create-load-balancer --name lab1-alb \
  --subnets $SUBNETS --security-groups $SG_ID \
  --scheme internet-facing --type application \
  --query 'LoadBalancers[0].LoadBalancerArn' --output text --region $REGION)

echo "  ⏳ Đợi ALB active..."
aws elbv2 wait load-balancer-available --names lab1-alb --region $REGION

# Listener port 80 → tg-01
LISTENER_80=$(aws elbv2 create-listener --load-balancer-arn $ALB_ARN \
  --protocol HTTP --port 80 \
  --default-actions Type=forward,TargetGroupArn=$TG01_ARN \
  --query 'Listeners[0].ListenerArn' --output text --region $REGION)

# Listener port 8080 → tg-02
LISTENER_8080=$(aws elbv2 create-listener --load-balancer-arn $ALB_ARN \
  --protocol HTTP --port 8080 \
  --default-actions Type=forward,TargetGroupArn=$TG02_ARN \
  --query 'Listeners[0].ListenerArn' --output text --region $REGION)

ALB_DNS=$(aws elbv2 describe-load-balancers --names lab1-alb \
  --query 'LoadBalancers[0].DNSName' --output text --region $REGION)

echo "  ✅ ALB + 2 Listeners created"

# --- Output ---
echo ""
echo "============================================="
echo "🎉 Lab1 Setup hoàn tất!"
echo "============================================="
echo "VPC:           $VPC_ID"
echo "Security Group: $SG_ID"
echo "Instance A:    $INSTANCE_A"
echo "Instance B:    $INSTANCE_B"
echo "tg-01 ARN:     $TG01_ARN"
echo "tg-02 ARN:     $TG02_ARN"
echo "ALB ARN:       $ALB_ARN"
echo "Listener 80:   $LISTENER_80"
echo "Listener 8080: $LISTENER_8080"
echo "============================================="
echo "🌐 ALB DNS: http://$ALB_DNS"
echo "   Port 80   → Instance A (xanh dương)"
echo "   Port 8080 → Instance B (xanh lá)"
echo "============================================="
echo ""
echo "⚠️  Nhớ chạy: bash cleanup-lab1.sh khi xong lab!"

# Lưu resource IDs ra file để cleanup dùng
cat > "$SCRIPT_DIR/.lab1-resources" << EOF
SG_ID=$SG_ID
INSTANCE_A=$INSTANCE_A
INSTANCE_B=$INSTANCE_B
TG01_ARN=$TG01_ARN
TG02_ARN=$TG02_ARN
ALB_ARN=$ALB_ARN
ALB_DNS=$ALB_DNS
EOF
