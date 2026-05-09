#!/bin/bash
# =============================================================
# Lab3 Aurora: Test Backtracking
# Flow: Ghi nhận timestamp → Đợi 5 phút → Xoá data → Backtrack → Verify
#
# YÊU CẦU: Đã chạy backtrack-crud.sql trên MySQL Workbench trước!
# Chạy: bash test-backtrack.sh
# =============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab3-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy file .lab3-resources"
  echo "   Chạy setup-lab3-backtrack.sh trước!"
  exit 1
fi

source "$RESOURCE_FILE"

# Kiểm tra mysql CLI
MYSQL_BIN=""
HAS_MYSQL=false
if command -v mysql &> /dev/null; then
  MYSQL_BIN="mysql"
  HAS_MYSQL=true
elif [ -f "/usr/local/opt/mysql-client/bin/mysql" ]; then
  MYSQL_BIN="/usr/local/opt/mysql-client/bin/mysql"
  HAS_MYSQL=true
elif [ -f "/opt/homebrew/opt/mysql-client/bin/mysql" ]; then
  MYSQL_BIN="/opt/homebrew/opt/mysql-client/bin/mysql"
  HAS_MYSQL=true
fi

echo "⚡ Lab3: Test Aurora Backtracking"
echo "============================================="
echo ""

# --- Step 1: Verify data hiện tại ---
echo "📦 Step 1: Kiểm tra dữ liệu hiện tại..."

if [ "$HAS_MYSQL" = true ]; then
  CURRENT_COUNT=$($MYSQL_BIN -h "$CLUSTER_ENDPOINT" -P "$CLUSTER_PORT" \
    -u "$DB_MASTER_USER" -p"$DB_MASTER_PASS" \
    -D "$DB_NAME" -N -e "SELECT COUNT(*) FROM employees;" 2>/dev/null)
  echo "  📊 Số records hiện tại: $CURRENT_COUNT"
else
  echo "  ⚠️  mysql CLI chưa cài. Hãy verify trên MySQL Workbench:"
  echo "     → Kết nối Cluster Endpoint"
  echo "     → SELECT COUNT(*) FROM employees;"
  echo "     → Phải thấy 5 records"
  echo ""
  read -p "  ✅ Đã verify xong? Nhấn Enter để tiếp tục..."
fi

# --- Step 2: Ghi nhận timestamp TRƯỚC khi xoá ---
echo ""
echo "📦 Step 2: Ghi nhận timestamp..."
BACKTRACK_TIMESTAMP=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
echo "  ⏰ Timestamp hiện tại (UTC): $BACKTRACK_TIMESTAMP"
echo "  💡 Sẽ backtrack về thời điểm này sau khi xoá data"

# --- Step 3: Đợi 5 phút ---
echo ""
echo "📦 Step 3: Đợi 5 phút để tạo khoảng cách thời gian..."
echo "  ⏳ Bắt đầu đợi lúc: $(date '+%H:%M:%S')"

for i in $(seq 300 -1 1); do
  MINS=$((i / 60))
  SECS=$((i % 60))
  printf "\r  ⏳ Còn lại: %d:%02d " $MINS $SECS
  sleep 1
done
echo ""
echo "  ✅ Đã đợi xong!"

# --- Step 4: Xoá toàn bộ data ---
echo ""
echo "📦 Step 4: Xoá toàn bộ data..."

if [ "$HAS_MYSQL" = true ]; then
  $MYSQL_BIN -h "$CLUSTER_ENDPOINT" -P "$CLUSTER_PORT" \
    -u "$DB_MASTER_USER" -p"$DB_MASTER_PASS" \
    -D "$DB_NAME" -e "DELETE FROM employees;" 2>/dev/null
  
  AFTER_DELETE=$($MYSQL_BIN -h "$CLUSTER_ENDPOINT" -P "$CLUSTER_PORT" \
    -u "$DB_MASTER_USER" -p"$DB_MASTER_PASS" \
    -D "$DB_NAME" -N -e "SELECT COUNT(*) FROM employees;" 2>/dev/null)
  echo "  🗑️  Đã xoá! Records còn lại: $AFTER_DELETE"
