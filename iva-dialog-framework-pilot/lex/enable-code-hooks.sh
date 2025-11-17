#!/bin/bash

BOT_ID="NA4X6UXYIB"
BOT_VERSION="DRAFT"
LOCALE_ID="en_US"

echo "Enabling code hooks for all intents..."

# Process each intent individually
echo ""
echo "Processing intent: digits"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id ORQCRPUHPJ \
    --intent-name digits \
    --dialog-code-hook enabled=true \
    --fulfillment-code-hook enabled=true \
    --no-cli-pager > /dev/null && echo "  ✅ Enabled" || echo "  ❌ Failed"

echo ""
echo "Processing intent: yesno"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id P3YE1IHD0I \
    --intent-name yesno \
    --dialog-code-hook enabled=true \
    --fulfillment-code-hook enabled=true \
    --no-cli-pager > /dev/null && echo "  ✅ Enabled" || echo "  ❌ Failed"

echo ""
echo "Processing intent: help"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id OAAGN5UEHQ \
    --intent-name help \
    --dialog-code-hook enabled=true \
    --fulfillment-code-hook enabled=true \
    --no-cli-pager > /dev/null && echo "  ✅ Enabled" || echo "  ❌ Failed"

echo ""
echo "Processing intent: mainmenu"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id JXVLUPBG1B \
    --intent-name mainmenu \
    --dialog-code-hook enabled=true \
    --fulfillment-code-hook enabled=true \
    --no-cli-pager > /dev/null && echo "  ✅ Enabled" || echo "  ❌ Failed"

echo ""
echo "Processing intent: agent"
aws lexv2-models update-intent \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --intent-id V52ZPOW1Y3 \
    --intent-name agent \
    --dialog-code-hook enabled=true \
    --fulfillment-code-hook enabled=true \
    --no-cli-pager > /dev/null && echo "  ✅ Enabled" || echo "  ❌ Failed"

echo ""
echo "Building bot..."
aws lexv2-models build-bot-locale \
    --bot-id $BOT_ID \
    --bot-version $BOT_VERSION \
    --locale-id $LOCALE_ID \
    --output json > /dev/null

if [ $? -eq 0 ]; then
    echo "✅ Bot build started. This may take a few minutes."
    echo ""
    echo "Check build status with:"
    echo "  aws lexv2-models describe-bot-locale --bot-id $BOT_ID --bot-version $BOT_VERSION --locale-id $LOCALE_ID --query 'botLocaleStatus'"
else
    echo "❌ Failed to start bot build"
fi
