#!/bin/bash
# =============================================================
# Lab2 Aurora: Test Automatic Failover
# Chạy: bash test-failover.sh
# Mục đích: Trigger failover → verify Writer/Reader đổi role
# =============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab2-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy file .lab2-resources"
  echo "   Chạy setup-lab2-aurora.sh trước!"
  exit 1
fi

source "$RESOURCE_FILE"

# --- Hàm hiển thị trạng thái Writer/Reader ---
show_cluster_roles() {
  echo "  📊 Cluster Members:"
  
  # Lấy danh sách members trong cluster
  MEMBERS=$(aws rds describe-db-clusters \
    --db-cluster-identifier $CLUSTER_ID \
    --query 'DBClusters[0].DBClusterMembers[*].[DBInstanceIdentifier,IsClusterWriter]' \
    --output text --region $REGION)
  
  while IFS=$'\t' read -r INSTANCE_ID IS_WRITER; do
    if [ "$IS_WRITER" = "True" ]; then
      echo "     ✍️  WRITER: $INSTANCE_ID"
    else
      echo "     📖 READER: $INSTANCE_ID"
    fi
  done <<< "$MEMBERS"
}

echo "⚡ Lab2: Test Aurora Automatic Failover"
echo "============================================="
echo ""

# --- Step 1: Trạng thái TRƯỚC failover ---
echo "📦 Step 1: Trạng thái TRƯỚC failover"
show_cluster_roles

CURRENT_WRITER=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].DBClusterMembers[?IsClusterWriter==`true`].DBInstanceIdentifier' \
  --output text --region $REGION)
echo ""
echo "  Cluster Endpoint luôn trỏ tới Writer hiện tại: $CURRENT_WRITER"
echo ""

# --- Step 2: Trigger Failover ---
echo "📦 Step 2: Trigger Failover..."
echo "  ⚡ Đang gửi lệnh failover-db-cluster..."

aws rds failover-db-cluster \
  --db-cluster-identifier $CLUSTER_ID \
  --region $REGION > /dev/null

echo "  ✅ Failover đã được trigger!"
echo ""

# --- Step 3: Monitor Failover ---
echo "📦 Step 3: Đang chờ failover hoàn tất..."
echo "  ⏳ Aurora failover thường mất khoảng 30-60 giây..."
echo ""

WAIT_COUNT=0
MAX_WAIT=30  # 30 × 10s = 5 phút max

while true; do
  CLUSTER_STATUS=$(aws rds describe-db-clusters \
    --db-cluster-identifier $CLUSTER_ID \
    --query 'DBClusters[0].Status' --output text --region $REGION)
  
  NEW_WRITER=$(aws rds describe-db-clusters \
    --db-cluster-identifier $CLUSTER_ID \
    --query 'DBClusters[0].DBClusterMembers[?IsClusterWriter==`true`].DBInstanceIdentifier' \
    --output text --region $REGION)
  
  WAIT_COUNT=$((WAIT_COUNT + 1))
  echo "  [${WAIT_COUNT}] Cluster status: $CLUSTER_STATUS | Writer: $NEW_WRITER"
  
  # Failover hoàn tất khi cluster available VÀ writer đã đổi
  if [ "$CLUSTER_STATUS" = "available" ] && [ "$NEW_WRITER" != "$CURRENT_WRITER" ]; then
    echo ""
    echo "  ✅ Failover hoàn tất!"
    break
  fi
  
  if [ $WAIT_COUNT -ge $MAX_WAIT ]; then
    echo ""
    echo "  ⚠️ Timeout - kiểm tra AWS Console để xác nhận."
    break
  fi
  
  sleep 10
done

# --- Step 4: Trạng thái SAU failover ---
echo ""
echo "📦 Step 4: Trạng thái SAU failover"
show_cluster_roles

NEW_WRITER=$(aws rds describe-db-clusters \
  --db-cluster-identifier $CLUSTER_ID \
  --query 'DBClusters[0].DBClusterMembers[?IsClusterWriter==`true`].DBInstanceIdentifier' \
  --output text --region $REGION)

echo ""
echo "============================================="
echo "🎉 Failover Test hoàn tất!"
echo "============================================="
echo ""
echo "  TRƯỚC: Writer = $CURRENT_WRITER"
echo "  SAU:   Writer = $NEW_WRITER"
echo ""
echo "  → Writer/Reader đã đổi role!"
echo "  → Cluster Endpoint TỰ ĐỘNG trỏ sang writer mới ($NEW_WRITER)"
echo "  → App không cần đổi connection string!"
echo ""
echo "📝 Bước tiếp theo:"
echo "   1. Mở MySQL Workbench → kết nối lại Cluster Endpoint"
echo "   2. Chạy: SELECT * FROM employees;"
echo "   3. Verify dữ liệu vẫn còn nguyên → zero downtime!"
echo ""
echo "⚠️  Nhớ chạy: bash cleanup-lab2.sh khi xong lab!"
