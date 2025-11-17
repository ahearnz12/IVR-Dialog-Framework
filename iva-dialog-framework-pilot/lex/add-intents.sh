#!/bin/bash
set -e

BOT_ID="QPGF53EJUW"
REGION=${AWS_REGION:-us-east-1}

echo "🔧 Adding intents to existing bot..."

# Create intents
echo "Creating intents..."

# DigitIntent
echo "  - Creating DigitIntent..."
DIGIT_INTENT=$(aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name DigitIntent \
  --sample-utterances '[{"utterance":"{DigitData}"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"digit"}]' \
  --region $REGION)

DIGIT_INTENT_ID=$(echo $DIGIT_INTENT | jq -r '.intentId')

# Create slot for DigitIntent
aws lexv2-models create-slot \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $DIGIT_INTENT_ID \
  --slot-name DigitData \
  --slot-type-id AMAZON.Number \
  --value-elicitation-setting '{"slotConstraint":"Required"}' \
  --region $REGION > /dev/null

# YesNoIntent
echo "  - Creating YesNoIntent..."
YESNO_INTENT=$(aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name YesNoIntent \
  --sample-utterances '[{"utterance":"yes"},{"utterance":"no"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"yesno"}]' \
  --region $REGION)

YESNO_INTENT_ID=$(echo $YESNO_INTENT | jq -r '.intentId')

# Create slot for YesNoIntent
aws lexv2-models create-slot \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $YESNO_INTENT_ID \
  --slot-name YesNoData \
  --slot-type-id AMAZON.AlphaNumeric \
  --value-elicitation-setting '{"slotConstraint":"Required"}' \
  --region $REGION > /dev/null

# IVAHelpIntent (renamed to avoid conflict with built-in)
echo "  - Creating IVAHelpIntent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name IVAHelpIntent \
  --sample-utterances '[{"utterance":"help"},{"utterance":"I need help"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"help"}]' \
  --region $REGION > /dev/null

# IVARepIntent
echo "  - Creating IVARepIntent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name IVARepIntent \
  --sample-utterances '[{"utterance":"agent"},{"utterance":"representative"},{"utterance":"talk to someone"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --region $REGION > /dev/null

# MainMenuIntent
echo "  - Creating MainMenuIntent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name MainMenuIntent \
  --sample-utterances '[{"utterance":"main menu"},{"utterance":"start over"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"mainmenu"}]' \
  --region $REGION > /dev/null

# RepeatIntent
echo "  - Creating RepeatIntent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name RepeatIntent \
  --sample-utterances '[{"utterance":"repeat"},{"utterance":"say that again"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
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

echo "✅ Bot built successfully with all intents!"
