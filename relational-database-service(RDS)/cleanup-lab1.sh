#!/bin/bash
# =============================================================
# Cleanup Lab1 RDS: Xoá toàn bộ RDS, Replica, Subnet Group, SG
# Chạy: bash cleanup-lab1.sh
# =============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab1-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy file .lab1-resources"
  echo "   Chạy setup-lab1.sh trước hoặc tạo file thủ công."
  exit 1
fi

source "$RESOURCE_FILE"
echo "🧹 Bắt đầu cleanup Lab1 RDS..."
echo ""

# --- Step 1: Xoá Read Replica (nếu có) ---
if [ -n "$REPLICA_ID" ]; then
  echo "1. Xoá Read Replica ($REPLICA_ID)..."
  aws rds delete-db-instance \
    --db-instance-identifier $REPLICA_ID \
    --skip-final-snapshot \
    --region $REGION 2>/dev/null \
    && echo "  ✅ Replica đang xoá..." \
    || echo "  ⚠️ Replica không tồn tại hoặc đã bị xoá"

  echo "  ⏳ Đợi Replica xoá xong..."
  aws rds wait db-instance-deleted \
    --db-instance-identifier $REPLICA_ID \
    --region $REGION 2>/dev/null || true
  echo "  ✅ Replica đã xoá"
else
  echo "1. Không có Read Replica → bỏ qua"
fi

# --- Step 2: Xoá Primary RDS Instance ---
echo "2. Xoá Primary RDS ($DB_INSTANCE_ID)..."
aws rds delete-db-instance \
  --db-instance-identifier $DB_INSTANCE_ID \
  --skip-final-snapshot \
  --delete-automated-backups \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Primary đang xoá..." \
  || echo "  ⚠️ Primary không tồn tại hoặc đã bị xoá"

echo "  ⏳ Đợi Primary xoá xong (có thể mất 5-10 phút)..."
aws rds wait db-instance-deleted \
  --db-instance-identifier $DB_INSTANCE_ID \
  --region $REGION 2>/dev/null || true
echo "  ✅ Primary đã xoá"

# --- Step 3: Xoá DB Subnet Group ---
echo "3. Xoá DB Subnet Group..."
aws rds delete-db-subnet-group \
  --db-subnet-group-name lab1-rds-subnet-group \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Subnet Group deleted" \
  || echo "  ⚠️ Subnet Group không tồn tại"

# --- Step 4: Xoá Security Group ---
echo "4. Xoá Security Group ($SG_ID)..."
aws ec2 delete-security-group \
  --group-id $SG_ID \
  --region $REGION 2>/dev/null \
  && echo "  ✅ SG deleted" \
  || echo "  ⚠️ SG không tồn tại"

# --- Cleanup resource file ---
rm -f "$RESOURCE_FILE"

echo ""
echo "🎉 Cleanup hoàn tất! Tài khoản sạch, \$0/ngày."
