#!/bin/bash
set -e

echo "🤖 Creating Lex V2 Bot..."

# Get AWS account ID
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGION=${AWS_REGION:-us-east-1}

# Get Lambda ARN directly
CODE_HOOK_ARN=$(aws lambda get-function \
  --function-name iva-dialog-code-hook-pilot \
  --query 'Configuration.FunctionArn' \
  --output text \
  --region $REGION 2>/dev/null)

if [ -z "$CODE_HOOK_ARN" ]; then
  echo "❌ Error: Could not find code-hook Lambda function"
  echo "Make sure Lambda functions are deployed"
  exit 1
fi

echo "Using Lambda ARN: $CODE_HOOK_ARN"

# Create bot
echo "Creating bot..."
BOT_RESPONSE=$(aws lexv2-models create-bot \
  --bot-name iva-dialog-pilot \
  --role-arn arn:aws:iam::${ACCOUNT_ID}:role/aws-service-role/lexv2.amazonaws.com/AWSServiceRoleForLexV2Bots_* \
  --data-privacy '{"childDirected":false}' \
  --idle-session-ttl-in-seconds 300 \
  --region $REGION)

BOT_ID=$(echo $BOT_RESPONSE | jq -r '.botId')
echo "✅ Bot created with ID: $BOT_ID"

# Wait a bit for bot to be ready
sleep 5

# Create locale
echo "Creating locale en_US..."
aws lexv2-models create-bot-locale \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --nlu-intent-confidence-threshold 0.4 \
  --region $REGION

# Wait for locale to be created
echo "Waiting for locale to be ready..."
aws lexv2-models wait bot-locale-created \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --region $REGION

echo "✅ Locale created"

# Create intents
echo "Creating intents..."

# digits
echo "  - Creating digits intent..."
DIGITS_INTENT=$(aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name digits \
  --sample-utterances '[{"utterance":"{DigitData}"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"digit"}]' \
  --region $REGION)

DIGITS_INTENT_ID=$(echo $DIGITS_INTENT | jq -r '.intentId')

# Create slot for digits
DIGITS_SLOT=$(aws lexv2-models create-slot \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $DIGITS_INTENT_ID \
  --slot-name DigitData \
  --slot-type-id AMAZON.Number \
  --value-elicitation-setting '{"slotConstraint":"Required","slotCaptureSetting":{"captureNextStep":{"dialogAction":{"type":"EndConversation"}}}}' \
  --region $REGION)

DIGITS_SLOT_ID=$(echo $DIGITS_SLOT | jq -r '.slotId')

# Update intent to set slot priority
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $DIGITS_INTENT_ID \
  --intent-name digits \
  --slot-priorities "[{\"priority\":1,\"slotId\":\"$DIGITS_SLOT_ID\"}]" \
  --region $REGION > /dev/null

# yesno
echo "  - Creating yesno intent..."
YESNO_INTENT=$(aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name yesno \
  --sample-utterances '[{"utterance":"yes"},{"utterance":"no"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"yesno"}]' \
  --region $REGION)

YESNO_INTENT_ID=$(echo $YESNO_INTENT | jq -r '.intentId')

# Create slot for yesno
YESNO_SLOT=$(aws lexv2-models create-slot \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $YESNO_INTENT_ID \
  --slot-name YesNoData \
  --slot-type-id AMAZON.AlphaNumeric \
  --value-elicitation-setting '{"slotConstraint":"Required","slotCaptureSetting":{"captureNextStep":{"dialogAction":{"type":"EndConversation"}}}}' \
  --region $REGION)

YESNO_SLOT_ID=$(echo $YESNO_SLOT | jq -r '.slotId')

# Update intent to set slot priority
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $YESNO_INTENT_ID \
  --intent-name yesno \
  --slot-priorities "[{\"priority\":1,\"slotId\":\"$YESNO_SLOT_ID\"}]" \
  --region $REGION > /dev/null

# help
echo "  - Creating help intent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name help \
  --sample-utterances '[{"utterance":"help"},{"utterance":"I need help"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"help"}]' \
  --region $REGION > /dev/null

# agent
echo "  - Creating agent intent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name agent \
  --sample-utterances '[{"utterance":"agent"},{"utterance":"representative"},{"utterance":"talk to someone"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --region $REGION > /dev/null

# mainmenu
echo "  - Creating mainmenu intent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name mainmenu \
  --sample-utterances '[{"utterance":"main menu"},{"utterance":"start over"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"mainmenu"}]' \
  --region $REGION > /dev/null

echo "✅ Intents created"

# Build bot
echo "Building bot..."
aws lexv2-models build-bot-locale \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --region $REGION

echo "Waiting for bot to build (this may take 2-3 minutes)..."
aws lexv2-models wait bot-locale-built \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --region $REGION

echo "✅ Bot built successfully"

# Create bot version
echo "Creating bot version..."
VERSION_RESPONSE=$(aws lexv2-models create-bot-version \
  --bot-id $BOT_ID \
  --bot-version-locale-specification '{"en_US":{"sourceBotVersion":"DRAFT"}}' \
  --region $REGION)

BOT_VERSION=$(echo $VERSION_RESPONSE | jq -r '.botVersion')
echo "✅ Bot version $BOT_VERSION created"

# Wait for version to be ready
echo "Waiting for version to be ready..."
sleep 15

# Create alias
echo "Creating bot alias..."
ALIAS_RESPONSE=$(aws lexv2-models create-bot-alias \
  --bot-id $BOT_ID \
  --bot-alias-name TestAlias \
  --bot-version "$BOT_VERSION" \
  --bot-alias-locale-settings "{\"en_US\":{\"enabled\":true,\"codeHookSpecification\":{\"lambdaCodeHook\":{\"lambdaARN\":\"${CODE_HOOK_ARN}\",\"codeHookInterfaceVersion\":\"1.0\"}}}}" \
  --region $REGION)

ALIAS_ID=$(echo $ALIAS_RESPONSE | jq -r '.botAliasId')
echo "✅ Alias created with ID: $ALIAS_ID"

# Save bot info
cat > bot-info.json <<EOF
{
  "botId": "$BOT_ID",
  "botAliasId": "$ALIAS_ID",
  "botVersion": "$BOT_VERSION",
  "region": "$REGION",
  "codeHookArn": "$CODE_HOOK_ARN"
}
EOF

echo ""
echo "🎉 Bot creation complete!"
echo ""
echo "Bot ID: $BOT_ID"
echo "Alias ID: $ALIAS_ID"
echo "Region: $REGION"
echo ""
echo "Bot info saved to: lex/bot-info.json"
echo ""
echo "Test your bot with:"
echo "  ./scripts/test-bot.sh"
