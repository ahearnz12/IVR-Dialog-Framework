#!/bin/bash

echo "🧪 Testing Complete IVA Dialog Framework"
echo "========================================="
echo "Testing 3 Dialog Flows:"
echo "  1. GR1000 - Language Selection"
echo "  2. DM1000 - PIN Collection"
echo "  3. DM1001 - PIN Confirmation"
echo ""

BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)
REGION="us-east-1"
BASE_SESSION_ID="test-complete-flow-$(date +%s)"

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
echo "Flow 1: GR1000 - Language Selection"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_ID="${BASE_SESSION_ID}-gr1000"

echo "Step 1: Initialize Language Selection Dialog"
echo "--------------------------------------------"
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"GR1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

DIALOG_MODULE=$(cat init-response.json | jq -r '.sessionAttributes.DialogModuleId')
FEATURE=$(cat init-response.json | jq -r '.sessionAttributes.Feature')
CONTEXTS=$(cat init-response.json | jq -r '.activeContexts | map(.name) | join(",")')

echo "Initialization Results:"
check_result "Dialog Module" "GR1000" "$DIALOG_MODULE"
check_result "Feature" "Greeting" "$FEATURE"
check_result "Contexts include 'digit'" "true" "$(echo $CONTEXTS | grep -q 'digit' && echo 'true' || echo 'false')"
echo ""

echo "Step 2: User selects language (digit '1' for English)"
echo "-----------------------------------------------------"
SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id $SESSION_ID \
  --text "1" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

MATCHED_INTENT=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.slots.DigitData.value.interpretedValue')

echo "Lex Response:"
check_result "Intent" "digits" "$MATCHED_INTENT"
check_result "Slot Value" "1" "$SLOT_VALUE"
echo ""

echo "Step 3: Lambda processes language selection"
echo "-------------------------------------------"
LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

COMPLETE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.GR1000_complete')
LANGUAGE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.GR1000_value')

echo "Lambda Response:"
check_result "Dialog Complete" "true" "$COMPLETE"
check_result "Selected Language" "1" "$LANGUAGE"
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Flow 2: DM1000 - PIN Collection"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_ID="${BASE_SESSION_ID}-dm1000"

echo "Step 1: Initialize PIN Collection Dialog"
echo "----------------------------------------"
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1000"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

DIALOG_MODULE=$(cat init-response.json | jq -r '.sessionAttributes.DialogModuleId')
FEATURE=$(cat init-response.json | jq -r '.sessionAttributes.Feature')
DESCRIPTION=$(cat init-response.json | jq -r '.sessionAttributes.Description')

echo "Initialization Results:"
check_result "Dialog Module" "DM1000" "$DIALOG_MODULE"
check_result "Feature" "Authentication" "$FEATURE"
echo "  ℹ️  Prompt: $DESCRIPTION"
echo ""

echo "Step 2: User enters PIN '1234'"
echo "------------------------------"
SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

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

echo "Lex Response:"
check_result "Intent" "digits" "$MATCHED_INTENT"
check_result "PIN Value" "1234" "$SLOT_VALUE"
echo ""

echo "Step 3: Lambda processes PIN"
echo "----------------------------"
LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: .inputTranscript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

COMPLETE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DM1000_complete')
PIN_VALUE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DM1000_value')

echo "Lambda Response:"
check_result "Dialog Complete" "true" "$COMPLETE"
check_result "PIN Captured" "1234" "$PIN_VALUE"
echo ""

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Flow 3: DM1001 - PIN Confirmation"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

SESSION_ID="${BASE_SESSION_ID}-dm1001"

echo "Step 1: Initialize PIN Confirmation Dialog"
echo "------------------------------------------"
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"'$SESSION_ID'","DialogModuleId":"DM1001"}' \
  --region $REGION \
  init-response.json > /dev/null 2>&1

DIALOG_MODULE=$(cat init-response.json | jq -r '.sessionAttributes.DialogModuleId')
FEATURE=$(cat init-response.json | jq -r '.sessionAttributes.Feature')
DESCRIPTION=$(cat init-response.json | jq -r '.sessionAttributes.Description')

echo "Initialization Results:"
check_result "Dialog Module" "DM1001" "$DIALOG_MODULE"
check_result "Feature" "Authentication" "$FEATURE"
echo "  ℹ️  Prompt: $DESCRIPTION"
echo ""

echo "Step 2a: User confirms with 'yes'"
echo "---------------------------------"
SESSION_STATE=$(cat init-response.json | jq -c '{activeContexts: [.activeContexts[] | {name, contextAttributes: {}, timeToLive: {turnsToLive: (if .timeToLive.turnsToLive > 20 then 20 else .timeToLive.turnsToLive end), timeToLiveInSeconds: .timeToLive.timeToLiveInSeconds}}], sessionAttributes: .sessionAttributes}')

LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id "${SESSION_ID}-yes" \
  --text "yes" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

MATCHED_INTENT=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.slots.YesNoData.value.interpretedValue // empty')

echo "Lex Response (yes):"
check_result "Intent" "yesno" "$MATCHED_INTENT"
echo "  ℹ️  Slot Value: $SLOT_VALUE (captured by Lex)"

LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq --arg transcript "yes" '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: $transcript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

YN_RESULT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.YNResult')
COMPLETE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DM1001_complete')
check_result "Confirmation Result" "yes" "$YN_RESULT"
check_result "Dialog Complete" "true" "$COMPLETE"
echo ""

echo "Step 2b: User declines with 'no'"
echo "--------------------------------"
LEX_RESPONSE=$(aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id "${SESSION_ID}-no" \
  --text "no" \
  --session-state "$SESSION_STATE" \
  --region $REGION)

MATCHED_INTENT=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.name')
SLOT_VALUE=$(echo "$LEX_RESPONSE" | jq -r '.sessionState.intent.slots.YesNoData.value.interpretedValue // empty')

echo "Lex Response (no):"
check_result "Intent" "yesno" "$MATCHED_INTENT"
echo "  ℹ️  Slot Value: $SLOT_VALUE (captured by Lex)"

LAMBDA_EVENT=$(echo "$LEX_RESPONSE" | jq --arg transcript "no" '{sessionId: .sessionId, inputMode: .inputMode, inputTranscript: $transcript, sessionState: .sessionState, interpretations: .interpretations, invocationSource: "FulfillmentCodeHook"}')
echo "$LAMBDA_EVENT" > lambda-event.json

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://lambda-event.json \
  --region $REGION \
  lambda-response.json > /dev/null 2>&1

YN_RESULT=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.YNResult')
COMPLETE=$(cat lambda-response.json | jq -r '.sessionState.sessionAttributes.DM1001_complete')
check_result "Confirmation Result" "no" "$YN_RESULT"
check_result "Dialog Complete" "true" "$COMPLETE"
echo ""

# Cleanup
rm -f init-response.json lambda-event.json lambda-response.json

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Test Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Total Tests: $((PASSED + FAILED))"
echo "✅ Passed: $PASSED"
echo "❌ Failed: $FAILED"
echo ""

if [ $FAILED -eq 0 ]; then
  echo "🎉 All 3 Dialog Flows Working Perfectly!"
  echo ""
  echo "✅ GR1000 - Language Selection: Functional"
  echo "✅ DM1000 - PIN Collection: Functional"
  echo "✅ DM1001 - PIN Confirmation: Functional"
  echo ""
  echo "🚀 Ready for Amazon Connect integration!"
  exit 0
else
  echo "⚠️  Some tests failed. Review output above."
  exit 1
fi
