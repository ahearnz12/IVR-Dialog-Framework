#!/bin/bash

BOT_ID="NA4X6UXYIB"
BOT_VERSION="DRAFT"
LOCALE_ID="en_US"

echo "Adding sample utterances to intents..."

# digits intent
echo ""
echo "Adding utterances to: digits"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id ORQCRPUHPJ \
    --intent-name digits \
    --sample-utterances '[{"utterance":"one"},{"utterance":"two"},{"utterance":"three"}]' \
    --no-cli-pager > /dev/null && echo "  ✅ Added" || echo "  ❌ Failed"

# yesno intent
echo ""
echo "Adding utterances to: yesno"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id P3YE1IHD0I \
    --intent-name yesno \
    --sample-utterances '[{"utterance":"yes"},{"utterance":"no"}]' \
    --no-cli-pager > /dev/null && echo "  ✅ Added" || echo "  ❌ Failed"

# help intent
echo ""
echo "Adding utterances to: help"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id OAAGN5UEHQ \
    --intent-name help \
    --sample-utterances '[{"utterance":"help"},{"utterance":"I need help"}]' \
    --no-cli-pager > /dev/null && echo "  ✅ Added" || echo "  ❌ Failed"

# mainmenu intent
echo ""
echo "Adding utterances to: mainmenu"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id JXVLUPBG1B \
    --intent-name mainmenu \
    --sample-utterances '[{"utterance":"main menu"},{"utterance":"go back"}]' \
    --no-cli-pager > /dev/null && echo "  ✅ Added" || echo "  ❌ Failed"

# agent intent
echo ""
echo "Adding utterances to: agent"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id V52ZPOW1Y3 \
    --intent-name agent \
    --sample-utterances '[{"utterance":"agent"},{"utterance":"representative"}]' \
    --no-cli-pager > /dev/null && echo "  ✅ Added" || echo "  ❌ Failed"

echo ""
echo "Building bot..."
aws lexv2-models build-bot-locale \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --no-cli-pager > /dev/null && echo "✅ Bot build started" || echo "❌ Build failed"
