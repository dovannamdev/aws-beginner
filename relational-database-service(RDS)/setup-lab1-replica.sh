#!/bin/bash
# =============================================================
# Lab1 RDS: Tạo Read Replica từ Primary Instance
# Chạy sau khi đã test CRUD trên Primary
# Chạy: bash setup-lab1-replica.sh
# =============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab1-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy file .lab1-resources"
  echo "   Chạy setup-lab1.sh trước!"
  exit 1
fi

source "$RESOURCE_FILE"

REPLICA_ID="${DB_INSTANCE_ID}-replica"
echo "🚀 Tạo Read Replica từ $DB_INSTANCE_ID..."
echo ""

# --- Step 1: Tạo Read Replica ---
echo "📦 Step 1: Tạo Read Replica ($REPLICA_ID)..."
echo "  ⏳ Quá trình tạo sẽ mất khoảng 5-10 phút..."

aws rds create-db-instance-read-replica \
  --db-instance-identifier $REPLICA_ID \
  --source-db-instance-identifier $DB_INSTANCE_ID \
  --db-instance-class db.t3.micro \
  --publicly-accessible \
  --no-multi-az \
  --region $REGION > /dev/null

echo "  ⏳ Đang chờ Read Replica available..."
aws rds wait db-instance-available \
  --db-instance-identifier $REPLICA_ID --region $REGION
echo "  ✅ Read Replica đã sẵn sàng!"

# --- Lấy Endpoint ---
REPLICA_ENDPOINT=$(aws rds describe-db-instances \
  --db-instance-identifier $REPLICA_ID \
  --query 'DBInstances[0].Endpoint.Address' --output text --region $REGION)

REPLICA_PORT=$(aws rds describe-db-instances \
  --db-instance-identifier $REPLICA_ID \
  --query 'DBInstances[0].Endpoint.Port' --output text --region $REGION)

# --- Output ---
echo ""
echo "============================================="
echo "🎉 Read Replica đã sẵn sàng!"
echo "============================================="
echo "Replica ID:     $REPLICA_ID"
echo "Source:         $DB_INSTANCE_ID"
echo "============================================="
echo "🔗 Thông tin kết nối MySQL Workbench (Replica):"
echo "   Hostname:  $REPLICA_ENDPOINT"
echo "   Port:      $REPLICA_PORT"
echo "   Username:  $DB_MASTER_USER"
echo "   Password:  $DB_MASTER_PASS"
echo "   Database:  $DB_NAME"
echo "============================================="
echo ""
echo "📝 Bước tiếp theo:"
echo "   1. Mở MySQL Workbench → New Connection tới Replica"
echo "   2. Chạy file test-readonly.sql"
echo "   3. SELECT sẽ hoạt động ✅"
echo "   4. INSERT/UPDATE/DELETE sẽ bị lỗi ❌ (Read Only)"
echo ""
echo "⚠️  Nhớ chạy: bash cleanup-lab1.sh khi xong lab!"

# Cập nhật resource file
echo "REPLICA_ID=$REPLICA_ID" >> "$RESOURCE_FILE"
echo "REPLICA_ENDPOINT=$REPLICA_ENDPOINT" >> "$RESOURCE_FILE"
echo "REPLICA_PORT=$REPLICA_PORT" >> "$RESOURCE_FILE"
