#!/bin/bash

# Diagnostic script for Connect flow issues
# This script checks common problems that cause flows to fail

set -e

echo "=========================================="
echo "Connect Flow Diagnostic Tool"
echo "=========================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

LAMBDA_INIT="iva-dialog-initializer-pilot"
LAMBDA_HOOK="iva-dialog-code-hook-pilot"
CONFIG_TABLE="iva-dialog-configs-pilot"
BOT_ID="NA4X6UXYIB"
BOT_ALIAS_ID="GHHMAD5OJB"

# Test 1: Check Lambda Functions Exist
echo "Test 1: Checking Lambda functions..."
if aws lambda get-function --function-name $LAMBDA_INIT &>/dev/null; then
    echo -e "${GREEN}✓${NC} Initializer Lambda exists"
else
    echo -e "${RED}✗${NC} Initializer Lambda NOT FOUND"
    exit 1
fi

if aws lambda get-function --function-name $LAMBDA_HOOK &>/dev/null; then
    echo -e "${GREEN}✓${NC} Code Hook Lambda exists"
else
    echo -e "${RED}✗${NC} Code Hook Lambda NOT FOUND"
    exit 1
fi
echo ""

# Test 2: Check Lambda Environment Variables
echo "Test 2: Checking Lambda environment variables..."
ENV_VARS=$(aws lambda get-function-configuration \
    --function-name $LAMBDA_INIT \
    --query 'Environment.Variables' \
    --output json)

if echo "$ENV_VARS" | jq -e '.CONFIG_TABLE' &>/dev/null; then
    CONFIG_TABLE_VAR=$(echo "$ENV_VARS" | jq -r '.CONFIG_TABLE')
    echo -e "${GREEN}✓${NC} CONFIG_TABLE = $CONFIG_TABLE_VAR"
else
    echo -e "${RED}✗${NC} CONFIG_TABLE not set"
fi

if echo "$ENV_VARS" | jq -e '.BOT_ID' &>/dev/null; then
    BOT_ID_VAR=$(echo "$ENV_VARS" | jq -r '.BOT_ID')
    echo -e "${GREEN}✓${NC} BOT_ID = $BOT_ID_VAR"
else
    echo -e "${RED}✗${NC} BOT_ID not set"
fi

if echo "$ENV_VARS" | jq -e '.BOT_ALIAS_ID' &>/dev/null; then
    BOT_ALIAS_ID_VAR=$(echo "$ENV_VARS" | jq -r '.BOT_ALIAS_ID')
    echo -e "${GREEN}✓${NC} BOT_ALIAS_ID = $BOT_ALIAS_ID_VAR"
else
    echo -e "${RED}✗${NC} BOT_ALIAS_ID not set"
fi
echo ""

# Test 3: Check DynamoDB Table and Data
echo "Test 3: Checking DynamoDB configuration..."
if aws dynamodb describe-table --table-name $CONFIG_TABLE &>/dev/null; then
    echo -e "${GREEN}✓${NC} DynamoDB table exists: $CONFIG_TABLE"
else
    echo -e "${RED}✗${NC} DynamoDB table NOT FOUND: $CONFIG_TABLE"
    exit 1
fi

# Check if GR1000 exists
if aws dynamodb get-item \
    --table-name $CONFIG_TABLE \
    --key '{"DialogModuleId": {"S": "GR1000"}}' \
    --query 'Item' &>/dev/null; then
    echo -e "${GREEN}✓${NC} GR1000 configuration exists"
else
    echo -e "${RED}✗${NC} GR1000 configuration NOT FOUND"
    echo -e "${YELLOW}→${NC} Run: cd data && ./load-data.sh"
fi

# Check if DM1000 exists
if aws dynamodb get-item \
    --table-name $CONFIG_TABLE \
    --key '{"DialogModuleId": {"S": "DM1000"}}' \
    --query 'Item' &>/dev/null; then
    echo -e "${GREEN}✓${NC} DM1000 configuration exists"
else
    echo -e "${RED}✗${NC} DM1000 configuration NOT FOUND"
fi

# Check if DM1001 exists
if aws dynamodb get-item \
    --table-name $CONFIG_TABLE \
    --key '{"DialogModuleId": {"S": "DM1001"}}' \
    --query 'Item' &>/dev/null; then
    echo -e "${GREEN}✓${NC} DM1001 configuration exists"
else
    echo -e "${RED}✗${NC} DM1001 configuration NOT FOUND"
fi
echo ""

# Test 4: Check Lex Bot
echo "Test 4: Checking Lex bot..."
if aws lexv2-models describe-bot --bot-id $BOT_ID &>/dev/null; then
    BOT_STATUS=$(aws lexv2-models describe-bot --bot-id $BOT_ID --query 'botStatus' --output text)
    echo -e "${GREEN}✓${NC} Lex bot exists (status: $BOT_STATUS)"
else
    echo -e "${RED}✗${NC} Lex bot NOT FOUND: $BOT_ID"
fi

