import json
import os
from io import BytesIO
from urllib.parse import unquote_plus

import boto3
from PIL import Image


s3_client = boto3.client("s3")

INPUT_PREFIX = os.environ.get("INPUT_PREFIX", "images/")
def parse_image_sizes(value):
    return [int(size.strip()) for size in value.split(",") if size.strip()]


SIZES = parse_image_sizes(os.environ.get("IMAGE_SIZES", "1000,500,200,100"))
SUPPORTED_EXTENSIONS = {
    ".jpg": ("JPEG", "image/jpeg"),
    ".jpeg": ("JPEG", "image/jpeg"),
    ".png": ("PNG", "image/png"),
}


def get_image_settings(object_key):
    _, extension = os.path.splitext(object_key.lower())
    return SUPPORTED_EXTENSIONS.get(extension)


def build_destination_key(original_key, max_size):
    relative_key = original_key[len(INPUT_PREFIX) :]
    return f"resized_{max_size}/{relative_key}"


def resize_and_upload(source_bucket, source_key, image_bytes, max_size, output_format, content_type):
    with Image.open(BytesIO(image_bytes)) as original_image:
        resized_image = original_image.copy()
        resized_image.thumbnail((max_size, max_size), Image.Resampling.LANCZOS)

        if output_format == "JPEG" and resized_image.mode != "RGB":
            resized_image = resized_image.convert("RGB")

        output_file = BytesIO()
        save_options = {"format": output_format}
        if output_format == "JPEG":
            save_options.update({"quality": 90, "optimize": True})
        elif output_format == "PNG":
            save_options.update({"optimize": True})

        resized_image.save(output_file, **save_options)
        output_file.seek(0)

        destination_key = build_destination_key(source_key, max_size)
        s3_client.put_object(
            Bucket=source_bucket,
            Key=destination_key,
            Body=output_file,
            ContentType=content_type,
        )

        print(
            f"Created s3://{source_bucket}/{destination_key} "
            f"with size {resized_image.size[0]}x{resized_image.size[1]}"
        )


def process_record(record):
    bucket_name = record["s3"]["bucket"]["name"]
    object_key = unquote_plus(record["s3"]["object"]["key"])

    print(f"Processing s3://{bucket_name}/{object_key}")

    if not object_key.startswith(INPUT_PREFIX):
        print(f"Skip object outside '{INPUT_PREFIX}' prefix: {object_key}")
        return

    if object_key == INPUT_PREFIX:
        print("Skip folder placeholder object")
        return

    image_settings = get_image_settings(object_key)
    if image_settings is None:
        print(f"Skip unsupported file type: {object_key}")
        return

    output_format, content_type = image_settings
    response = s3_client.get_object(Bucket=bucket_name, Key=object_key)
    image_bytes = response["Body"].read()

    for max_size in SIZES:
        resize_and_upload(
            bucket_name,
            object_key,
            image_bytes,
            max_size,
            output_format,
            content_type,
        )


def lambda_handler(event, context):
    print(f"Event received: {json.dumps(event)}")

    for record in event.get("Records", []):
        process_record(record)

    return {
        "statusCode": 200,
        "body": json.dumps({"message": "Resize completed"}),
    }
