#!/bin/bash
set -e

BOT_ID="QPGF53EJUW"
REGION=${AWS_REGION:-us-east-1}

echo "🔧 Adding missing intents to existing bot..."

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

# IVARepeatIntent (renamed to avoid conflict with built-in)
echo "  - Creating IVARepeatIntent..."
aws lexv2-models create-intent \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-name IVARepeatIntent \
  --sample-utterances '[{"utterance":"repeat"},{"utterance":"say that again"}]' \
  --fulfillment-code-hook '{"enabled":true}' \
  --region $REGION > /dev/null

echo "✅ Missing intents created"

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
