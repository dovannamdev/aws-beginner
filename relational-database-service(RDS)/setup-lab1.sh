#!/bin/bash
# =============================================================
# Lab1 RDS: Tạo RDS MySQL Instance (Primary)
# Chạy: bash setup-lab1.sh
# Cleanup: bash cleanup-lab1.sh
# =============================================================
set -e

REGION="us-east-1"
DB_INSTANCE_ID="lab1-rds-mysql"
DB_INSTANCE_CLASS="db.t3.micro"
DB_ENGINE="mysql"
DB_ENGINE_VERSION="8.0"
DB_STORAGE=20
DB_MASTER_USER="admin"
DB_MASTER_PASS="Lab1RDS$(date +%s | tail -c 7)"
DB_NAME="company"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "🚀 Bắt đầu setup Lab1 RDS Basic Operation..."
echo ""

# --- Step 1: Lấy VPC + Subnets ---
echo "📦 Step 1: Lấy thông tin VPC..."
VPC_ID=$(aws ec2 describe-vpcs --filters "Name=is-default,Values=true" \
  --query 'Vpcs[0].VpcId' --output text --region $REGION)
echo "  VPC: $VPC_ID"

SUBNETS=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" \
  --query 'Subnets[*].SubnetId' --output text --region $REGION)
echo "  Subnets: $SUBNETS"

# --- Step 2: Lấy IP hiện tại ---
echo "📦 Step 2: Detect IP hiện tại..."
MY_IP=$(curl -s https://checkip.amazonaws.com)
echo "  IP: $MY_IP"

# --- Step 3: Security Group cho RDS ---
echo "📦 Step 3: Tạo Security Group..."
SG_ID=$(aws ec2 create-security-group \
  --group-name lab1-rds-sg \
  --description "Security group for RDS Lab1 - MySQL" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text --region $REGION)

aws ec2 authorize-security-group-ingress --group-id $SG_ID \
  --protocol tcp --port 3306 --cidr "${MY_IP}/32" --region $REGION > /dev/null
echo "  ✅ SG: $SG_ID (port 3306 from $MY_IP)"

# --- Step 4: DB Subnet Group ---
echo "📦 Step 4: Tạo DB Subnet Group..."
SUBNET_IDS_JSON=$(aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID" \
  --query 'Subnets[*].SubnetId' --output json --region $REGION)

aws rds create-db-subnet-group \
  --db-subnet-group-name lab1-rds-subnet-group \
  --db-subnet-group-description "Subnet group for RDS Lab1" \
  --subnet-ids $SUBNETS \
  --region $REGION > /dev/null
echo "  ✅ DB Subnet Group: lab1-rds-subnet-group"

# --- Step 5: Tạo RDS Instance ---
echo "📦 Step 5: Tạo RDS Instance ($DB_INSTANCE_CLASS - $DB_ENGINE)..."
echo "  ⏳ Quá trình tạo sẽ mất khoảng 5-10 phút..."

aws rds create-db-instance \
  --db-instance-identifier $DB_INSTANCE_ID \
  --db-instance-class $DB_INSTANCE_CLASS \
  --engine $DB_ENGINE \
  --engine-version $DB_ENGINE_VERSION \
  --master-username $DB_MASTER_USER \
  --master-user-password "$DB_MASTER_PASS" \
  --allocated-storage $DB_STORAGE \
  --storage-type gp3 \
  --db-name $DB_NAME \
  --db-subnet-group-name lab1-rds-subnet-group \
  --vpc-security-group-ids $SG_ID \
  --publicly-accessible \
  --backup-retention-period 1 \
  --no-multi-az \
  --no-deletion-protection \
  --region $REGION > /dev/null

echo "  ⏳ Đang chờ RDS instance available..."
aws rds wait db-instance-available \
  --db-instance-identifier $DB_INSTANCE_ID --region $REGION
echo "  ✅ RDS Instance đã sẵn sàng!"

# --- Lấy Endpoint ---
RDS_ENDPOINT=$(aws rds describe-db-instances \
  --db-instance-identifier $DB_INSTANCE_ID \
  --query 'DBInstances[0].Endpoint.Address' --output text --region $REGION)

RDS_PORT=$(aws rds describe-db-instances \
  --db-instance-identifier $DB_INSTANCE_ID \
  --query 'DBInstances[0].Endpoint.Port' --output text --region $REGION)

# --- Output ---
echo ""
echo "============================================="
echo "🎉 Lab1 RDS Setup hoàn tất!"
echo "============================================="
echo "Instance ID:    $DB_INSTANCE_ID"
echo "Engine:         $DB_ENGINE $DB_ENGINE_VERSION"
echo "Instance Class: $DB_INSTANCE_CLASS"
echo "Security Group: $SG_ID"
echo "============================================="
echo "🔗 Thông tin kết nối MySQL Workbench:"
echo "   Hostname:  $RDS_ENDPOINT"
echo "   Port:      $RDS_PORT"
echo "   Username:  $DB_MASTER_USER"
echo "   Password:  $DB_MASTER_PASS"
echo "   Database:  $DB_NAME"
echo "============================================="
echo ""
echo "📝 Bước tiếp theo:"
echo "   1. Mở MySQL Workbench → New Connection"
echo "   2. Nhập thông tin kết nối ở trên"
echo "   3. Chạy file mysql-query.sql để test CRUD"
echo "   4. Sau đó chạy: bash setup-lab1-replica.sh"
echo ""
echo "⚠️  Nhớ chạy: bash cleanup-lab1.sh khi xong lab!"

# Lưu resource IDs ra file để cleanup + replica script dùng
cat > "$SCRIPT_DIR/.lab1-resources" << EOF
REGION=$REGION
VPC_ID=$VPC_ID
SG_ID=$SG_ID
DB_INSTANCE_ID=$DB_INSTANCE_ID
DB_MASTER_USER=$DB_MASTER_USER
DB_MASTER_PASS=$DB_MASTER_PASS
DB_NAME=$DB_NAME
RDS_ENDPOINT=$RDS_ENDPOINT
RDS_PORT=$RDS_PORT
EOF
