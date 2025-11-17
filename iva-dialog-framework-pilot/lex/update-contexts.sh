#!/bin/bash
set -e

BOT_ID="NA4X6UXYIB"
REGION=${AWS_REGION:-us-east-1}

echo "🔧 Updating intent contexts..."

# Get intent IDs
DIGITS_ID=$(aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region $REGION | jq -r '.intentSummaries[] | select(.intentName=="digits") | .intentId')
YESNO_ID=$(aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region $REGION | jq -r '.intentSummaries[] | select(.intentName=="yesno") | .intentId')
HELP_ID=$(aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region $REGION | jq -r '.intentSummaries[] | select(.intentName=="help") | .intentId')
AGENT_ID=$(aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region $REGION | jq -r '.intentSummaries[] | select(.intentName=="agent") | .intentId')
MAINMENU_ID=$(aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region $REGION | jq -r '.intentSummaries[] | select(.intentName=="mainmenu") | .intentId')

# Get slot IDs for intents that have slots
DIGITS_SLOT_ID=$(aws lexv2-models list-slots --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --intent-id $DIGITS_ID --region $REGION | jq -r '.slotSummaries[0].slotId')
YESNO_SLOT_ID=$(aws lexv2-models list-slots --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --intent-id $YESNO_ID --region $REGION | jq -r '.slotSummaries[0].slotId')

echo "  - Updating digits intent with context..."
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $DIGITS_ID \
  --intent-name digits \
  --sample-utterances '[{"utterance":"{DigitData}"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"digit"}]' \
  --slot-priorities "[{\"priority\":1,\"slotId\":\"$DIGITS_SLOT_ID\"}]" \
  --region $REGION > /dev/null

echo "  - Updating yesno intent with context..."
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $YESNO_ID \
  --intent-name yesno \
  --sample-utterances '[{"utterance":"yes"},{"utterance":"no"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"yesno"}]' \
  --slot-priorities "[{\"priority\":1,\"slotId\":\"$YESNO_SLOT_ID\"}]" \
  --region $REGION > /dev/null

echo "  - Updating help intent with context..."
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $HELP_ID \
  --intent-name help \
  --sample-utterances '[{"utterance":"help"},{"utterance":"I need help"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"help"}]' \
  --region $REGION > /dev/null

echo "  - Updating agent intent with context..."
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $AGENT_ID \
  --intent-name agent \
  --sample-utterances '[{"utterance":"agent"},{"utterance":"representative"},{"utterance":"talk to someone"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"agent"}]' \
  --region $REGION > /dev/null

echo "  - Updating mainmenu intent with context..."
aws lexv2-models update-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id $MAINMENU_ID \
  --intent-name mainmenu \
  --sample-utterances '[{"utterance":"main menu"},{"utterance":"start over"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --input-contexts '[{"name":"mainmenu"}]' \
  --region $REGION > /dev/null

echo "✅ Contexts updated"

# Rebuild bot
echo "Building bot..."
aws lexv2-models build-bot-locale \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --region $REGION

echo "Waiting for bot to build..."
aws lexv2-models wait bot-locale-built \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --region $REGION

echo "✅ Bot rebuilt with contexts!"
