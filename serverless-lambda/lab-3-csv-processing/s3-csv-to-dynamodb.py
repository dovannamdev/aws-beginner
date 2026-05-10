import csv
import json
import os
from decimal import Decimal
from io import StringIO
from urllib.parse import unquote_plus

import boto3


s3 = boto3.client("s3")
dynamodb = boto3.resource("dynamodb")

TABLE_NAME = os.environ.get("TABLE_NAME", "employee")
INPUT_PREFIX = os.environ.get("INPUT_PREFIX", "csv/")

table = dynamodb.Table(TABLE_NAME)


def is_csv_file(object_key):
    return object_key.lower().endswith(".csv")


def parse_employee_row(row, line_number):
    if len(row) != 4:
        raise ValueError(f"line {line_number}: expected 4 columns, got {len(row)}")

    employee_id, name, birthday, salary = [value.strip() for value in row]
    if not employee_id:
        raise ValueError(f"line {line_number}: id is required")
    if not name:
        raise ValueError(f"line {line_number}: name is required")
    if not birthday:
        raise ValueError(f"line {line_number}: birthday is required")
    if not salary:
        raise ValueError(f"line {line_number}: salary is required")

    try:
        salary_value = Decimal(salary)
    except Exception as error:
        raise ValueError(f"line {line_number}: salary must be a number") from error

    return {
        "id": employee_id,
        "name": name,
        "birthday": birthday,
        "salary": salary_value,
    }


def parse_csv_content(content):
    items = []
    errors = []
    csv_reader = csv.reader(StringIO(content))

    for line_number, row in enumerate(csv_reader, start=1):
        if not row or all(not value.strip() for value in row):
            continue

        if line_number == 1 and [value.strip().lower() for value in row] == [
            "id",
            "name",
            "birthday",
            "salary",
        ]:
            continue

        try:
            items.append(parse_employee_row(row, line_number))
        except ValueError as error:
            errors.append(str(error))

    return items, errors


def process_csv_file(bucket_name, object_key):
    print(f"Processing s3://{bucket_name}/{object_key}")

    if not object_key.startswith(INPUT_PREFIX):
        print(f"Skip object outside '{INPUT_PREFIX}' prefix: {object_key}")
        return {"file": object_key, "inserted": 0, "errors": []}

    if not is_csv_file(object_key):
        print(f"Skip non-CSV file: {object_key}")
        return {"file": object_key, "inserted": 0, "errors": []}

    response = s3.get_object(Bucket=bucket_name, Key=object_key)
    content = response["Body"].read().decode("utf-8-sig")
    items, errors = parse_csv_content(content)

    if items:
        with table.batch_writer(overwrite_by_pkeys=["id"]) as batch:
            for item in items:
                batch.put_item(Item=item)

    result = {
        "file": object_key,
        "inserted": len(items),
        "errors": errors,
    }
    print(f"Result: {json.dumps(result, default=str)}")
    return result


def lambda_handler(event, context):
    print(f"Event received: {json.dumps(event)}")

    results = []
    for record in event.get("Records", []):
        bucket_name = record["s3"]["bucket"]["name"]
        object_key = unquote_plus(record["s3"]["object"]["key"])
        results.append(process_csv_file(bucket_name, object_key))

    total_inserted = sum(result["inserted"] for result in results)
    total_errors = sum(len(result["errors"]) for result in results)

    return {
        "statusCode": 200,
        "body": json.dumps(
            {
                "message": "CSV processing completed",
                "files": len(results),
                "inserted": total_inserted,
                "errors": total_errors,
                "results": results,
            }
        ),
    }
