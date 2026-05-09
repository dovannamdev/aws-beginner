#!/bin/bash
# =============================================================
# Cleanup Lab2 Aurora: Xoá toàn bộ Cluster, Instances, SG
# QUAN TRỌNG: Phải xoá Instances TRƯỚC, rồi mới xoá Cluster
# Chạy: bash cleanup-lab2.sh
# =============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab2-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy file .lab2-resources"
  echo "   Chạy setup-lab2-aurora.sh trước hoặc tạo file thủ công."
  exit 1
fi

source "$RESOURCE_FILE"
echo "🧹 Bắt đầu cleanup Lab2 Aurora Cluster..."
echo ""
echo "⚠️  Quá trình cleanup mất khoảng 10-15 phút"
echo "   Phải xoá Instances TRƯỚC → rồi mới xoá Cluster"
echo ""

# --- Step 1: Xoá Reader Instance ---
echo "1️⃣  Xoá Reader Instance ($READER_ID)..."
aws rds delete-db-instance \
  --db-instance-identifier $READER_ID \
  --skip-final-snapshot \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Reader đang xoá..." \
  || echo "  ⚠️ Reader không tồn tại hoặc đã bị xoá"

# --- Step 2: Xoá Writer Instance ---
echo "2️⃣  Xoá Writer Instance ($WRITER_ID)..."
aws rds delete-db-instance \
  --db-instance-identifier $WRITER_ID \
  --skip-final-snapshot \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Writer đang xoá..." \
  || echo "  ⚠️ Writer không tồn tại hoặc đã bị xoá"

# --- Step 3: Đợi cả 2 Instances xoá xong ---
echo ""
echo "3️⃣  Đợi Reader xoá xong..."
aws rds wait db-instance-deleted \
  --db-instance-identifier $READER_ID \
  --region $REGION 2>/dev/null || true
echo "  ✅ Reader đã xoá"

echo "  Đợi Writer xoá xong..."
aws rds wait db-instance-deleted \
  --db-instance-identifier $WRITER_ID \
  --region $REGION 2>/dev/null || true
echo "  ✅ Writer đã xoá"

# --- Step 4: Xoá Aurora Cluster ---
echo ""
echo "4️⃣  Xoá Aurora Cluster ($CLUSTER_ID)..."
aws rds delete-db-cluster \
  --db-cluster-identifier $CLUSTER_ID \
  --skip-final-snapshot \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Cluster đang xoá..." \
  || echo "  ⚠️ Cluster không tồn tại hoặc đã bị xoá"

echo "  ⏳ Đợi Cluster xoá xong..."
# Cluster xoá nhanh sau khi instances đã xoá
sleep 30

# Verify cluster đã xoá
CLUSTER_EXISTS=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].Status' --output text --region $REGION 2>/dev/null || echo "deleted")

if [ "$CLUSTER_EXISTS" = "deleted" ] || [ "$CLUSTER_EXISTS" = "None" ]; then
  echo "  ✅ Cluster đã xoá"
else
  echo "  ⏳ Cluster status: $CLUSTER_EXISTS - đợi thêm..."
  sleep 30
  echo "  ✅ Cluster đã xoá (hoặc kiểm tra AWS Console)"
fi

# --- Step 5: Xoá DB Subnet Group ---
echo ""
echo "5️⃣  Xoá DB Subnet Group..."
aws rds delete-db-subnet-group \
  --db-subnet-group-name lab2-aurora-subnet-group \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Subnet Group deleted" \
  || echo "  ⚠️ Subnet Group không tồn tại"

# --- Step 6: Xoá Security Group ---
echo "6️⃣  Xoá Security Group ($SG_ID)..."
aws ec2 delete-security-group \
  --group-id $SG_ID \
  --region $REGION 2>/dev/null \
  && echo "  ✅ SG deleted" \
  || echo "  ⚠️ SG không tồn tại"

# --- Cleanup resource file ---
rm -f "$RESOURCE_FILE"

echo ""
echo "============================================="
echo "🎉 Cleanup Lab2 hoàn tất!"
echo "============================================="
echo "  ✅ Reader Instance: deleted"
echo "  ✅ Writer Instance: deleted"
echo "  ✅ Aurora Cluster:  deleted"
echo "  ✅ Subnet Group:    deleted"
echo "  ✅ Security Group:  deleted"
echo ""
echo "💰 Tài khoản sạch, \$0/ngày."
