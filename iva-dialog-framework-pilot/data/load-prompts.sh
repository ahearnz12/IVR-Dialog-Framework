#!/bin/bash
set -e

echo "📝 Loading prompts into DynamoDB..."

REGION=${AWS_REGION:-us-east-1}
PROMPT_TABLE="iva-prompts-pilot"

# Load prompts
echo "Loading common prompts..."

echo "  - Loading HELP_GENERAL..."
aws dynamodb put-item \
  --table-name $PROMPT_TABLE \
  --item file://prompts/common-prompts.json \
  --region $REGION

echo "  - Loading AGENT_TRANSFER..."
aws dynamodb put-item \
  --table-name $PROMPT_TABLE \
  --item file://prompts/agent-transfer.json \
  --region $REGION

echo "  - Loading MAIN_MENU..."
aws dynamodb put-item \
  --table-name $PROMPT_TABLE \
  --item file://prompts/main-menu.json \
  --region $REGION

echo "  - Loading ERROR_GENERAL..."
aws dynamodb put-item \
  --table-name $PROMPT_TABLE \
  --item file://prompts/error-general.json \
  --region $REGION

echo "  - Loading TIMEOUT_GENERAL..."
aws dynamodb put-item \
  --table-name $PROMPT_TABLE \
  --item file://prompts/timeout.json \
  --region $REGION

echo "✅ Prompts loaded successfully!"
echo ""
echo "Verify data:"
echo "  aws dynamodb scan --table-name $PROMPT_TABLE --region $REGION"
