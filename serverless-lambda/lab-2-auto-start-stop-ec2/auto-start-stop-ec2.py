import json

import boto3


ec2 = boto3.client("ec2")
VALID_ACTIONS = {"START", "STOP"}


def normalize_action(action):
    if not isinstance(action, str):
        raise ValueError("action must be START or STOP")

    normalized_action = action.strip().upper()
    if normalized_action not in VALID_ACTIONS:
        raise ValueError("action must be START or STOP")

    return normalized_action


def get_instance_id(event):
    instance_id = event.get("instance_id")
    if not isinstance(instance_id, str) or not instance_id.strip():
        raise ValueError("instance_id is required")

    return instance_id.strip()


def change_instance_state(instance_id, action):
    if action == "START":
        response = ec2.start_instances(InstanceIds=[instance_id])
        current_state = response["StartingInstances"][0]["CurrentState"]["Name"]
        previous_state = response["StartingInstances"][0]["PreviousState"]["Name"]
    else:
        response = ec2.stop_instances(InstanceIds=[instance_id])
        current_state = response["StoppingInstances"][0]["CurrentState"]["Name"]
        previous_state = response["StoppingInstances"][0]["PreviousState"]["Name"]

    return {
        "instance_id": instance_id,
        "action": action,
        "previous_state": previous_state,
        "current_state": current_state,
    }


def lambda_handler(event, context):
    print(f"Event received: {json.dumps(event)}")

    try:
        instance_id = get_instance_id(event)
        action = normalize_action(event.get("action"))
        result = change_instance_state(instance_id, action)
        print(f"Result: {json.dumps(result)}")

        return {
            "statusCode": 200,
            "body": json.dumps(result),
        }
    except ValueError as error:
        print(f"Bad request: {error}")
        return {
            "statusCode": 400,
            "body": json.dumps({"message": str(error)}),
        }
    except Exception as error:
        print(f"Failed to change EC2 state: {error}")
        raise
