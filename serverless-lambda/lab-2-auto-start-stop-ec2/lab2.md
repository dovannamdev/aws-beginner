# Lab 2: Bat tat EC2 instance theo lich

## Muc tieu

Tao mot Lambda function co chuc nang bat hoac tat EC2 instance theo lich. EventBridge Scheduler se trigger Lambda va truyen vao 2 tham so:

```json
{
  "instance_id": "i-xxxxxxxxxxxxxxxxx",
  "action": "START"
}
```

Hoac:

```json
{
  "instance_id": "i-xxxxxxxxxxxxxxxxx",
  "action": "STOP"
}
```

## Kien truc

```text
EventBridge Scheduler -> Lambda -> EC2
```

- EventBridge Scheduler: chay theo lich, vi du moi ngay 08:00 start va 18:00 stop.
- Lambda: nhan event JSON, doc `instance_id` va `action`.
- EC2: instance duoc start hoac stop theo action.
- CloudWatch Logs: xem log va loi khi test.

## Step 1: Chuan bi EC2 instance

1. Mo AWS Console -> EC2 -> Instances.
2. Tao hoac chon mot EC2 instance de test.
3. Copy `Instance ID`, vi du:

```text
i-0123456789abcdef0
```

Luu y:

- Instance phai nam cung region voi Lambda.
- Nen dung instance test de tranh anh huong moi truong that.
- Neu instance dang `terminated` thi khong start lai duoc.

## Step 2: Tao IAM role cho Lambda

1. Mo IAM -> Roles -> Create role.
2. Trusted entity type: `AWS service`.
3. Use case: `Lambda`.
4. Gan policy co san: `AWSLambdaBasicExecutionRole`.
5. Dat role name, vi du: `auto-start-stop-ec2-role`.
6. Sau khi tao role, mo role vua tao -> Add permissions -> Create inline policy.
7. Chon tab JSON va dung policy sau, thay `<region>`, `<account-id>`, `<instance-id>` cho dung:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:StartInstances",
        "ec2:StopInstances"
      ],
      "Resource": "arn:aws:ec2:<region>:<account-id>:instance/<instance-id>"
    }
  ]
}
```

8. Dat policy name, vi du: `auto-start-stop-ec2-policy`.

Neu muon lab nhanh hon, co the dung `Resource: "*"`, nhung cach tot hon la gioi han dung instance can bat/tat.

## Step 3: Tao Lambda function

1. Mo AWS Lambda -> Functions -> Create function.
2. Chon `Author from scratch`.
3. Function name: `auto-start-stop-ec2`.
4. Runtime: `Python 3.12`.
5. Architecture: `x86_64`.
6. Execution role: chon `Use an existing role`.
7. Chon role `auto-start-stop-ec2-role`.
8. Create function.

## Step 4: Upload code Lambda

1. Trong Lambda function, mo tab Code.
2. Tao file `lambda_function.py`.
3. Copy noi dung tu file `auto-start-stop-ec2.py` trong lab nay vao `lambda_function.py`.
4. Dam bao Handler la:

```text
lambda_function.lambda_handler
```

5. Bam Deploy.

## Step 5: Test Lambda thu cong

Trong Lambda -> tab Test -> Create new event.

Test stop:

```json
{
  "instance_id": "i-0123456789abcdef0",
  "action": "STOP"
}
```

Test start:

```json
{
  "instance_id": "i-0123456789abcdef0",
  "action": "START"
}
```

Ket qua thanh cong se co dang:

```json
{
  "instance_id": "i-0123456789abcdef0",
  "action": "STOP",
  "previous_state": "running",
  "current_state": "stopping"
}
```

## Step 6: Tao EventBridge Scheduler de STOP instance

1. Mo Amazon EventBridge -> Scheduler -> Create schedule.
2. Schedule name: `stop-ec2-every-day`.
3. Schedule pattern: chon `Recurring schedule`.
4. Chon cron/rate theo gio mong muon.
5. Target: chon `AWS Lambda`.
6. Lambda function: chon `auto-start-stop-ec2`.
7. Payload:

```json
{
  "instance_id": "i-0123456789abcdef0",
  "action": "STOP"
}
```

8. Tao role cho Scheduler neu console yeu cau. Role nay can quyen invoke Lambda.
9. Create schedule.

## Step 7: Tao EventBridge Scheduler de START instance

Lap lai Step 6 voi schedule moi:

- Schedule name: `start-ec2-every-day`
- Payload:

```json
{
  "instance_id": "i-0123456789abcdef0",
  "action": "START"
}
```

Vi du:

- `start-ec2-every-day`: chay luc 08:00.
- `stop-ec2-every-day`: chay luc 18:00.

## Step 8: Kiem tra

1. Den gio schedule chay, mo EC2 -> Instances.
2. Kiem tra instance state co doi khong.
3. Mo Lambda -> Monitor -> View CloudWatch logs.
4. Kiem tra log co event va result dung khong.

## Troubleshooting

### Loi AccessDenied

Nguyen nhan: Lambda role thieu quyen EC2.

Kiem tra IAM role co cac action:

```text
ec2:StartInstances
ec2:StopInstances
```

Va resource ARN co dung instance ID/region/account khong.

### Lambda chay nhung instance khong doi state

Kiem tra:

- `instance_id` co dung khong.
- Lambda va EC2 co cung region khong.
- `action` co dung `START` hoac `STOP` khong.
- Instance co dang o state hop le khong.

### EventBridge Scheduler khong trigger Lambda

Kiem tra:

- Schedule co dang enabled khong.
- Time zone/cron co dung gio mong muon khong.
- Scheduler target co dung Lambda khong.
- Scheduler execution role co quyen `lambda:InvokeFunction` khong.

### Instance bi tinh phi

EC2 running co the tinh phi. Neu chi test lab, hay stop hoac terminate instance sau khi hoc xong.
