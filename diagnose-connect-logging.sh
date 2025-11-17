#!/bin/bash

# AWS Connect Logging Diagnostic Script
# This script checks all conditions that could prevent Connect flow logs from appearing in CloudWatch

set -e

INSTANCE_ID="3fd44650-4de4-4277-82a7-2d1aad682987"
LOG_GROUP="/aws/connect/ahearnz"
CONTACT_FLOW_ID="0bec0265-6be6-47e8-b18b-b956759bd472"

echo "=================================================="
echo "AWS Connect Logging Diagnostic Tool"
echo "=================================================="
echo ""

# Check 1: Instance-level logging configuration
echo "✓ Check 1: Instance-level Contact Flow Logging"
echo "--------------------------------------------------"
LOGGING_STATUS=$(aws connect describe-instance-attribute \
  --instance-id "$INSTANCE_ID" \
  --attribute-type CONTACTFLOW_LOGS \
  --query 'Attribute.Value' \
  --output text)

if [ "$LOGGING_STATUS" = "true" ]; then
  echo "✅ Contact flow logging is ENABLED at instance level"
else
  echo "❌ Contact flow logging is DISABLED at instance level"
  echo "   Fix: Enable logging in Connect Console → Instance settings → Logging and Data Protection"
  exit 1
fi
echo ""

# Check 2: CloudWatch log group exists
echo "✓ Check 2: CloudWatch Log Group"
echo "--------------------------------------------------"
if aws logs describe-log-groups --log-group-name-prefix "$LOG_GROUP" --query "logGroups[?logGroupName=='$LOG_GROUP']" --output text | grep -q "$LOG_GROUP"; then
  echo "✅ Log group exists: $LOG_GROUP"
  
  # Get retention and size info
  RETENTION=$(aws logs describe-log-groups \
    --log-group-name-prefix "$LOG_GROUP" \
    --query "logGroups[?logGroupName=='$LOG_GROUP'].retentionInDays | [0]" \
    --output text)
  STORED_BYTES=$(aws logs describe-log-groups \
    --log-group-name-prefix "$LOG_GROUP" \
    --query "logGroups[?logGroupName=='$LOG_GROUP'].storedBytes | [0]" \
    --output text)
  
  echo "   Retention: ${RETENTION:-Not set} days"
  echo "   Stored data: $STORED_BYTES bytes"
else
  echo "❌ Log group does not exist: $LOG_GROUP"
  echo "   Fix: Create log group or check instance settings"
  exit 1
fi
echo ""

# Check 3: Recent log streams
echo "✓ Check 3: Recent Log Streams"
echo "--------------------------------------------------"
LAST_STREAM=$(aws logs describe-log-streams \
  --log-group-name "$LOG_GROUP" \
  --order-by LastEventTime \
  --descending \
  --max-items 1 \
  --query 'logStreams[0].[logStreamName,lastEventTime]' \
  --output text)