if aws lexv2-models describe-bot-alias \
    --bot-id $BOT_ID \
    --bot-alias-id $BOT_ALIAS_ID &>/dev/null; then
    ALIAS_STATUS=$(aws lexv2-models describe-bot-alias \
        --bot-id $BOT_ID \
        --bot-alias-id $BOT_ALIAS_ID \
        --query 'botAliasStatus' --output text)
    echo -e "${GREEN}✓${NC} Lex bot alias exists (status: $ALIAS_STATUS)"
else
    echo -e "${RED}✗${NC} Lex bot alias NOT FOUND: $BOT_ALIAS_ID"
fi
echo ""

# Test 5: Test Lambda Invocation
echo "Test 5: Testing Lambda invocation..."
PAYLOAD='{
  "Details": {
    "ContactData": {
      "ContactId": "test-diagnostic-123",
      "Attributes": {}
    },
    "Parameters": {
      "DialogModuleId": "GR1000"
    }
  }
}'

echo "Invoking $LAMBDA_INIT with GR1000..."
RESPONSE=$(aws lambda invoke \
    --function-name $LAMBDA_INIT \
    --payload "$PAYLOAD" \
    --cli-binary-format raw-in-base64-out \
    /tmp/lambda-response.json 2>&1)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓${NC} Lambda invoked successfully"
    
    # Check response content
    if [ -f /tmp/lambda-response.json ]; then
        RESPONSE_CONTENT=$(cat /tmp/lambda-response.json)
        
        # Check for error in response
        if echo "$RESPONSE_CONTENT" | jq -e '.errorMessage' &>/dev/null; then
            ERROR_MSG=$(echo "$RESPONSE_CONTENT" | jq -r '.errorMessage')
            echo -e "${RED}✗${NC} Lambda returned error: $ERROR_MSG"
            echo ""
            echo "Full response:"
            cat /tmp/lambda-response.json | jq .
        else
            # Check for expected fields
            if echo "$RESPONSE_CONTENT" | jq -e '.prompt' &>/dev/null; then
                PROMPT=$(echo "$RESPONSE_CONTENT" | jq -r '.prompt')
                echo -e "${GREEN}✓${NC} Response contains prompt: \"$PROMPT\""
            else
                echo -e "${YELLOW}⚠${NC} Response missing 'prompt' field"
            fi
            
            if echo "$RESPONSE_CONTENT" | jq -e '.DialogModuleId' &>/dev/null; then
                echo -e "${GREEN}✓${NC} Response contains DialogModuleId"
            else
                echo -e "${YELLOW}⚠${NC} Response missing 'DialogModuleId' field"
            fi
            
            if echo "$RESPONSE_CONTENT" | jq -e '.activeContexts' &>/dev/null; then
                echo -e "${GREEN}✓${NC} Response contains activeContexts"
            else
                echo -e "${YELLOW}⚠${NC} Response missing 'activeContexts' field"
            fi
            
            echo ""
            echo "Full Lambda response:"
            cat /tmp/lambda-response.json | jq .
        fi
    fi
else
    echo -e "${RED}✗${NC} Lambda invocation failed"
    echo "$RESPONSE"
fi
echo ""

# Test 6: Check Lambda Permissions
echo "Test 6: Checking Lambda IAM permissions..."
ROLE_ARN=$(aws lambda get-function-configuration \
    --function-name $LAMBDA_INIT \
    --query 'Role' \
    --output text)

ROLE_NAME=$(echo $ROLE_ARN | awk -F'/' '{print $NF}')
echo "Lambda role: $ROLE_NAME"

# Check for DynamoDB permissions
POLICIES=$(aws iam list-attached-role-policies --role-name $ROLE_NAME --query 'AttachedPolicies[*].PolicyName' --output text)
echo "Attached policies: $POLICIES"

# Check inline policies
INLINE_POLICIES=$(aws iam list-role-policies --role-name $ROLE_NAME --query 'PolicyNames' --output text)
if [ -n "$INLINE_POLICIES" ]; then
    echo "Inline policies: $INLINE_POLICIES"
fi
echo ""

# Test 7: Check Recent Lambda Errors
echo "Test 7: Checking recent Lambda errors..."
echo "Last 10 log events from $LAMBDA_INIT:"
aws logs tail /aws/lambda/$LAMBDA_INIT --since 10m --format short 2>/dev/null | tail -20 || echo "No recent logs found"
echo ""

# Summary
echo "=========================================="
echo "Diagnostic Summary"
echo "=========================================="
echo ""
echo "If you see any ${RED}✗${NC} or ${YELLOW}⚠${NC} above, those are likely causes of the issue."
echo ""
echo "Common fixes:"
echo "1. If DynamoDB data is missing: cd data && ./load-data.sh"
echo "2. If Lambda env vars are missing: Check infrastructure/stack.yaml"
echo "3. If Lambda returns error: Check CloudWatch logs with ./scripts/logs.sh initializer"
echo "4. If prompt field is missing: Lambda may need redeployment"
echo ""
echo "To see live logs during a test call:"
echo "  ./scripts/logs.sh initializer"
echo ""
