# AWS Connect Logging Issue - Comprehensive Analysis
## Date: November 17, 2025

## Problem Summary

Contact flow logs are **NOT appearing in CloudWatch** despite all standard troubleshooting steps being completed successfully.

## Evidence of the Issue

### ✅ What's Working
1. **Lambda functions are executing successfully**
   - Recent invocations confirmed in `/aws/lambda/iva-dialog-initializer-pilot`
   - Latest test calls: ContactId `09f3ef2e-3886-406d-84ef-4faa74d92b6d` (10:34 AM), `2fc8023c-85cf-4b9c-b52e-2b3298511de4` (10:36 AM)
   - Lambda being invoked proves calls ARE reaching Connect and flows ARE executing

2. **Instance configuration is correct**
   - Instance ID: `3fd44650-4de4-4277-82a7-2d1aad682987`
   - Instance: `ahearnz`
   - Status: `ACTIVE`
   - Inbound calls: `ENABLED`
   - Outbound calls: `ENABLED`

3. **Logging is enabled at instance level**
   - Contact flow logs: `ENABLED` (verified via API)
   - Configuration verified multiple times

4. **CloudWatch log group exists**
   - Log group: `/aws/connect/ahearnz`
   - Size: 233170 bytes (contains old data from Nov 5)
   - No resource policies blocking writes

5. **IAM service role is properly configured**
   - Role: `AWSServiceRoleForAmazonConnect_jEWG6DLoCuAwfIBqPxwR`
   - Type: Service-linked role for connect.amazonaws.com
   - Properly configured with trust policy

### ❌ What's NOT Working
1. **No Connect flow logs are being written**
   - Last log stream: November 5, 2025 (12 days ago)
   - Recent test calls (with confirmed Lambda executions) produce ZERO flow logs
   - Contact IDs from Lambda logs are NOT found in Connect logs

## Troubleshooting Steps Completed

### Step 1: Re-published Contact Flow ✅
- Flow: `IVA Dialog Framework v1 - FIXED`
- Flow ID: `0bec0265-6be6-47e8-b18b-b956759bd472`
- State: `ACTIVE`
- Re-published multiple times
- Result: **No improvement**

### Step 2: Disabled and Re-enabled Logging ✅
- Ran `fix-connect-logging.sh` script
- Disabled contact flow logging
- Re-enabled contact flow logging
- Verified configuration
- Result: **No improvement**

### Step 3: Made Multiple Test Calls ✅
- Made test calls to Connect phone numbers
- Lambda executed successfully each time
- Flow processed (evidenced by Lambda invocations)
- Result: **No logs in CloudWatch**

### Step 4: Verified Permissions ✅
- Service role exists and is properly configured
- CloudWatch log group exists and is accessible
- No resource policies blocking Connect from writing
- Result: **All permissions appear correct**

## Technical Analysis

### Configuration Verification
```bash
# Instance-level logging status
aws connect describe-instance-attribute \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --attribute-type CONTACTFLOW_LOGS
# Result: "Value": "true" ✅

# CloudWatch log group
aws logs describe-log-groups \
  --log-group-name-prefix /aws/connect/ahearnz
# Result: Exists, 233170 bytes stored ✅

# Service role
aws iam get-role \
  --role-name AWSServiceRoleForAmazonConnect_jEWG6DLoCuAwfIBqPxwR
# Result: Exists and properly configured ✅
```

### Contact Flow Execution Proof
```
Lambda logs show successful executions:
- 2025-11-17 16:34:46 ContactId=09f3ef2e-3886-406d-84ef-4faa74d92b6d
- 2025-11-17 16:36:13 ContactId=2fc8023c-85cf-4b9c-b52e-2b3298511de4

Connect logs show:
- NO ENTRIES for these ContactIds ❌
- Last log stream: 2025/11/05/02/stream-Btj8fxhSvog2oDeiW3lkyA==
```

## Possible Root Causes

### 1. Console Configuration Mismatch (Most Likely)
The AWS Console may have a separate flow logging configuration that differs from the API setting. There might be:
- A specific log group configuration in the Console that wasn't set via API
- A "Flow logs" section in Console → Instance Settings → Data Storage → Flow logs
- A different setting for flow logs vs contact trace records

**Action Required:** Check Console manually for flow logs configuration

### 2. Log Group Name Mismatch
The instance might be configured to write to a different log group than `/aws/connect/ahearnz`.

**Action Required:** In AWS Connect Console, verify the exact log group name under Instance Settings → Logging and Data Protection → Flow logs

### 3. Known AWS Bug
There may be a known issue with AWS Connect logging in certain configurations or regions.

**Action Required:** Check AWS Service Health Dashboard and AWS Support forums

### 4. Contact Flow vs Contact Trace Records
There might be confusion between:
- **Contact Flow Logs** (what we want - logs of flow execution)
- **Contact Trace Records** (CDR data - call metadata)

These are two separate logging configurations in Connect.

**Action Required:** Verify both are configured correctly in the Console

