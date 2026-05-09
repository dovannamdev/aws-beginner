import json

def lambda_handler(event, context):
    """
    Lambda function xử lý S3 event.
    In ra bucket name, object key và size khi có file mới upload.
    """
    print("=== S3 Event Received ===")
    print(f"Event: {json.dumps(event, indent=2)}")
    
    for record in event['Records']:
        bucket = record['s3']['bucket']['name']
        key = record['s3']['object']['key']
        size = record['s3']['object'].get('size', 'N/A')
        event_name = record.get('eventName', 'Unknown')
        
        print(f"📦 Bucket: {bucket}")
        print(f"📄 Object Key: {key}")
        print(f"📏 Size: {size} bytes")
        print(f"⚡ Event: {event_name}")
    
    return {
        "statusCode": 200,
        "body": json.dumps({"message": "S3 event processed successfully"})
    }
