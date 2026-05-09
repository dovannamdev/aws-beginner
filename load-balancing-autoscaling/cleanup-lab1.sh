#!/bin/bash
# =============================================================
# Cleanup Lab1: Xoá toàn bộ ALB, Target Groups, EC2, SG
# Chạy: bash cleanup-lab1.sh
# =============================================================
set -e

REGION="us-east-1"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESOURCE_FILE="$SCRIPT_DIR/.lab1-resources"

if [ ! -f "$RESOURCE_FILE" ]; then
  echo "❌ Không tìm thấy file .lab1-resources"
  echo "   Chạy setup-lab1.sh trước hoặc tạo file thủ công."
  exit 1
fi

source "$RESOURCE_FILE"
echo "🧹 Bắt đầu cleanup Lab1..."
echo ""

echo "1. Xoá ALB..."
aws elbv2 delete-load-balancer --load-balancer-arn $ALB_ARN --region $REGION 2>/dev/null && echo "  ✅ ALB deleted" || echo "  ⚠️ ALB không tồn tại"

echo "2. Đợi ALB xoá xong..."
aws elbv2 wait load-balancers-deleted --load-balancer-arns $ALB_ARN --region $REGION 2>/dev/null
sleep 5
echo "  ✅ Done"

echo "3. Xoá Target Groups..."
aws elbv2 delete-target-group --target-group-arn $TG01_ARN --region $REGION 2>/dev/null && echo "  ✅ tg-01 deleted" || echo "  ⚠️ tg-01 không tồn tại"
aws elbv2 delete-target-group --target-group-arn $TG02_ARN --region $REGION 2>/dev/null && echo "  ✅ tg-02 deleted" || echo "  ⚠️ tg-02 không tồn tại"

echo "4. Terminate EC2..."
aws ec2 terminate-instances --instance-ids $INSTANCE_A $INSTANCE_B --region $REGION > /dev/null 2>&1 && echo "  ✅ EC2 terminating..." || echo "  ⚠️ EC2 không tồn tại"

echo "5. Đợi EC2 terminate..."
aws ec2 wait instance-terminated --instance-ids $INSTANCE_A $INSTANCE_B --region $REGION 2>/dev/null
echo "  ✅ EC2 terminated"

echo "6. Xoá Security Group..."
aws ec2 delete-security-group --group-id $SG_ID --region $REGION 2>/dev/null && echo "  ✅ SG deleted" || echo "  ⚠️ SG không tồn tại"

rm -f "$RESOURCE_FILE"
echo ""
echo "🎉 Cleanup hoàn tất! Tài khoản sạch, $0/ngày."
