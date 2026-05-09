#!/bin/bash
# =============================================================
# Lab3 Aurora: Tạo Aurora Cluster với Backtracking enabled
# Backtrack cho phép "tua lại" cluster về thời điểm trước đó
# Chạy: bash setup-lab3-backtrack.sh
# Cleanup: bash cleanup-lab3.sh
# =============================================================
set -e

REGION="us-east-1"
CLUSTER_ID="lab3-aurora-backtrack"
WRITER_ID="lab3-aurora-writer"
READER_ID="lab3-aurora-reader"
DB_INSTANCE_CLASS="db.t4g.medium"
DB_ENGINE="aurora-mysql"
DB_MASTER_USER="admin"
DB_MASTER_PASS="Lab3Aurora$(date +%s | tail -c 7)"
DB_NAME="company"
BACKTRACK_WINDOW=3600  # 1 giờ (tính bằng giây)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "🚀 Bắt đầu setup Lab3 Aurora Backtracking..."
echo ""
echo "⚠️  Lưu ý: Aurora KHÔNG có Free Tier!"
echo "   Instance class: $DB_INSTANCE_CLASS × 2 = ~\$0.15/hour"
echo "   Backtrack window: $BACKTRACK_WINDOW giây (1 giờ)"
echo "   Nhớ chạy cleanup-lab3.sh khi xong lab!"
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

# --- Step 3: Security Group ---
echo "📦 Step 3: Tạo Security Group..."
SG_ID=$(aws ec2 create-security-group \
  --group-name lab3-aurora-sg \
  --description "Security group for Aurora Lab3 - Backtracking" \
  --vpc-id $VPC_ID \
  --query 'GroupId' --output text --region $REGION)

aws ec2 authorize-security-group-ingress --group-id $SG_ID \
  --protocol tcp --port 3306 --cidr "${MY_IP}/32" --region $REGION > /dev/null
echo "  ✅ SG: $SG_ID (port 3306 from $MY_IP)"

# --- Step 4: DB Subnet Group ---
echo "📦 Step 4: Tạo DB Subnet Group..."
aws rds create-db-subnet-group \
  --db-subnet-group-name lab3-aurora-subnet-group \
  --db-subnet-group-description "Subnet group for Aurora Lab3 Backtracking" \
  --subnet-ids $SUBNETS \
  --region $REGION > /dev/null
echo "  ✅ DB Subnet Group: lab3-aurora-subnet-group"

# --- Step 5: Tạo Aurora Cluster VỚI BACKTRACKING ---
echo "📦 Step 5: Tạo Aurora Cluster với Backtracking..."
echo "  ⏳ Backtrack window: ${BACKTRACK_WINDOW}s (1 giờ)"
echo "  💡 Backtracking PHẢI enable lúc tạo cluster, không thể bật sau!"

aws rds create-db-cluster \
  --db-cluster-identifier $CLUSTER_ID \
  --engine $DB_ENGINE \
  --master-username $DB_MASTER_USER \
  --master-user-password "$DB_MASTER_PASS" \
  --database-name $DB_NAME \
  --db-subnet-group-name lab3-aurora-subnet-group \
  --vpc-security-group-ids $SG_ID \
  --backtrack-window $BACKTRACK_WINDOW \
  --backup-retention-period 1 \
  --no-deletion-protection \
  --region $REGION > /dev/null

echo "  ✅ Aurora Cluster đã tạo (Backtracking enabled!)"

# --- Step 6: Tạo Writer Instance ---
echo "📦 Step 6: Tạo Writer Instance ($WRITER_ID)..."
aws rds create-db-instance \
  --db-instance-identifier $WRITER_ID \
  --db-cluster-identifier $CLUSTER_ID \
  --engine $DB_ENGINE \
  --db-instance-class $DB_INSTANCE_CLASS \
  --publicly-accessible \
  --region $REGION > /dev/null

echo "  ⏳ Đang chờ Writer Instance available... (10-15 phút)"
aws rds wait db-instance-available \
  --db-instance-identifier $WRITER_ID --region $REGION
echo "  ✅ Writer Instance đã sẵn sàng!"

# --- Step 7: Tạo Reader Instance ---
echo "📦 Step 7: Tạo Reader Instance ($READER_ID)..."
aws rds create-db-instance \
  --db-instance-identifier $READER_ID \
  --db-cluster-identifier $CLUSTER_ID \
  --engine $DB_ENGINE \
  --db-instance-class $DB_INSTANCE_CLASS \
  --publicly-accessible \
  --region $REGION > /dev/null

echo "  ⏳ Đang chờ Reader Instance available... (5-10 phút)"
aws rds wait db-instance-available \
  --db-instance-identifier $READER_ID --region $REGION
echo "  ✅ Reader Instance đã sẵn sàng!"

# --- Lấy Endpoints ---
CLUSTER_ENDPOINT=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].Endpoint' --output text --region $REGION)

READER_ENDPOINT=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].ReaderEndpoint' --output text --region $REGION)

CLUSTER_PORT=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].Port' --output text --region $REGION)

# Verify backtracking enabled
BT_WINDOW=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].BacktrackWindow' --output text --region $REGION)

# --- Output ---
echo ""
echo "============================================="
echo "🎉 Lab3 Aurora Backtracking Setup hoàn tất!"
echo "============================================="
echo "Cluster ID:       $CLUSTER_ID"
echo "Engine:           Aurora MySQL"
echo "Instance Class:   $DB_INSTANCE_CLASS (Graviton2)"
echo "Backtrack Window: ${BT_WINDOW}s ($(($BT_WINDOW / 60)) phút)"
echo "Writer:           $WRITER_ID"
echo "Reader:           $READER_ID"
echo "Security Group:   $SG_ID"
echo "============================================="
echo ""
echo "🔗 CLUSTER ENDPOINT (Writer - Read/Write):"
echo "   Hostname:  $CLUSTER_ENDPOINT"
echo "   Port:      $CLUSTER_PORT"
echo "   Username:  $DB_MASTER_USER"
echo "   Password:  $DB_MASTER_PASS"
echo "   Database:  $DB_NAME"
echo ""
echo "🔗 READER ENDPOINT (Reader - Read Only):"
echo "   Hostname:  $READER_ENDPOINT"
echo "============================================="
echo ""
echo "📝 Bước tiếp theo:"
echo "   1. MySQL Workbench → Cluster EP → chạy backtrack-crud.sql"
echo "   2. Chạy: bash test-backtrack.sh"
echo ""
echo "⚠️  QUAN TRỌNG: Chạy bash cleanup-lab3.sh khi xong lab!"

# Lưu resource IDs
cat > "$SCRIPT_DIR/.lab3-resources" << EOF
REGION=$REGION
VPC_ID=$VPC_ID
SG_ID=$SG_ID
CLUSTER_ID=$CLUSTER_ID
WRITER_ID=$WRITER_ID
READER_ID=$READER_ID
DB_INSTANCE_CLASS=$DB_INSTANCE_CLASS
DB_MASTER_USER=$DB_MASTER_USER
DB_MASTER_PASS=$DB_MASTER_PASS
DB_NAME=$DB_NAME
CLUSTER_ENDPOINT=$CLUSTER_ENDPOINT
READER_ENDPOINT=$READER_ENDPOINT
CLUSTER_PORT=$CLUSTER_PORT
BACKTRACK_WINDOW=$BACKTRACK_WINDOW
EOF
