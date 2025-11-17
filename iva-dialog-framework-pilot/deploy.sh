#!/bin/bash
set -e

echo "🚀 Deploying IVA Dialog Framework Pilot..."
echo ""

# Check prerequisites
echo "Checking prerequisites..."
command -v aws >/dev/null 2>&1 || { echo "❌ AWS CLI not found. Please install it first."; exit 1; }
command -v go >/dev/null 2>&1 || { echo "❌ Go not found. Please install Go 1.21+"; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "❌ jq not found. Please install jq for JSON processing"; exit 1; }

# Check AWS credentials
aws sts get-caller-identity >/dev/null 2>&1 || { echo "❌ AWS credentials not configured. Run 'aws configure'"; exit 1; }

echo "✅ Prerequisites check passed"
echo ""

# Step 1: Deploy CloudFormation stack
echo "📦 Step 1/6: Deploying CloudFormation stack..."
cd infrastructure

STACK_EXISTS=$(aws cloudformation describe-stacks --stack-name iva-pilot 2>/dev/null || echo "")

if [ -z "$STACK_EXISTS" ]; then
  echo "Creating new stack..."
  aws cloudformation create-stack \
    --stack-name iva-pilot \
    --template-body file://stack-simple.yaml \
    --parameters file://parameters.json \
    --capabilities CAPABILITY_NAMED_IAM

  echo "Waiting for stack creation (this may take 2-3 minutes)..."
  aws cloudformation wait stack-create-complete --stack-name iva-pilot
  echo "✅ Stack created"
else
  echo "Stack already exists, updating..."
  aws cloudformation update-stack \
    --stack-name iva-pilot \
    --template-body file://stack-simple.yaml \
    --parameters file://parameters.json \
    --capabilities CAPABILITY_NAMED_IAM 2>/dev/null || echo "No updates needed"
  
  echo "Waiting for stack update..."
  aws cloudformation wait stack-update-complete --stack-name iva-pilot 2>/dev/null || echo "✅ Stack up to date"
fi

cd ..
echo ""

# Step 2: Build Lambda functions
echo "🔨 Step 2/6: Building Lambda functions..."
chmod +x scripts/build-lambdas.sh
./scripts/build-lambdas.sh
echo ""

# Step 3: Create Lambda functions in AWS
echo "� Sttep 3/6: Creating Lambda functions..."
chmod +x scripts/create-lambda-functions.sh
./scripts/create-lambda-functions.sh
echo ""

# Step 4: Deploy Lambda code
echo "📤 Step 4/6: Deploying Lambda code..."
chmod +x scripts/deploy-lambdas.sh
./scripts/deploy-lambdas.sh
echo ""

# Step 5: Create Lex bot
echo "🤖 Step 5/6: Creating Lex bot..."
cd lex
chmod +x create-bot.sh

if [ -f "bot-info.json" ]; then
  echo "Bot already exists (bot-info.json found)"
  echo "To recreate, delete lex/bot-info.json and run again"
else
  ./create-bot.sh
fi

cd ..
echo ""

# Step 6: Load sample data
echo "📝 Step 6/6: Loading sample data..."
cd data
chmod +x load-data.sh
./load-data.sh
cd ..
echo ""

# Print summary
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🎉 Deployment Complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

if [ -f "lex/bot-info.json" ]; then
  BOT_ID=$(jq -r '.botId' lex/bot-info.json)
  ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
  
  echo "📊 Deployment Summary:"
  echo "  • CloudFormation Stack: iva-pilot"
  echo "  • Lambda Functions: iva-dialog-initializer-pilot, iva-dialog-code-hook-pilot"
  echo "  • DynamoDB Tables: iva-dialog-config-pilot, iva-dialog-state-pilot, iva-prompts-pilot"
  echo "  • Lex Bot ID: $BOT_ID"
  echo "  • Lex Alias ID: $ALIAS_ID"
  echo ""
  echo "🧪 Next Steps:"
  echo "  1. Test the bot:"
  echo "     ./scripts/test-bot.sh"
  echo ""
  echo "  2. View logs:"
  echo "     ./scripts/logs.sh code-hook"
  echo ""
  echo "  3. Test in AWS Console:"
  echo "     https://console.aws.amazon.com/lexv2/home?region=us-east-1#bot/$BOT_ID"
  echo ""
fi

echo "📚 Documentation: See README.md for more details"
echo ""
echo "🧹 To clean up everything:"
echo "   ./cleanup.sh"
echo ""