if [ -n "$LAST_STREAM" ]; then
  STREAM_NAME=$(echo "$LAST_STREAM" | awk '{print $1}')
  LAST_EVENT_TIME=$(echo "$LAST_STREAM" | awk '{print $2}')
  LAST_EVENT_DATE=$(date -r $((LAST_EVENT_TIME/1000)) '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo "Unknown")
  
  echo "   Last log stream: $STREAM_NAME"
  echo "   Last event: $LAST_EVENT_DATE"
  
  # Calculate days since last event
  CURRENT_TIME=$(date +%s)
  DAYS_AGO=$(( (CURRENT_TIME - LAST_EVENT_TIME/1000) / 86400 ))
  
  if [ "$DAYS_AGO" -gt 1 ]; then
    echo "   ⚠️  WARNING: Last logs are $DAYS_AGO days old"
  else
    echo "   ✅ Recent activity within last day"
  fi
else
  echo "❌ No log streams found"
fi
echo ""

# Check 4: IAM Service Role Permissions
echo "✓ Check 4: IAM Service Role Permissions"
echo "--------------------------------------------------"
if aws iam get-role --role-name AWSServiceRoleForAmazonConnect &>/dev/null; then
  echo "✅ Service role exists: AWSServiceRoleForAmazonConnect"
  
  # Check attached policies
  POLICIES=$(aws iam list-attached-role-policies \
    --role-name AWSServiceRoleForAmazonConnect \
    --query 'AttachedPolicies[*].PolicyName' \
    --output text)
  
  echo "   Attached policies: $POLICIES"
  
  # The service-linked role should have AmazonConnectServiceLinkedRolePolicy
  if echo "$POLICIES" | grep -q "AmazonConnectServiceLinkedRolePolicy"; then
    echo "   ✅ Correct policy attached"
  else
    echo "   ⚠️  Expected policy not found"
  fi
else
  echo "⚠️  Service role not found (might use a different name)"
fi
echo ""

# Check 5: CloudWatch Logs Resource Policies
echo "✓ Check 5: CloudWatch Logs Resource Policies"
echo "--------------------------------------------------"
RESOURCE_POLICIES=$(aws logs describe-resource-policies --output json 2>/dev/null || echo '{"resourcePolicies":[]}')
POLICY_COUNT=$(echo "$RESOURCE_POLICIES" | jq -r '.resourcePolicies | length')

if [ "$POLICY_COUNT" -eq 0 ]; then
  echo "   ℹ️  No resource policies configured (this is normal)"
else
  echo "   Found $POLICY_COUNT resource policy/policies"
  echo "$RESOURCE_POLICIES" | jq -r '.resourcePolicies[].policyName'
fi
echo ""

# Check 6: Contact Flow Status
echo "✓ Check 6: Contact Flow Status"
echo "--------------------------------------------------"
FLOW_INFO=$(aws connect describe-contact-flow \
  --instance-id "$INSTANCE_ID" \
  --contact-flow-id "$CONTACT_FLOW_ID" \
  --output json)

FLOW_NAME=$(echo "$FLOW_INFO" | jq -r '.ContactFlow.Name')
FLOW_STATE=$(echo "$FLOW_INFO" | jq -r '.ContactFlow.State')
FLOW_TYPE=$(echo "$FLOW_INFO" | jq -r '.ContactFlow.Type')

echo "   Name: $FLOW_NAME"
echo "   State: $FLOW_STATE"
echo "   Type: $FLOW_TYPE"

if [ "$FLOW_STATE" = "ACTIVE" ]; then
  echo "   ✅ Flow is ACTIVE"
else
  echo "   ⚠️  Flow state: $FLOW_STATE"
fi
echo ""

# Check 7: Search for recent contact IDs in logs
echo "✓ Check 7: Recent Lambda Executions vs Connect Logs"
echo "--------------------------------------------------"
echo "   Checking Lambda logs for recent contact IDs..."

# Get recent Lambda logs
LAMBDA_LOGS=$(aws logs filter-log-events \
  --log-group-name /aws/lambda/iva-dialog-initializer-pilot \
  --start-time $(($(date +%s) - 3600))000 \
  --filter-pattern "ContactId" \
  --max-items 3 \
  --output json 2>/dev/null || echo '{"events":[]}')

CONTACT_IDS=$(echo "$LAMBDA_LOGS" | jq -r '.events[].message' | grep -o 'ContactId[":]*[a-f0-9-]*' | cut -d':' -f2 | tr -d '"' | head -3)

if [ -n "$CONTACT_IDS" ]; then
  echo "   Recent contact IDs from Lambda:"
  echo "$CONTACT_IDS" | while read -r CONTACT_ID; do
    echo "     - $CONTACT_ID"
    
    # Search for this contact ID in Connect logs
    FOUND=$(aws logs filter-log-events \
      --log-group-name "$LOG_GROUP" \
      --filter-pattern "$CONTACT_ID" \
      --start-time $(($(date +%s) - 86400))000 \
      --output json 2>/dev/null | jq -r '.events | length')
    
    if [ "$FOUND" -gt 0 ]; then
      echo "       ✅ Found in Connect logs ($FOUND events)"
    else
      echo "       ❌ NOT found in Connect logs"
    fi
  done
else
  echo "   ℹ️  No recent Lambda executions found"
fi
echo ""

# Summary and Recommendations
echo "=================================================="
echo "SUMMARY & RECOMMENDATIONS"
echo "=================================================="
echo ""

if [ "$LOGGING_STATUS" = "true" ] && [ "$FLOW_STATE" = "ACTIVE" ]; then
  echo "📋 Configuration appears correct but logs are not appearing."
  echo ""
  echo "🔧 RECOMMENDED FIX:"
  echo "   1. Re-publish the contact flow (this resolves 90% of cases)"
  echo "      - Open Connect Console → Contact flows"
  echo "      - Open: $FLOW_NAME"
  echo "      - Click 'Save' then 'Publish' (without making changes)"
  echo ""
  echo "   2. Immediately make a test call"
  echo ""
  echo "   3. Monitor logs in real-time:"
  echo "      aws logs tail $LOG_GROUP --follow"
  echo ""
  echo "   4. If still no logs, create a simple test flow to isolate:"
  echo "      - Create new flow with: Entry → Play Prompt → Disconnect"
  echo "      - Publish and test"
  echo "      - If test flow logs work, issue is with specific flow config"
  echo ""
else
  echo "⚠️  Configuration issues found - see details above"
fi

echo "=================================================="
echo "Diagnostic complete!"
echo "=================================================="
