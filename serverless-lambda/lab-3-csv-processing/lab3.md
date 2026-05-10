# Lab 3: Xu ly data CSV luu vao DynamoDB

## Muc tieu

Tao mot Lambda function nhan notification tu S3 khi co file CSV duoc upload. Lambda doc file CSV, convert tung dong thanh item, va luu vao DynamoDB table.

Luon xu ly:

```text
S3 bucket/csv/<file>.csv -> Lambda -> DynamoDB table employee
```

Sample file `employee.csv`:

```text
emp-001,Linh,1992/05/06,5000000
emp-002,Trang,1993/06/22,6000000
```

Item trong DynamoDB:

```json
{
  "id": "emp-001",
  "name": "Linh",
  "birthday": "1992/05/06",
  "salary": 5000000
}
```

## Kien truc

- S3: noi upload file CSV.
- S3 event trigger: goi Lambda khi co file moi trong `csv/`.
- Lambda: doc CSV va ghi data vao DynamoDB.
- DynamoDB: luu data employee.
- CloudWatch Logs: xem log va debug loi.

## Step 1: Tao DynamoDB table

1. Mo AWS Console -> DynamoDB -> Tables -> Create table.
2. Table name: `employee`.
3. Partition key:
   - Name: `id`
   - Type: `String`
4. Table settings: chon `Customize settings` hoac giu default.
5. Billing mode: `On-demand`.
6. Create table.

## Step 2: Tao S3 bucket

1. Mo AWS Console -> S3 -> Create bucket.
2. Dat ten bucket, vi du: `aws-beginner-csv-processing-<your-name>`.
3. Chon cung region voi Lambda va DynamoDB.
4. Giu public access block mac dinh.
5. Create bucket.
6. Trong bucket, tao folder `csv/`.

## Step 3: Tao IAM role cho Lambda

1. Mo IAM -> Roles -> Create role.
2. Trusted entity type: `AWS service`.
3. Use case: `Lambda`.
4. Gan policy co san: `AWSLambdaBasicExecutionRole`.
5. Dat role name, vi du: `s3-csv-to-dynamodb-role`.
6. Sau khi tao role, mo role vua tao -> Add permissions -> Create inline policy.
7. Chon tab JSON va dung policy sau, thay `<bucket-name>`, `<region>`, `<account-id>` cho dung:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::<bucket-name>/csv/*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:PutItem",
        "dynamodb:BatchWriteItem"
      ],
      "Resource": "arn:aws:dynamodb:<region>:<account-id>:table/employee"
    }
  ]
}
```

8. Dat policy name, vi du: `s3-csv-to-dynamodb-policy`.

## Step 4: Tao Lambda function

1. Mo AWS Lambda -> Functions -> Create function.
2. Chon `Author from scratch`.
3. Function name: `s3-csv-to-dynamodb`.
4. Runtime: `Python 3.12`.
5. Architecture: `x86_64`.
6. Execution role: chon `Use an existing role`.
7. Chon role `s3-csv-to-dynamodb-role`.
8. Create function.

## Step 5: Cau hinh Lambda

Trong Lambda -> Configuration -> Environment variables, them:

```text
TABLE_NAME=employee
INPUT_PREFIX=csv/
```

Trong Configuration -> General configuration:

- Memory: `128 MB` hoac cao hon.
- Timeout: `30 seconds`.

## Step 6: Upload code Lambda

1. Trong Lambda function, mo tab Code.
2. Tao file `lambda_function.py`.
3. Copy noi dung tu file `s3-csv-to-dynamodb.py` trong lab nay vao `lambda_function.py`.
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
5. Prefix: `csv/`.
6. Suffix: `.csv`.
7. Tick vao checkbox xac nhan recursive invocation neu console yeu cau.
8. Add.

## Step 8: Test

1. Upload file `employee.csv` vao folder `csv/` trong S3 bucket.
2. Mo Lambda -> Monitor -> View CloudWatch logs.
3. Kiem tra log co `inserted` dung so dong hop le.
4. Mo DynamoDB -> Tables -> `employee` -> Explore table items.
5. Kiem tra cac item:
   - `emp-001`
   - `emp-002`
   - ...
   - `emp-010`

## Du lieu CSV

Lambda mong moi dong co 4 cot theo thu tu:

```text
id,name,birthday,salary
```

File co the co header:

```text
id,name,birthday,salary
emp-001,Linh,1992/05/06,5000000
```

Hoac khong co header nhu file sample trong lab.

## Troubleshooting

### Loi AccessDenied khi doc S3

Kiem tra Lambda role co quyen:

```text
s3:GetObject
```

tren resource:

```text
arn:aws:s3:::<bucket-name>/csv/*
```

### Loi AccessDenied khi ghi DynamoDB

Kiem tra Lambda role co quyen:

```text
dynamodb:PutItem
dynamodb:BatchWriteItem
```

tren table `employee`.

### Upload file nhung Lambda khong chay

Kiem tra:

- File co nam trong prefix `csv/` khong.
- File co suffix `.csv` khong.
- S3 trigger co dung bucket/prefix/suffix khong.
- Lambda va S3 co cung region khong.

### DynamoDB khong thay du lieu

Kiem tra:

- Table name co dung `employee` khong.
- Bien moi truong `TABLE_NAME` co dung khong.
- Partition key co phai `id` type String khong.
- CloudWatch Logs co bao loi format CSV khong.

### Upload lai cung file

Neu upload lai file co cung `id`, item trong DynamoDB se bi update/overwrite theo partition key `id`. DynamoDB khong tao duplicate cho cung mot key.
