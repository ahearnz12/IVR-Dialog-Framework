#!/bin/bash
set -e

echo "📝 Loading sample data into DynamoDB..."

REGION=${AWS_REGION:-us-east-1}
CONFIG_TABLE="iva-dialog-config-pilot"

# Load dialog configs
echo "Loading dialog configurations..."

echo "  - Loading DM1000 (PIN collection)..."
aws dynamodb put-item \
  --table-name $CONFIG_TABLE \
  --item file://dialog-configs/DM1000-pin.json \
  --region $REGION

echo "  - Loading DM1001 (Yes/No confirmation)..."
aws dynamodb put-item \
  --table-name $CONFIG_TABLE \
  --item file://dialog-configs/DM1001-yesno.json \
  --region $REGION

echo "✅ Dialog configurations loaded successfully!"
echo ""

# Load prompts
echo "Loading prompts..."
bash load-prompts.sh

echo ""
echo "✅ All sample data loaded successfully!"
echo ""
echo "Verify data:"
echo "  aws dynamodb scan --table-name $CONFIG_TABLE --region $REGION"
echo "  aws dynamodb scan --table-name iva-prompts-pilot --region $REGION"
