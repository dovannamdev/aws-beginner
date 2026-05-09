#!/bin/bash
# =============================================================
# Cleanup Lab2: Auto Scaling
# =============================================================
set -e

if [ ! -f ".lab2-resources" ]; then
    echo "⚠️ Không tìm thấy file .lab2-resources!"
    # Vẫn cố gắng xoá nếu có thể
    aws autoscaling delete-auto-scaling-group --auto-scaling-group-name Lab2-ASG --force-delete || true
    exit 1
fi

source .lab2-resources

echo "🗑️ Xóa Auto Scaling Group ($ASG_NAME)..."
aws autoscaling delete-auto-scaling-group --auto-scaling-group-name $ASG_NAME --force-delete

echo "⏳ Chờ ASG xóa xong các instances..."
sleep 30

echo "🗑️ Xóa Launch Template ($LT_ID)..."
aws ec2 delete-launch-template --launch-template-id $LT_ID || true

echo "🗑️ Deregister AMI ($AMI_ID)..."
aws ec2 deregister-image --image-id $AMI_ID || true

echo "✅ Đã xóa sạch tài nguyên Lab 2."
echo "💡 (Nhớ chạy thêm 'bash cleanup-lab1.sh' nếu muốn xóa nốt ALB và EC2 gốc)"
rm -f .lab2-resources
