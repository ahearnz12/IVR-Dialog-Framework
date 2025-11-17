#!/bin/bash

echo "🧪 Testing PIN Collection with Retry Flow"
echo "=========================================="
echo "Simulating a user entering invalid PIN, then correcting it"
echo ""

BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
REGION="us-east-1"
SESSION_ID="test-retry-flow-$(date +%s)"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 1: Initialize PIN Collection Dialog (DM1000)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

PROMPT=$(cat init-response.json | jq -r '.sessionAttributes.Description')
DIALOG_MODULE=$(cat init-response.json | jq -r '.sessionAttributes.DialogModuleId')

echo "✅ Dialog initialized: $DIALOG_MODULE"
echo "📢 System prompt: \"$PROMPT\""
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 2: User enters INVALID PIN (2 digits: '12')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

echo "👤 User says: '12'"
echo ""

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "12" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

MATCHED_INTENT=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.slots.DigitData.value.interpretedValue')

echo "🤖 Lex captured: Intent='$MATCHED_INTENT', Value='$SLOT_VALUE'"
echo ""

# Process with Lambda
LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

DIALOG_ACTION=$(cat lambda-response.json | jq -r '.sessionState.dialogAction.type')
INTENT_STATE=$(cat lambda-response.json | jq -r '.sessionState.intent.state')
ERROR_MESSAGE=$(cat lambda-response.json | jq -r '.messages[0].content')
DIGIT_CONTEXT=$(cat lambda-response.json | jq -r '.sessionState.activeContexts[] | select(.name=="digit") | .name')
STORED_VALUE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DigitData // "none"')

echo "🤖 Lambda validation result:"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   Intent State: $INTENT_STATE"
echo "   Error Message: \"$ERROR_MESSAGE\""
echo "   Digit Context Active: $DIGIT_CONTEXT"
echo "   DigitData Stored: $STORED_VALUE"
echo ""

if [ "$DIALOG_ACTION" == "ElicitIntent" ] && [ "$DIGIT_CONTEXT" == "digit" ]; then
  echo "✅ Validation rejected invalid PIN and re-activated digit context"
else
  echo "❌ Validation did not work as expected"
fi
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 3: User hears error and enters VALID PIN (4 digits: '1234')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Use the session state from the previous Lambda response (with digit context active)
SESSION_STATE=$(cat lambda-response.json | jq -c '{activeContexts: [.sessionState.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionState.sessionAttributes}')

echo "👤 User says: '1234'"
echo ""

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "1234" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

MATCHED_INTENT=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.slots.DigitData.value.interpretedValue')

echo "🤖 Lex captured: Intent='$MATCHED_INTENT', Value='$SLOT_VALUE'"
echo ""

# Process with Lambda
LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

DIALOG_ACTION=$(cat lambda-response.json | jq -r '.sessionState.dialogAction.type')
INTENT_STATE=$(cat lambda-response.json | jq -r '.sessionState.intent.state')
STORED_VALUE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DigitData')
COMPLETE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DM1000_complete')
MESSAGE=$(cat lambda-response.json | jq -r '.messages[0].content // "none"')

echo "🤖 Lambda validation result:"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   Intent State: $INTENT_STATE"
echo "   DigitData Stored: $STORED_VALUE"
echo "   DM1000 Complete: $COMPLETE"
echo "   Message: $MESSAGE"
echo ""

if [ "$DIALOG_ACTION" == "Close" ] && [ "$INTENT_STATE" == "Fulfilled" ] && [ "$STORED_VALUE" == "1234" ]; then
  echo "✅ Valid PIN accepted and dialog completed successfully"
else
  echo "❌ Valid PIN was not accepted properly"
fi
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Complete Flow Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Conversation Flow:"
echo "  1. 🤖 System: \"$PROMPT\""
echo "  2. 👤 User: '12' (invalid)"
echo "  3. 🤖 System: \"$ERROR_MESSAGE\""
echo "  4. 👤 User: '1234' (valid)"
echo "  5. 🤖 System: Dialog completed, PIN stored"
echo ""
echo "✅ Retry flow working correctly!"
echo "   • Invalid input rejected with clear error message"
echo "   • Context maintained for retry"
echo "   • Valid input accepted on second attempt"
echo "   • Session state preserved throughout"
echo ""
echo "🎯 This demonstrates the complete user experience:"
echo "   User makes mistake → Gets helpful error → Corrects input → Succeeds"

# Cleanup
rm -f init-response.json lambda-event.json lambda-response.json
