#!/bin/bash
# =============================================================
# Cleanup Lab4: Xoá Parameter Group
# Chạy: bash cleanup-lab4.sh
# =============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab4-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy .lab4-resources"
  exit 1
fi

source "$RESOURCE_FILE"
echo "🧹 Cleanup Lab4 Parameter Group..."

# Nếu có instances đang dùng param group, revert về default trước
LAB3_FILE="$SCRIPT_DIR/.lab3-resources"
if [ -f "$LAB3_FILE" ]; then
  source "$LAB3_FILE"
  DEFAULT_PG="default.aurora-mysql8.0"
  
  for INST in $WRITER_ID $READER_ID; do
    CURRENT_PG=$(aws rds describe-db-instances \
      --db-instance-identifier $INST \
      --query 'DBInstances[0].DBParameterGroups[0].DBParameterGroupName' \
      --output text --region $REGION 2>/dev/null || echo "not-found")
    
    if [ "$CURRENT_PG" = "$PARAM_GROUP_NAME" ]; then
      echo "  → Revert $INST về default param group..."
      aws rds modify-db-instance \
        --db-instance-identifier $INST \
        --db-parameter-group-name $DEFAULT_PG \
        --apply-immediately \
        --region $REGION > /dev/null 2>&1 || true
    fi
  done
  sleep 5
fi

# Xoá param group
echo "  → Xoá Parameter Group: $PARAM_GROUP_NAME"
aws rds delete-db-parameter-group \
  --db-parameter-group-name $PARAM_GROUP_NAME \
  --region $REGION 2>/dev/null \
  && echo "  ✅ Deleted" \
  || echo "  ⚠️ Không tồn tại hoặc đang được sử dụng"

rm -f "$RESOURCE_FILE"
echo ""
echo "🎉 Cleanup Lab4 hoàn tất!"
