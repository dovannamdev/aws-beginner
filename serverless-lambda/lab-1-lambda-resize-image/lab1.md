# Lab 1: Resize image duoc upload len S3 tu dong

## Muc tieu

Tao mot Lambda function xu ly anh `.jpg`, `.jpeg`, `.png` duoc upload len S3. Khi nguoi dung upload anh vao thu muc `images/`, Lambda se tu dong resize anh thanh nhieu kich thuoc va luu ket qua lai vao cung bucket.

Luon xu ly:

```text
S3 bucket/images/<file> -> Lambda -> S3 bucket/resized_<size>/<file>
```

Vi du:

```text
images/avatar/cat.png
resized_1000/avatar/cat.png
resized_500/avatar/cat.png
resized_200/avatar/cat.png
resized_100/avatar/cat.png
```

## Kien truc

- S3 source bucket: noi upload anh goc.
- S3 event trigger: goi Lambda khi co file moi trong `images/`.
- Lambda: doc file anh tu S3, resize bang Pillow, upload anh da resize.
- CloudWatch Logs: xem log khi test hoac debug loi.

## Step 1: Tao S3 bucket

1. Mo AWS Console -> S3 -> Create bucket.
2. Dat ten bucket, vi du: `aws-beginner-image-resize-<your-name>`.
3. Chon region ban dang hoc/lab.
4. Giu cac cau hinh mac dinh va tao bucket.
5. Trong bucket, tao folder `images/`.

Luu y: Lambda va S3 bucket nen nam cung region.

## Step 2: Tao IAM role cho Lambda

1. Mo IAM -> Roles -> Create role.
2. Trusted entity type: `AWS service`.
3. Use case: `Lambda`.
4. Gan policy co san: `AWSLambdaBasicExecutionRole`.
5. Dat role name, vi du: `resize-image-lambda-role`.
6. Sau khi tao role, mo role vua tao -> Add permissions -> Create inline policy.
7. Chon tab JSON va dung policy sau, thay `<bucket-name>` bang ten bucket cua ban:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::<bucket-name>/images/*"
    },
    {
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": [
        "arn:aws:s3:::<bucket-name>/resized_1000/*",
        "arn:aws:s3:::<bucket-name>/resized_500/*",
        "arn:aws:s3:::<bucket-name>/resized_200/*",
        "arn:aws:s3:::<bucket-name>/resized_100/*"
      ]
    }
  ]
}
```

8. Dat policy name, vi du: `resize-image-s3-policy`.

## Step 3: Chuan bi Lambda Layer cho Pillow

Lambda can thu vien Pillow de xu ly anh. Neu build layer tren Windows sai platform, Lambda co the bao loi:

```text
cannot import name '_imaging' from 'PIL'
```

Can cai Pillow theo platform Amazon Linux 2.

### Tao folder layer

```bash
mkdir python
```

### Cai Pillow

Neu dung Bash/Git Bash/WSL:

```bash
pip install Pillow --platform manylinux2014_x86_64 --target python --implementation cp --python-version 3.12 --only-binary=:all: --no-deps --upgrade
```

Neu dung PowerShell:

```powershell
pip install Pillow `
    --platform manylinux2014_x86_64 `
    --target python `
    --implementation cp `
    --python-version 3.12 `
    --only-binary=:all: `
    --no-deps `
    --upgrade
```

### Nen thanh file zip

Zip folder `python` thanh file `python.zip`. Cau truc ben trong file zip phai la:

```text
python/
  PIL/
  pillow...
```

### Upload Layer

1. Mo AWS Lambda -> Layers -> Create layer.
2. Name: `python-pillow-layer`.
3. Upload file `python.zip`.
4. Compatible architectures: `x86_64`.
5. Compatible runtimes: `Python 3.12`.
6. Create.

## Step 4: Tao Lambda function

1. Mo AWS Lambda -> Functions -> Create function.
2. Chon `Author from scratch`.
3. Function name: `resize-image-lambda`.
4. Runtime: `Python 3.12`.
5. Architecture: `x86_64`.
6. Execution role: chon `Use an existing role`.
7. Chon role `resize-image-lambda-role`.
8. Create function.

## Step 5: Gan Layer va cau hinh Lambda

1. Trong Lambda function, keo xuong phan Layers.
2. Chon Add a layer.
3. Chon Custom layers.
4. Chon `python-pillow-layer`.
5. Add.
6. Mo Configuration -> General configuration -> Edit:
   - Memory: `512 MB`
   - Timeout: `30 seconds`
7. Save.

## Step 6: Upload code Lambda

1. Mo tab Code trong Lambda function.
2. Tao file code voi ten `lambda_function.py`.
3. Copy noi dung tu file `resize-image-lambda.py` trong lab nay vao `lambda_function.py`.
4. Dam bao Handler la:

```text
lambda_function.lambda_handler
```

5. Bam Deploy.

## Step 7: Them S3 trigger

1. Trong Lambda function, chon Add trigger.
2. Source: `S3`.
3. Bucket: chon bucket da tao.
4. Event types: `All object create events`.
5. Prefix: `images/`.
6. Suffix: de trong de ho tro ca `.jpg`, `.jpeg`, `.png`.
7. Tick vao checkbox xac nhan recursive invocation.
8. Add.

Quan trong: trigger chi dung prefix `images/`, con output nam trong `resized_*/`. Cach nay tranh viec Lambda tu goi lai chinh no khi ghi file resize.

## Step 8: Test

1. Vao S3 bucket.
2. Upload mot anh `.jpg`, `.jpeg`, hoac `.png` vao folder `images/`.
3. Mo CloudWatch Logs cua Lambda de xem log.
4. Quay lai S3 bucket va kiem tra cac folder:
   - `resized_1000/`
   - `resized_500/`
   - `resized_200/`
   - `resized_100/`
5. Tai anh output ve va kiem tra kich thuoc. Canh dai cua anh khong vuot qua size tuong ung.

## Troubleshooting

### Loi: cannot import name '_imaging' from 'PIL'

Nguyen nhan: Pillow layer duoc build sai platform.

Cach sua: tao lai layer bang lenh `pip install Pillow --platform manylinux2014_x86_64 ...`.

### Loi: Task timed out

Nguyen nhan: anh qua lon hoac timeout Lambda qua ngan.

Cach sua: tang timeout len `30-60 seconds` va memory len `512 MB` hoac cao hon.

### Upload file nhung khong thay output

Kiem tra:

- File co nam trong folder `images/` khong.
- File co duoi `.jpg`, `.jpeg`, `.png` khong.
- Lambda trigger co prefix `images/` khong.
- IAM role co quyen `s3:GetObject` va `s3:PutObject` dung bucket khong.
- CloudWatch Logs co bao loi gi khong.

### Lambda bi goi lap lai nhieu lan

Nguyen nhan thuong gap: trigger khong gioi han prefix, nen file output trong `resized_*` cung kich hoat Lambda.

Cach sua: cau hinh S3 trigger voi prefix `images/`.

### Ten file co khoang trang hoac ky tu dac biet

Code da decode S3 object key bang `unquote_plus`, nen ho tro ten file co khoang trang. Tuy nhien khi moi hoc lab, nen dat ten file don gian nhu `sample.jpg` de de debug.
