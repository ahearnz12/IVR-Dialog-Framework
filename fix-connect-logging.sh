#!/bin/bash

# Fix AWS Connect Logging - Disable and Re-enable
# This script disables and re-enables contact flow logging to reset the configuration

set -e

INSTANCE_ID="3fd44650-4de4-4277-82a7-2d1aad682987"

echo "=================================================="
echo "AWS Connect Logging Fix Script"
echo "=================================================="
echo ""
echo "This will disable and re-enable contact flow logging"
echo "to reset the logging configuration."
echo ""

# Step 1: Disable Contact Flow Logging
echo "Step 1: Disabling contact flow logging..."
aws connect update-instance-attribute \
  --instance-id "$INSTANCE_ID" \
  --attribute-type CONTACTFLOW_LOGS \
  --value "false"

echo "✅ Contact flow logging disabled"
echo ""
sleep 2

# Step 2: Re-enable Contact Flow Logging
echo "Step 2: Re-enabling contact flow logging..."
aws connect update-instance-attribute \
  --instance-id "$INSTANCE_ID" \
  --attribute-type CONTACTFLOW_LOGS \
  --value "true"

echo "✅ Contact flow logging enabled"
echo ""

# Step 3: Verify the setting
echo "Step 3: Verifying logging is enabled..."
LOGGING_STATUS=$(aws connect describe-instance-attribute \
  --instance-id "$INSTANCE_ID" \
  --attribute-type CONTACTFLOW_LOGS \
  --query 'Attribute.Value' \
  --output text)

if [ "$LOGGING_STATUS" = "true" ]; then
  echo "✅ VERIFIED: Contact flow logging is ENABLED"
else
  echo "❌ ERROR: Contact flow logging is still DISABLED"
  exit 1
fi
echo ""

echo "=================================================="
echo "NEXT STEPS"
echo "=================================================="
echo ""
echo "1. Wait 30 seconds for the configuration to propagate"
echo ""
echo "2. Re-publish your contact flow:"
echo "   - Open AWS Connect Console"
echo "   - Go to Routing → Contact flows"
echo "   - Open: IVA Dialog Framework v1 - FIXED"
echo "   - Click 'Save' then 'Publish'"
echo ""
echo "3. Make a test call immediately"
echo ""
echo "4. Monitor logs:"
echo "   aws logs tail /aws/connect/ahearnz --follow"
echo ""
echo "=================================================="
