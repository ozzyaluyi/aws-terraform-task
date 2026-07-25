"""Minimal Lambda handler that returns the current UTC time as JSON."""
import json
from datetime import datetime, timezone


def lambda_handler(event, context):
    now = datetime.now(timezone.utc).isoformat()
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({
            "service": "aws-terraform-task serverless component",
            "utc_time": now,
        }),
    }
