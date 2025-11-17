#!/bin/bash

BOT_ID="NA4X6UXYIB"
BOT_VERSION="DRAFT"
LOCALE_ID="en_US"

echo "Enabling code hooks for digits intent..."

# Get current intent configuration
INTENT_JSON=$(aws lexv2-models describe-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id ORQCRPUHPJ \
    --output json)

# Extract necessary fields
INTENT_NAME=$(echo $INTENT_JSON | jq -r '.intentName')
SLOT_PRIORITIES=$(echo $INTENT_JSON | jq '.slotPriorities // []')
SAMPLE_UTTERANCES=$(echo $INTENT_JSON | jq '.sampleUtterances // []')

# Update with code hooks enabled
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id ORQCRPUHPJ \
    --intent-name "$INTENT_NAME" \
    --slot-priorities "$SLOT_PRIORITIES" \
    --sample-utterances "$SAMPLE_UTTERANCES" \
    --dialog-code-hook '{"enabled":true}' \
    --fulfillment-code-hook '{"enabled":true}' \
    --no-cli-pager

echo ""
echo "Checking if hooks are enabled..."
aws lexv2-models describe-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id ORQCRPUHPJ \
    --query '[intentName,dialogCodeHook.enabled,fulfillmentCodeHook.enabled]' \
    --output json
