#!/bin/bash

echo "🧪 Testing Digit Validation (4-digit PIN requirement)"
echo "====================================================="
echo ""

BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
REGION="us-east-1"

FAILED=0
PASSED=0

# Helper function to check test result
check_result() {
  local TEST_NAME=$1
  local EXPECTED=$2
  local ACTUAL=$3
  
  if [ "$EXPECTED" == "$ACTUAL" ]; then
    echo "  ✅ $TEST_NAME: $ACTUAL"
    PASSED=$((PASSED + 1))
  else
    echo "  ❌ $TEST_NAME: Expected '$EXPECTED', got '$ACTUAL'"
    FAILED=$((FAILED + 1))
  fi
}

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 1: Valid 4-digit PIN (1234)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_ID="test-valid-pin-$(date +%s)"

# Initialize dialog
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

# Send valid 4-digit PIN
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

echo "Lex matched intent: $MATCHED_INTENT with value: $SLOT_VALUE"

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
MESSAGE=$(cat lambda-response.json | jq -r '.messages[0].content // "none"')

echo ""
echo "Lambda Response:"
check_result "Dialog Action" "Close" "$DIALOG_ACTION"
check_result "Intent State" "Fulfilled" "$INTENT_STATE"
check_result "Stored DigitData" "1234" "$STORED_VALUE"
echo "  ℹ️  Validation Message: $MESSAGE"
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 2: Invalid PIN - Too Short (2 digits: 12)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_ID="test-invalid-short-$(date +%s)"

# Initialize dialog
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

# Send invalid 2-digit PIN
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

echo "Lex matched intent: $MATCHED_INTENT with value: $SLOT_VALUE"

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
STORED_VALUE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DigitData // "not-stored"')
MESSAGE=$(cat lambda-response.json | jq -r '.messages[0].content // "none"')
CONTEXT_ACTIVE=$(cat lambda-response.json | jq -r '.sessionState.activeContexts[] | select(.name=="digit") | .name // "none"')

echo ""
echo "Lambda Response:"
check_result "Dialog Action" "ElicitIntent" "$DIALOG_ACTION"
check_result "Intent State" "InProgress" "$INTENT_STATE"
check_result "DigitData NOT stored" "not-stored" "$STORED_VALUE"
check_result "Validation Message" "Please enter exactly 4 digits for your PIN." "$MESSAGE"
check_result "Digit context re-activated" "digit" "$CONTEXT_ACTIVE"
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 3: Invalid PIN - Too Long (5 digits: 12345)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_ID="test-invalid-long-$(date +%s)"

# Initialize dialog
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

# Send invalid 5-digit PIN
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

echo "Lex matched intent: $MATCHED_INTENT with value: $SLOT_VALUE"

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
STORED_VALUE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DigitData // "not-stored"')
MESSAGE=$(cat lambda-response.json | jq -r '.messages[0].content // "none"')
CONTEXT_ACTIVE=$(cat lambda-response.json | jq -r '.sessionState.activeContexts[] | select(.name=="digit") | .name // "none"')

echo ""
echo "Lambda Response:"
check_result "Dialog Action" "ElicitIntent" "$DIALOG_ACTION"
check_result "Intent State" "InProgress" "$INTENT_STATE"
check_result "DigitData NOT stored" "not-stored" "$STORED_VALUE"
check_result "Validation Message" "Please enter exactly 4 digits for your PIN." "$MESSAGE"
check_result "Digit context re-activated" "digit" "$CONTEXT_ACTIVE"
echo ""

# Cleanup
rm -f init-response.json lambda-event.json lambda-response.json

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Validation Test Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Total Checks: $((PASSED + FAILED))"
echo "✅ Passed: $PASSED"
echo "❌ Failed: $FAILED"
echo ""

if [ $FAILED -eq 0 ]; then
  echo "🎉 All Validation Tests Passed!"
  echo ""
  echo "✅ Valid 4-digit PIN accepted"
  echo "✅ 2-digit PIN rejected with error message"
  echo "✅ 5-digit PIN rejected with error message"
  echo "✅ Digit context re-activated for retry"
  echo ""
  echo "🔒 PIN validation is working correctly!"
  exit 0
else
  echo "⚠️  Some validation tests failed. Review output above."
  exit 1
fi
