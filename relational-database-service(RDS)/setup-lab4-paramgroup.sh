#!/bin/bash
# =============================================================
# Lab4 RDS: Parameter Groups
# Tạo custom Parameter Group, set thông số, apply cho cluster
# Chạy: bash setup-lab4-paramgroup.sh
# =============================================================
set -e

REGION="us-east-1"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Dùng cluster Lab3 đang chạy (nếu có), hoặc chạy standalone
RESOURCE_FILE="$SCRIPT_DIR/.lab3-resources"
if [ -f "$RESOURCE_FILE" ]; then
  source "$RESOURCE_FILE"
  echo "📦 Sử dụng cluster Lab3: $CLUSTER_ID"
else
  echo "⚠️  Không tìm thấy Lab3 cluster."
  echo "   Lab này sẽ tạo Parameter Group nhưng không apply."
  CLUSTER_ID=""
  WRITER_ID=""
  READER_ID=""
fi

PARAM_GROUP_NAME="lab4-custom-params"
# Aurora MySQL 8.0 dùng family aurora-mysql8.0
PARAM_FAMILY="aurora-mysql8.0"

echo ""
echo "🚀 Lab4: RDS Parameter Groups"
echo "============================================="
echo ""

# --- Step 1: Tạo custom DB Parameter Group ---
echo "📦 Step 1: Tạo Custom DB Parameter Group..."
echo "  Family: $PARAM_FAMILY"

aws rds create-db-parameter-group \
  --db-parameter-group-name $PARAM_GROUP_NAME \
  --db-parameter-group-family $PARAM_FAMILY \
  --description "Lab4 Custom Parameter Group - tuned MySQL settings" \
  --region $REGION > /dev/null

echo "  ✅ Đã tạo: $PARAM_GROUP_NAME"

# --- Step 2: Set các thông số ---
echo ""
echo "📦 Step 2: Cấu hình thông số..."

echo "  → max_connections = 100"
aws rds modify-db-parameter-group \
  --db-parameter-group-name $PARAM_GROUP_NAME \
  --parameters "ParameterName=max_connections,ParameterValue=100,ApplyMethod=pending-reboot" \
  --region $REGION > /dev/null

echo "  → max_allowed_packet = 100000000 (~100MB)"
aws rds modify-db-parameter-group \
  --db-parameter-group-name $PARAM_GROUP_NAME \
  --parameters "ParameterName=max_allowed_packet,ParameterValue=100000000,ApplyMethod=pending-reboot" \
  --region $REGION > /dev/null

echo "  → long_query_time = 0.5 (giây)"
aws rds modify-db-parameter-group \
  --db-parameter-group-name $PARAM_GROUP_NAME \
  --parameters "ParameterName=long_query_time,ParameterValue=0.5,ApplyMethod=pending-reboot" \
  --region $REGION > /dev/null

echo "  → slow_query_log = 1 (enabled)"
aws rds modify-db-parameter-group \
  --db-parameter-group-name $PARAM_GROUP_NAME \
  --parameters "ParameterName=slow_query_log,ParameterValue=1,ApplyMethod=pending-reboot" \
  --region $REGION > /dev/null

echo "  ✅ Đã set xong 4 thông số!"

# --- Step 3: Verify thông số ---
echo ""
echo "📦 Step 3: Verify thông số đã set..."
echo ""
echo "  ┌──────────────────────┬──────────────────┐"
echo "  │ Parameter            │ Value            │"
echo "  ├──────────────────────┼──────────────────┤"

for PARAM in max_connections max_allowed_packet long_query_time slow_query_log; do
  VALUE=$(aws rds describe-db-parameters \
    --db-parameter-group-name $PARAM_GROUP_NAME \
    --query "Parameters[?ParameterName=='$PARAM'].ParameterValue" \
    --output text --region $REGION)
  printf "  │ %-20s │ %-16s │\n" "$PARAM" "$VALUE"
done

echo "  └──────────────────────┴──────────────────┘"

# --- Step 4: Apply cho cluster instances (nếu có) ---
if [ -n "$WRITER_ID" ]; then
  echo ""
  echo "📦 Step 4: Apply Parameter Group cho cluster instances..."
  
  echo "  → Apply cho Writer: $WRITER_ID"
  aws rds modify-db-instance \
    --db-instance-identifier $WRITER_ID \
    --db-parameter-group-name $PARAM_GROUP_NAME \
    --apply-immediately \
    --region $REGION > /dev/null
  echo "  ✅ Writer đã apply"

  echo "  → Apply cho Reader: $READER_ID"
  aws rds modify-db-instance \
    --db-instance-identifier $READER_ID \
    --db-parameter-group-name $PARAM_GROUP_NAME \
    --apply-immediately \
    --region $REGION > /dev/null
  echo "  ✅ Reader đã apply"
  
  echo ""
  echo "  ⏳ Đợi instances apply xong..."
  sleep 10

  # Kiểm tra status
  for INST in $WRITER_ID $READER_ID; do
    PG_STATUS=$(aws rds describe-db-instances \
      --db-instance-identifier $INST \
      --query 'DBInstances[0].DBParameterGroups[0].ParameterApplyStatus' \
      --output text --region $REGION)
    PG_NAME=$(aws rds describe-db-instances \
      --db-instance-identifier $INST \
      --query 'DBInstances[0].DBParameterGroups[0].DBParameterGroupName' \
      --output text --region $REGION)
    echo "  📊 $INST: group=$PG_NAME status=$PG_STATUS"
  done
else
  echo ""
  echo "📦 Step 4: Bỏ qua (không có cluster đang chạy)"
fi

# --- Output ---
echo ""
echo "============================================="
echo "🎉 Lab4 Parameter Groups hoàn tất!"
echo "============================================="
echo ""
echo "  📋 Tóm tắt:"
echo "     Parameter Group: $PARAM_GROUP_NAME"
echo "     Family:          $PARAM_FAMILY"
echo "     max_connections:  100"
echo "     max_allowed_packet: 100MB"
echo "     long_query_time:  0.5s (query > 0.5s = slow)"
echo "     slow_query_log:   enabled"
if [ -n "$WRITER_ID" ]; then
  echo "     Applied to:      $WRITER_ID, $READER_ID"
fi
echo ""
echo "  💡 Kiến thức:"
echo "     → Parameter Group = cách tuning MySQL/Aurora"
echo "     → Thay đổi có thể cần reboot instance"
echo "     → Mỗi engine version có family riêng"
echo "     → Không thể sửa default group, phải tạo custom"

# Lưu info
echo "PARAM_GROUP_NAME=$PARAM_GROUP_NAME" > "$SCRIPT_DIR/.lab4-resources"
echo "PARAM_FAMILY=$PARAM_FAMILY" >> "$SCRIPT_DIR/.lab4-resources"
echo "REGION=$REGION" >> "$SCRIPT_DIR/.lab4-resources"
