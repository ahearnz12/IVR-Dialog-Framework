#!/bin/bash
set -e

echo "📦 Creating Lambda functions..."

REGION=${AWS_REGION:-us-east-1}
ENV="pilot"

# Get IAM role ARN from CloudFormation
ROLE_ARN=$(aws cloudformation describe-stacks \
  --stack-name iva-pilot \
  --query 'Stacks[0].Outputs[?OutputKey==`LambdaRoleArn`].OutputValue' \
  --output text \
  --region $REGION)

if [ -z "$ROLE_ARN" ]; then
  echo "❌ Error: Could not find Lambda role ARN from CloudFormation stack"
  exit 1
fi

echo "Using IAM Role: $ROLE_ARN"

# Get table names
CONFIG_TABLE=$(aws cloudformation describe-stacks \
  --stack-name iva-pilot \
  --query 'Stacks[0].Outputs[?OutputKey==`ConfigTableName`].OutputValue' \
  --output text \
  --region $REGION)

STATE_TABLE=$(aws cloudformation describe-stacks \
  --stack-name iva-pilot \
  --query 'Stacks[0].Outputs[?OutputKey==`StateTableName`].OutputValue' \
  --output text \
  --region $REGION)

PROMPT_TABLE=$(aws cloudformation describe-stacks \
  --stack-name iva-pilot \
  --query 'Stacks[0].Outputs[?OutputKey==`PromptTableName`].OutputValue' \
  --output text \
  --region $REGION)

# Create dialog-initializer function
echo "Creating dialog-initializer function..."
aws lambda create-function \
  --function-name iva-dialog-initializer-${ENV} \
  --runtime provided.al2 \
  --role $ROLE_ARN \
  --handler bootstrap \
  --timeout 30 \
  --memory-size 512 \
  --environment "Variables={CONFIG_TABLE=$CONFIG_TABLE,STATE_TABLE=$STATE_TABLE,PROMPT_TABLE=$PROMPT_TABLE,ENVIRONMENT=$ENV}" \
  --zip-file fileb://lambda/dialog-initializer/function.zip \
  --region $REGION 2>/dev/null || echo "Function already exists, will update code later"

# Create code-hook function
echo "Creating code-hook function..."
aws lambda create-function \
  --function-name iva-dialog-code-hook-${ENV} \
  --runtime provided.al2 \
  --role $ROLE_ARN \
  --handler bootstrap \
  --timeout 30 \
  --memory-size 512 \
  --environment "Variables={CONFIG_TABLE=$CONFIG_TABLE,STATE_TABLE=$STATE_TABLE,PROMPT_TABLE=$PROMPT_TABLE,ENVIRONMENT=$ENV}" \
  --zip-file fileb://lambda/code-hook/function.zip \
  --region $REGION 2>/dev/null || echo "Function already exists, will update code later"

# Add Lex invoke permissions
echo "Adding Lex invoke permissions..."
aws lambda add-permission \
  --function-name iva-dialog-code-hook-${ENV} \
  --statement-id LexInvokePermission \
  --action lambda:InvokeFunction \
  --principal lexv2.amazonaws.com \
  --region $REGION 2>/dev/null || echo "Permission already exists"

aws lambda add-permission \
  --function-name iva-dialog-initializer-${ENV} \
  --statement-id LexInvokePermission \
  --action lambda:InvokeFunction \
  --principal lexv2.amazonaws.com \
  --region $REGION 2>/dev/null || echo "Permission already exists"

echo "✅ Lambda functions created successfully!"
