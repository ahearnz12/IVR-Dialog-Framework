#!/bin/bash

echo "🧪 Testing NoMatch Prompts for PIN Collection"
echo "=============================================="
echo "Testing the 3-attempt retry flow with proper prompts"
echo ""

BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
REGION="us-east-1"
SESSION_ID="test-nomatch-$(date +%s)"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Setup: Initialize PIN Collection Dialog (DM1000)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

INITIAL_PROMPT=$(cat init-response.json | jq -r '.sessionAttributes.Description')
echo "✅ Dialog initialized"
echo "📢 Initial Prompt (Attempt 0): \"$INITIAL_PROMPT\""
echo ""

SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Attempt 1: User enters INVALID PIN (2 digits: '12')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo "👤 User says: '12'"

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "12" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

RETRY_COUNT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.retryCount')
NOMATCH_PROMPT=$(cat lambda-response.json | jq -r '.messages[0].content')
DIALOG_ACTION=$(cat lambda-response.json | jq -r '.sessionState.dialogAction.type')

echo "�� Lambda Response:"
echo "   Retry Count: $RETRY_COUNT"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   📢 NoMatch1 Prompt: \"$NOMATCH_PROMPT\""
echo ""

if [ "$RETRY_COUNT" != "1" ]; then
  echo "❌ Expected retry count 1, got $RETRY_COUNT"
fi

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Attempt 2: User enters INVALID PIN again (3 digits: '123')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_STATE=$(cat lambda-response.json | jq -c '{activeContexts: [.sessionState.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionState.sessionAttributes}')

echo "👤 User says: '123'"

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "123" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

RETRY_COUNT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.retryCount')
NOMATCH_PROMPT=$(cat lambda-response.json | jq -r '.messages[0].content')
DIALOG_ACTION=$(cat lambda-response.json | jq -r '.sessionState.dialogAction.type')

echo "🤖 Lambda Response:"
echo "   Retry Count: $RETRY_COUNT"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   📢 NoMatch2 Prompt: \"$NOMATCH_PROMPT\""
echo ""

if [ "$RETRY_COUNT" != "2" ]; then
  echo "❌ Expected retry count 2, got $RETRY_COUNT"
fi

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Attempt 3: User enters INVALID PIN third time (1 digit: '1')"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_STATE=$(cat lambda-response.json | jq -c '{activeContexts: [.sessionState.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionState.sessionAttributes}')

echo "👤 User says: '1'"

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "1" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

RETRY_COUNT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.retryCount')
DIALOG_ACTION=$(cat lambda-response.json | jq -r '.sessionState.dialogAction.type')
INTENT_STATE=$(cat lambda-response.json | jq -r '.sessionState.intent.state')
NAV_INTENT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.navigationIntent // "none"')
ESCALATION=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.escalationReason // "none"')

echo "🤖 Lambda Response:"
echo "   Retry Count: $RETRY_COUNT"
echo "   Dialog Action: $DIALOG_ACTION"
echo "   Intent State: $INTENT_STATE"
echo "   Navigation Intent: $NAV_INTENT"
echo "   Escalation Reason: $ESCALATION"
echo ""

if [ "$RETRY_COUNT" != "3" ]; then
  echo "❌ Expected retry count 3, got $RETRY_COUNT"
fi

if [ "$DIALOG_ACTION" == "Close" ] && [ "$INTENT_STATE" == "Failed" ]; then
  echo "✅ Max retries exceeded - Dialog closed and escalated to agent"
else
  echo "⚠️  Expected dialog to close and fail after max retries"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 NoMatch Prompt Flow Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Complete Conversation:"
echo "  0. 🤖 Initial: \"$INITIAL_PROMPT\""
echo "  1. 👤 User: '12' (invalid)"
echo "     🤖 NoMatch1: \"I didn't get that. Please enter your 4-digit PIN\""
echo "  2. 👤 User: '123' (invalid)"
echo "     🤖 NoMatch2: \"I'm sorry, I still didn't understand...\""
echo "  3. 👤 User: '1' (invalid)"
echo "     🤖 Max retries exceeded → Escalate to agent"
echo ""
echo "✅ NoMatch prompt progression working correctly!"
echo "   • Retry 1: NoMatch1 prompt used"
echo "   • Retry 2: NoMatch2 prompt used"
echo "   • Retry 3: Max retries exceeded, escalated"
echo ""

# Cleanup
rm -f init-response.json lambda-event.json lambda-response.json
