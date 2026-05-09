#!/bin/bash
# =============================================================
# Lab 5 – Practice Storage Class
# =============================================================
# Lưu ý: không upload file quá lớn
# Bucket sử dụng: s3-lab1-namdo-demo-2026
# =============================================================

BUCKET="s3-lab1-namdo-demo-2026"
PREFIX="lab5-storage-class"

echo "=========================================="
echo "Lab 5 – Practice S3 Storage Class"
echo "=========================================="
echo ""

# Tạo các file test nhỏ
echo "📁 Tạo file test..."
echo "File Standard IA - $(date)" > /tmp/file-standard-ia.txt
echo "File OneZone IA - $(date)" > /tmp/file-onezone-ia.txt
echo "File Glacier Instant Retrieval - $(date)" > /tmp/file-glacier-instant.txt
echo "File Glacier Flexible Retrieval - $(date)" > /tmp/file-glacier-flexible.txt
echo ""

# ---------------------------------------------------------
# Step 1: Upload file với storage class Standard IA
# ---------------------------------------------------------
echo "📤 Step 1: Upload file → STANDARD_IA"
aws s3 cp /tmp/file-standard-ia.txt \
  s3://$BUCKET/$PREFIX/file-standard-ia.txt \
  --storage-class STANDARD_IA
echo ""

# ---------------------------------------------------------
# Step 2: Upload file với storage class OneZone IA
# ---------------------------------------------------------
echo "📤 Step 2: Upload file → ONEZONE_IA"
aws s3 cp /tmp/file-onezone-ia.txt \
  s3://$BUCKET/$PREFIX/file-onezone-ia.txt \
  --storage-class ONEZONE_IA
echo ""

# ---------------------------------------------------------
# Step 3: Upload file với storage class Glacier Instant Retrieval
# ---------------------------------------------------------
echo "📤 Step 3: Upload file → GLACIER_IR (Glacier Instant Retrieval)"
aws s3 cp /tmp/file-glacier-instant.txt \
  s3://$BUCKET/$PREFIX/file-glacier-instant.txt \
  --storage-class GLACIER_IR
echo ""

# ---------------------------------------------------------
# Step 4: Upload file với storage class Glacier Flexible Retrieval
# ---------------------------------------------------------
echo "📤 Step 4: Upload file → GLACIER (Glacier Flexible Retrieval)"
aws s3 cp /tmp/file-glacier-flexible.txt \
  s3://$BUCKET/$PREFIX/file-glacier-flexible.txt \
  --storage-class GLACIER
echo ""

# ---------------------------------------------------------
# Verify: Kiểm tra storage class của tất cả files
# ---------------------------------------------------------
echo "=========================================="
echo "🔍 Verify: Kiểm tra storage class"
echo "=========================================="
aws s3api list-objects-v2 \
  --bucket $BUCKET \
  --prefix $PREFIX/ \
  --query 'Contents[*].{Key:Key,StorageClass:StorageClass,Size:Size}' \
  --output table
echo ""

# ---------------------------------------------------------
# Step 5: Access file Glacier (cần restore trước)
# ---------------------------------------------------------
echo "=========================================="
echo "🧊 Step 5: Access file Glacier Flexible Retrieval"
echo "=========================================="
echo ""
echo "❗ File ở Glacier KHÔNG thể đọc trực tiếp."
echo "   Cần gửi yêu cầu RESTORE trước, rồi chờ vài giờ."
echo ""

echo "📋 Gửi restore request (Expedited - nhanh nhất ~1-5 phút)..."
aws s3api restore-object \
  --bucket $BUCKET \
  --key $PREFIX/file-glacier-flexible.txt \
  --restore-request '{"Days":1,"GlacierJobParameters":{"Tier":"Expedited"}}' \
  2>&1

echo ""
echo "📋 Kiểm tra trạng thái restore..."
aws s3api head-object \
  --bucket $BUCKET \
  --key $PREFIX/file-glacier-flexible.txt \
  --query '{StorageClass:StorageClass,Restore:Restore}' \
  --output json 2>&1

echo ""
echo "💡 Glacier Instant Retrieval có thể đọc ngay (milliseconds):"
echo "   Thử download file Glacier IR..."
aws s3 cp s3://$BUCKET/$PREFIX/file-glacier-instant.txt /tmp/glacier-instant-download.txt 2>&1
if [ $? -eq 0 ]; then
  echo "   ✅ Download thành công! Nội dung:"
  cat /tmp/glacier-instant-download.txt
else
  echo "   ❌ Không thể download"
fi
echo ""

echo "💡 Thử download file Glacier Flexible (sẽ FAIL vì chưa restore xong):"
aws s3 cp s3://$BUCKET/$PREFIX/file-glacier-flexible.txt /tmp/glacier-flexible-download.txt 2>&1
if [ $? -eq 0 ]; then
  echo "   ✅ Download thành công!"
  cat /tmp/glacier-flexible-download.txt
else
  echo "   ❌ Đúng rồi! File Glacier Flexible chưa restore xong → không đọc được"
fi
echo ""

# ---------------------------------------------------------
# Step 6: Xoá các file đã upload
# ---------------------------------------------------------
echo "=========================================="
echo "🗑️  Step 6: Xoá các file đã upload"
echo "=========================================="
read -p "Bấm Enter để xoá tất cả files (hoặc Ctrl+C để huỷ)..."

aws s3 rm s3://$BUCKET/$PREFIX/ --recursive
echo "✅ Đã xoá tất cả files trong $PREFIX/"
echo ""

# Cleanup local temp files
rm -f /tmp/file-standard-ia.txt /tmp/file-onezone-ia.txt \
      /tmp/file-glacier-instant.txt /tmp/file-glacier-flexible.txt \
      /tmp/glacier-instant-download.txt /tmp/glacier-flexible-download.txt

echo "=========================================="
echo "🎉 Lab 5 hoàn thành!"
echo "=========================================="
echo ""
echo "📝 Tổng kết Storage Classes:"
echo "   STANDARD_IA       → Truy cập ít, cần ngay, multi-AZ"
echo "   ONEZONE_IA        → Truy cập ít, cần ngay, single-AZ (rẻ hơn)"
echo "   GLACIER_IR        → Archive, truy cập ngay (milliseconds)"
echo "   GLACIER           → Archive, restore mất vài giờ"
echo "   DEEP_ARCHIVE      → Archive lâu dài, restore mất 12-48 giờ"
