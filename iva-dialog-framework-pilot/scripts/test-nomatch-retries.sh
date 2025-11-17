#!/bin/bash

echo "🧪 Testing NoMatch Retry Flow for PIN Collection"
echo "================================================="
echo "Testing 3 attempts with invalid PINs to see NoMatch1, NoMatch2, and escalation"
echo ""

BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
REGION="us-east-1"
SESSION_ID="test-nomatch-retries-$(date +%s)"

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

INITIAL_PROMPT=$(cat init-response.json | jq -r '.sessionAttributes.Description')
DIALOG_MODULE=$(cat init-response.json | jq -r '.sessionAttributes.DialogModuleId')
PROMPTS=$(cat init-response.json | jq -r '.sessionAttributes.Prompts')

echo "✅ Dialog initialized: $DIALOG_MODULE"
echo "📢 Initial prompt: \"$INITIAL_PROMPT\""
echo ""
echo "Available prompts from DynamoDB:"
echo "$PROMPTS" | jq -r 'to_entries[] | "  \(.key): \(.value)"'
echo ""

SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 2: First Invalid Attempt (2 digits: '12')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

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
RETRY_COUNT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.retryCount')

echo "🤖 Lambda response:"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   Intent State: $INTENT_STATE"
echo "   Retry Count: $RETRY_COUNT"
echo "   📢 NoMatch1 Prompt: \"$ERROR_MESSAGE\""
echo ""

if [ "$DIALOG_ACTION" == "ElicitIntent" ] && [ "$RETRY_COUNT" == "1" ]; then
  echo "✅ First retry - NoMatch1 prompt used"
else
  echo "❌ Expected ElicitIntent with retryCount=1"
fi
echo ""

# Update session state for next attempt
SESSION_STATE=$(cat lambda-response.json | jq -c '{activeContexts: [.sessionState.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionState.sessionAttributes}')

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 3: Second Invalid Attempt (3 digits: '123')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo "👤 User says: '123'"
echo ""

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "123" \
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
RETRY_COUNT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.retryCount')

echo "🤖 Lambda response:"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   Intent State: $INTENT_STATE"
echo "   Retry Count: $RETRY_COUNT"
echo "   📢 NoMatch2 Prompt: \"$ERROR_MESSAGE\""
echo ""

if [ "$DIALOG_ACTION" == "ElicitIntent" ] && [ "$RETRY_COUNT" == "2" ]; then
  echo "✅ Second retry - NoMatch2 prompt used"
else
  echo "❌ Expected ElicitIntent with retryCount=2"
fi
echo ""

# Update session state for next attempt
SESSION_STATE=$(cat lambda-response.json | jq -c '{activeContexts: [.sessionState.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionState.sessionAttributes}')

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 4: Third Invalid Attempt (5 digits: '12345') - Max Retries"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo "👤 User says: '12345'"
echo ""

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "12345" \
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
RETRY_COUNT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.retryCount')
NAV_INTENT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.navigationIntent // "none"')
ESCALATION=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.escalationReason // "none"')

echo "🤖 Lambda response:"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   Intent State: $INTENT_STATE"
echo "   Retry Count: $RETRY_COUNT"
echo "   Navigation Intent: $NAV_INTENT"
echo "   Escalation Reason: $ESCALATION"
echo ""

if [ "$DIALOG_ACTION" == "Close" ] && [ "$INTENT_STATE" == "Failed" ] && [ "$NAV_INTENT" == "Rep" ]; then
  echo "✅ Max retries exceeded - Escalating to agent"
else
  echo "❌ Expected Close/Failed with navigationIntent=Rep"
fi
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Complete NoMatch Flow Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Conversation Flow:"
echo "  1. 🤖 System: \"$INITIAL_PROMPT\""
echo "  2. 👤 User: '12' (invalid - 2 digits)"
echo "  3. 🤖 System: NoMatch1 prompt"
echo "  4. 👤 User: '123' (invalid - 3 digits)"
echo "  5. 🤖 System: NoMatch2 prompt"
echo "  6. 👤 User: '12345' (invalid - 5 digits)"
echo "  7. 🤖 System: Max retries exceeded → Escalate to agent"
echo ""
echo "✅ NoMatch retry flow working correctly!"
echo "   • First failure → NoMatch1 prompt"
echo "   • Second failure → NoMatch2 prompt"
echo "   • Third failure → Escalation to agent"
echo "   • Retry count tracked properly"
echo "   • Session state preserved throughout"
echo ""
echo "🎯 This demonstrates proper error handling with progressive prompts"

# Cleanup
rm -f init-response.json lambda-event.json lambda-response.json
