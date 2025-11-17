#!/bin/bash

FUNCTION_TYPE=${1:-code-hook}
REGION=${AWS_REGION:-us-east-1}

if [ "$FUNCTION_TYPE" = "initializer" ]; then
  LOG_GROUP="/aws/lambda/iva-dialog-initializer-pilot"
  FUNCTION_NAME="dialog-initializer"
elif [ "$FUNCTION_TYPE" = "code-hook" ]; then
  LOG_GROUP="/aws/lambda/iva-dialog-code-hook-pilot"
  FUNCTION_NAME="code-hook"
else
  echo "Usage: $0 [initializer|code-hook]"
  exit 1
fi

echo "📋 Viewing logs for $FUNCTION_NAME..."
echo "Log Group: $LOG_GROUP"
echo ""
echo "Press Ctrl+C to stop"
echo "---"

aws logs tail $LOG_GROUP --follow --region $REGION