## Recommended Next Steps

### Immediate Actions (Do These First)

#### 1. Check Console Logging Configuration Manually
Go to AWS Connect Console and verify:

1. **Navigate to:** AWS Connect → Instances → ahearnz → Data storage
2. **Check:** "Contact flow logs" section
3. **Verify:**
   - ✅ Enable contact flow logs is checked
   - ✅ CloudWatch log group is set to: `/aws/connect/ahearnz`
   - ✅ There's no "None" or blank value

**Screenshot the configuration for reference**

#### 2. Try Setting Log Group via Console
Even though API shows it's enabled, try setting it explicitly in the Console:

1. Go to Connect Console → Instance → Data storage
2. Under "Contact flow logs":
   - Uncheck "Enable contact flow logs"
   - Click "Save"
   - Wait 30 seconds
   - Check "Enable contact flow logs"
   - Set log group: `/aws/connect/ahearnz`
   - Click "Save"
3. Wait 1 minute
4. Re-publish flow
5. Test call

#### 3. Create a Brand New Simple Flow
To isolate if it's flow-specific:

1. Create new flow: "TEST-LOGGING-SIMPLE"
2. Add only:
   ```
   Entry Point → Play Prompt ("Testing") → Disconnect
   ```
3. Save and Publish
4. Assign to a phone number
5. Make test call
6. Check logs:
   ```bash
   aws logs tail /aws/connect/ahearnz --follow
   ```

If this simple flow logs but the main flow doesn't, the issue is flow-specific.

### Escalation Path

If the above actions don't work, this requires **AWS Support intervention**.

#### Open AWS Support Case
**Title:** "Contact Flow Logs Not Appearing Despite Enabled Configuration"

**Details to Include:**
1. Instance ID: `3fd44650-4de4-4277-82a7-2d1aad682987`
2. Instance alias: `ahearnz`
3. Log group: `/aws/connect/ahearnz`
4. Last working logs: November 5, 2025
5. Lambda executions prove flow is running (include ContactIds)
6. All troubleshooting steps completed (reference this document)
7. Logging enabled/disabled/re-enabled - no effect

**Evidence to Attach:**
- Output of `diagnose-connect-logging.sh`
- Lambda logs showing ContactIds
- Screenshot of Console logging configuration
- This analysis document

**Request:**
- Investigate why flow logs are not being written
- Check backend configuration for instance
- Verify log group association
- Check for any known issues or bugs

#### AWS CLI Commands for Support
```bash
# Instance configuration
aws connect describe-instance \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --output json > instance-config.json

# Logging attribute
aws connect describe-instance-attribute \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --attribute-type CONTACTFLOW_LOGS \
  --output json > logging-attribute.json

# All instance attributes
aws connect list-instance-attributes \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --output json > all-attributes.json

# Flow details
aws connect describe-contact-flow \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --contact-flow-id 0bec0265-6be6-47e8-b18b-b956759bd472 \
  --output json > contact-flow-details.json
```

## Alternative Workarounds

While waiting for AWS Support:

### Option 1: CloudWatch Logs Insights
If logs eventually appear, use Logs Insights to search:
```
fields @timestamp, @message
| filter @message like /ContactId/
| sort @timestamp desc
| limit 100
```

### Option 2: Lambda-Based Logging
Since Lambda is being called successfully, you could enhance Lambda logging:
```python
# Add detailed logging to Lambda function
import json
import logging

logger = logging.getLogger()
logger.setLevel(logging.INFO)

def lambda_handler(event, context):
    # Log the complete event from Connect
    logger.info(f"Connect Event: {json.dumps(event)}")
    
    # Your existing code...
    
    # Log the response being sent back
    logger.info(f"Response to Connect: {json.dumps(response)}")
    return response
```

This gives you visibility into flow execution via Lambda logs until Connect flow logs are fixed.

### Option 3: Contact Trace Records (CTR)
Enable Contact Trace Records as an alternative (though less detailed):
1. Go to Connect Console → Data storage
2. Enable "Contact trace records"
3. Set Kinesis Stream or S3 bucket
4. You'll get call metadata (not detailed flow execution logs)

## Summary

Despite completing all standard troubleshooting steps:
- ✅ Logging enabled at instance level (verified via API)
- ✅ Flow re-published multiple times
- ✅ Logging disabled/re-enabled to reset configuration
- ✅ Test calls made with confirmed Lambda executions
- ✅ Permissions verified
- ✅ CloudWatch log group exists

**The issue persists**: No flow logs are being written to CloudWatch.

**Most likely cause**: Console-level configuration that differs from API settings, or a backend AWS issue requiring Support intervention.

**Next action**: Manually verify Console logging configuration, then escalate to AWS Support if needed.

---

## Files Created
- `diagnose-connect-logging.sh` - Diagnostic script
- `fix-connect-logging.sh` - Disable/re-enable logging script
- `CONNECT-LOGGING-ANALYSIS.md` - This document
