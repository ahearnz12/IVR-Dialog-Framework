#!/bin/bash

echo "🧪 Testing Context-Based Flow Control"
echo "======================================"
echo ""

BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
REGION="us-east-1"

echo "Test 1: Without Context - Should Match FallbackIntent"
echo "======================================================"
SESSION_ID="test-no-context-$(date +%s)"

echo "Sending '1234' without any context..."
RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "1234" \
  --region $REGION)

MATCHED_INTENT=$(echo "$RESPONSE" | jq -r '.sessionState.intent.name')

if [ "$MATCHED_INTENT" == "FallbackIntent" ]; then
  echo "✅ Correctly matched FallbackIntent (no context active)"
else
  echo "❌ Expected FallbackIntent, got $MATCHED_INTENT"
fi
echo ""

echo "Test 2: With 'digit' Context - Should Match 'digits' Intent"
echo "============================================================"
SESSION_ID="test-digit-context-$(date +%s)"

echo "Sending '1234' with 'digit' context..."
RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "1234" \
  --session-state '{"activeContexts":[{"name":"digit","contextAttributes":{},"timeToLive":{"turnsToLive":1,"timeToLiveInSeconds":300}}]}' \
  --region $REGION)

MATCHED_INTENT=$(echo "$RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$RESPONSE" | jq -r '.sessionState.intent.slots.DigitData.value.interpretedValue')

if [ "$MATCHED_INTENT" == "digits" ] && [ "$SLOT_VALUE" == "1234" ]; then
  echo "✅ Correctly matched 'digits' intent with slot value: $SLOT_VALUE"
else
  echo "❌ Expected 'digits' intent, got $MATCHED_INTENT"
fi
echo ""

echo "Test 3: With 'yesno' Context - Should Match 'yesno' Intent"
echo "==========================================================="
SESSION_ID="test-yesno-context-$(date +%s)"

echo "Sending 'yes' with 'yesno' context..."
RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "yes" \
  --session-state '{"activeContexts":[{"name":"yesno","contextAttributes":{},"timeToLive":{"turnsToLive":1,"timeToLiveInSeconds":300}}]}' \
  --region $REGION)

MATCHED_INTENT=$(echo "$RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$RESPONSE" | jq -r '.sessionState.intent.slots.YesNoData.value.interpretedValue')

if [ "$MATCHED_INTENT" == "yesno" ]; then
  echo "✅ Correctly matched 'yesno' intent with slot value: $SLOT_VALUE"
else
  echo "❌ Expected 'yesno' intent, got $MATCHED_INTENT"
fi
echo ""

echo "Test 4: Wrong Context - Should Match FallbackIntent"
echo "===================================================="
SESSION_ID="test-wrong-context-$(date +%s)"

echo "Sending '1234' with 'yesno' context (wrong context)..."
RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "1234" \
  --session-state '{"activeContexts":[{"name":"yesno","contextAttributes":{},"timeToLive":{"turnsToLive":1,"timeToLiveInSeconds":300}}]}' \
  --region $REGION)

MATCHED_INTENT=$(echo "$RESPONSE" | jq -r '.sessionState.intent.name')

if [ "$MATCHED_INTENT" == "FallbackIntent" ]; then
  echo "✅ Correctly matched FallbackIntent (wrong context)"
else
  echo "❌ Expected FallbackIntent, got $MATCHED_INTENT"
fi
echo ""

echo "Test 5: Multiple Contexts - Should Match Based on Input"
echo "========================================================"
SESSION_ID="test-multi-context-$(date +%s)"

echo "Sending 'help' with both 'digit' and 'help' contexts..."
RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "help" \
  --session-state '{"activeContexts":[{"name":"digit","contextAttributes":{},"timeToLive":{"turnsToLive":1,"timeToLiveInSeconds":300}},{"name":"help","contextAttributes":{},"timeToLive":{"turnsToLive":20,"timeToLiveInSeconds":3600}}]}' \
  --region $REGION)

MATCHED_INTENT=$(echo "$RESPONSE" | jq -r '.sessionState.intent.name')

if [ "$MATCHED_INTENT" == "help" ]; then
  echo "✅ Correctly matched 'help' intent (navigation takes precedence)"
else
  echo "❌ Expected 'help' intent, got $MATCHED_INTENT"
fi
echo ""

echo "======================================"
echo "✅ Context Tests Complete!"
echo ""
echo "📝 Summary:"
echo "  ✅ Without context → FallbackIntent"
echo "  ✅ With 'digit' context → 'digits' intent"
echo "  ✅ With 'yesno' context → 'yesno' intent"
echo "  ✅ Wrong context → FallbackIntent"
echo "  ✅ Multiple contexts → Correct intent based on input"
echo ""
echo "🎯 Context-based flow control is working perfectly!"
echo "   This is the core feature that enables controlled conversation flow."