else
  echo "  ⚠️  Hãy xoá data trên MySQL Workbench:"
  echo "     → Kết nối Cluster Endpoint"
  echo "     → DELETE FROM employees;"
  echo "     → SELECT COUNT(*) FROM employees;  -- Phải = 0"
  echo ""
  read -p "  ✅ Đã xoá xong? Nhấn Enter để tiếp tục..."
fi

echo "  😱 Data đã bị xoá hết!"

# --- Step 5: Backtrack! ---
echo ""
echo "📦 Step 5: BACKTRACK về trước khi xoá!"
echo "  ⏰ Backtrack tới: $BACKTRACK_TIMESTAMP"
echo "  ⚡ Đang gửi lệnh backtrack-db-cluster..."

aws rds backtrack-db-cluster \
  --db-cluster-identifier $CLUSTER_ID \
  --backtrack-to "$BACKTRACK_TIMESTAMP" \
  --region $REGION > /dev/null

echo "  ✅ Backtrack đã được trigger!"

# --- Step 6: Đợi cluster available ---
echo ""
echo "📦 Step 6: Đợi cluster available sau backtrack..."
echo "  ⏳ Thường mất khoảng 1-2 phút..."

WAIT_COUNT=0
MAX_WAIT=30

while true; do
  CLUSTER_STATUS=$(aws rds describe-db-clusters \
    --db-cluster-identifier $CLUSTER_ID \
    --query 'DBClusters[0].Status' --output text --region $REGION)
  
  WAIT_COUNT=$((WAIT_COUNT + 1))
  echo "  [${WAIT_COUNT}] Cluster status: $CLUSTER_STATUS"
  
  if [ "$CLUSTER_STATUS" = "available" ]; then
    echo "  ✅ Cluster đã available!"
    break
  fi
  
  if [ $WAIT_COUNT -ge $MAX_WAIT ]; then
    echo "  ⚠️ Timeout - kiểm tra AWS Console"
    break
  fi
  
  sleep 10
done

# --- Step 7: Verify data đã phục hồi ---
echo ""
echo "📦 Step 7: Verify data đã phục hồi..."

# Đợi thêm vài giây để cluster ổn định
sleep 5

if [ "$HAS_MYSQL" = true ]; then
  RECOVERED_COUNT=$($MYSQL_BIN -h "$CLUSTER_ENDPOINT" -P "$CLUSTER_PORT" \
    -u "$DB_MASTER_USER" -p"$DB_MASTER_PASS" \
    -D "$DB_NAME" -N -e "SELECT COUNT(*) FROM employees;" 2>/dev/null)
  echo "  📊 Records sau backtrack: $RECOVERED_COUNT"
  
  echo ""
  echo "  📋 Dữ liệu đã phục hồi:"
  $MYSQL_BIN -h "$CLUSTER_ENDPOINT" -P "$CLUSTER_PORT" \
    -u "$DB_MASTER_USER" -p"$DB_MASTER_PASS" \
    -D "$DB_NAME" -e "SELECT * FROM employees ORDER BY id;" 2>/dev/null
else
  echo "  ⚠️  Hãy verify trên MySQL Workbench:"
  echo "     → Kết nối lại Cluster Endpoint (có thể cần reconnect)"
  echo "     → SELECT COUNT(*) FROM employees;"
  echo "     → SELECT * FROM employees ORDER BY id;"
  echo "     → Phải thấy 5 records trở lại! ✅"
fi

# --- Output ---
echo ""
echo "============================================="
echo "🎉 Backtrack Test hoàn tất!"
echo "============================================="
echo ""
echo "  📌 Timeline:"
echo "     T1: Data ban đầu = 5 records"
echo "     T2: Đợi 5 phút"
echo "     T3: DELETE → 0 records 😱"
echo "     T4: BACKTRACK về T1 → 5 records trở lại! ✅"
echo ""
echo "  💡 Key takeaways:"
echo "     → Backtrack = 'tua lại' cluster, KHÔNG cần restore backup"
echo "     → Nhanh (vài giây), giữ nguyên endpoint"
echo "     → Chỉ có Aurora MySQL, phải enable lúc tạo cluster"
echo ""
echo "⚠️  Nhớ chạy: bash cleanup-lab3.sh khi xong lab!"
