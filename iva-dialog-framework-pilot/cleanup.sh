#!/bin/bash
set -e

echo "🧹 Cleaning up IVA Dialog Framework Pilot..."
echo ""
echo "⚠️  WARNING: This will delete:"
echo "  • CloudFormation stack (iva-pilot)"
echo "  • All Lambda functions"
echo "  • All DynamoDB tables and data"
echo "  • Lex bot and all configurations"
echo ""

read -p "Are you sure you want to continue? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
  echo "Cleanup cancelled"
  exit 0
fi

echo ""
echo "Starting cleanup..."

# Delete Lex bot
if [ -f "lex/bot-info.json" ]; then
  BOT_ID=$(jq -r '.botId' lex/bot-info.json)
  REGION=$(jq -r '.region' lex/bot-info.json)
  
  echo "Deleting Lex bot..."
  aws lexv2-models delete-bot \
    --bot-id $BOT_ID \
    --skip-resource-in-use-check \
    --region $REGION 2>/dev/null || echo "Bot already deleted or not found"
  
  rm -f lex/bot-info.json
  echo "✅ Lex bot deleted"
else
  echo "No bot-info.json found, skipping Lex bot deletion"
fi

echo ""

# Delete Lambda functions (must be done before stack deletion)
echo "Deleting Lambda functions..."
aws lambda delete-function --function-name iva-dialog-initializer-pilot --region us-east-1 2>/dev/null || echo "  initializer already deleted"
aws lambda delete-function --function-name iva-dialog-code-hook-pilot --region us-east-1 2>/dev/null || echo "  code-hook already deleted"
echo "✅ Lambda functions deleted"
echo ""

# Delete CloudFormation stack
echo "Deleting CloudFormation stack..."
aws cloudformation delete-stack --stack-name iva-pilot --region us-east-1 2>/dev/null || echo "Stack not found"

echo "Waiting for stack deletion (this may take 2-3 minutes)..."
aws cloudformation wait stack-delete-complete --stack-name iva-pilot --region us-east-1 2>/dev/null || echo "Stack deletion complete or already deleted"

echo "✅ CloudFormation stack deleted"
echo ""

# Clean up local build artifacts
echo "Cleaning up local build artifacts..."
rm -f lambda/dialog-initializer/bootstrap lambda/dialog-initializer/function.zip
rm -f lambda/code-hook/bootstrap lambda/code-hook/function.zip
echo "✅ Local artifacts cleaned"
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🎉 Cleanup Complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "All AWS resources have been deleted."
echo ""
echo "To redeploy, run:"
echo "  ./deploy-all.sh"
echo ""
