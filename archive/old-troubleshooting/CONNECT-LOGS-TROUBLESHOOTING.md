# AWS Connect Flow Logs Troubleshooting - November 17, 2025

## Problem Summary

**Issue:** Contact flow logs are not appearing in CloudWatch for recent executions, even though:
- ✅ Contact flow logging is ENABLED on the instance
- ✅ Lambda is being called successfully (verified in Lambda logs)
- ✅ CloudWatch log group `/aws/connect/ahearnz` exists
- ❌ No Connect flow logs since November 5, 2025 (12 days ago)

## Key Findings

### 1. Contact Flow Logging Status: ENABLED ✅
```bash
aws connect describe-instance-attribute \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --attribute-type CONTACTFLOW_LOGS

# Result: "Value": "true"
```

### 2. Lambda Execution: WORKING ✅
```
Last executions from /aws/lambda/iva-dialog-initializer-pilot:
- 2025-11-16 20:46:16 - ContactId: 7166ee15-a2e4-41e3-be28-13bc256526bb
- 2025-11-16 20:39:53 - ContactId: be513137-45ae-45dc-815a-5a5a8cf2ead2
- 2025-11-16 20:39:30 - ContactId: 5ee77a3b-e838-44b5-8f33-9db176de035d
- 2025-11-16 20:17:58 - ContactId: c1b0f1b2-28d5-4499-abc8-0a82b0914eea
- 2025-11-16 20:03:43 - ContactId: 212996ae-8db6-4906-8a69-3dff83840415
- 2025-11-16 19:11:21 - ContactId: ec849e6b-c8cd-4bc8-ab56-e0d5d58c43b2
```

All Lambda executions successful:
- Fetched dialog config from DynamoDB
- Initialized Lex session with contexts
- Completed in ~250-280ms

### 3. Connect Flow Logs: MISSING ❌
```
Last Connect flow logs: November 5, 2025
Latest log stream: 2025/11/05/02/stream-Btj8fxhSvog2oDeiW3lkyA==

Searched for contact ID from Lambda logs: ec849e6b-c8cd-4bc8-ab56-e0d5d58c43b2
Result: NO LOGS FOUND in /aws/connect/ahearnz
```

### 4. Contact Flow Status
```
Name: IVA Dialog Framework v1 - FIXED
ID: 0bec0265-6be6-47e8-b18b-b956759bd472
Type: CONTACT_FLOW
State: ACTIVE
```

### 5. Phone Numbers
```
+18449337195 (TOLL_FREE)
+18449338598 (TOLL_FREE)
+17132508617 (DID)
+18339202469 (TOLL_FREE)
+18556811386 (TOLL_FREE)
+18449337234 (TOLL_FREE)
```

## Root Cause Analysis

The discrepancy indicates one of the following issues:

### Issue 1: Contact Flow Not Publishing Logs (Most Likely)
Even though logging is enabled at the instance level, individual contact flows might not be configured to publish logs, OR the flow was recently modified and needs to be republished.

### Issue 2: Per-Flow Logging Setting
Some flows might have logging disabled at the flow level (separate from instance-level setting).

### Issue 3: IAM Permission Issue
Connect might not have permissions to write to CloudWatch Logs. This could happen if:
- The service role was changed
- Permissions were recently removed
- There's a resource policy blocking writes

### Issue 4: Recent Configuration Change
Logging was enabled after November 5th, but flows created/modified before that date might need to be republished to start logging.

### Issue 5: Flow Execution Path
The flow might be executing but hitting an error/disconnect before it generates log entries, though this is unlikely since Lambda is being called successfully.

## Troubleshooting Steps

### Step 1: Re-publish the Contact Flow (RECOMMENDED FIRST)

This often resolves logging issues after enabling logging:

1. Open AWS Connect Console: https://console.aws.amazon.com/connect/
2. Select instance: **ahearnz**
3. Go to **Routing** → **Contact flows**
4. Find: **IVA Dialog Framework v1 - FIXED**
5. Click to open the flow in the editor
6. **Without making any changes**, click **Save** then **Publish**
7. Make a test call immediately after publishing
8. Check logs: `aws logs tail /aws/connect/ahearnz --follow`

**Why this works:** Publishing a flow after enabling logs ensures the flow is configured to send logs to CloudWatch.

### Step 2: Verify CloudWatch Logs Permissions

Check if Connect has permission to write to CloudWatch:

```bash
# Get the instance's service-linked role
aws iam get-role --role-name AWSServiceRoleForAmazonConnect

# Check attached policies
aws iam list-attached-role-policies --role-name AWSServiceRoleForAmazonConnect
```

The role should have permissions for:
- `logs:CreateLogGroup`
- `logs:CreateLogStream`
- `logs:PutLogEvents`

### Step 3: Check CloudWatch Logs Resource Policy

```bash
aws logs describe-resource-policies --output json
```

Ensure there's no deny policy blocking Connect from writing to `/aws/connect/ahearnz`.

### Step 4: Enable Logging in Contact Flow (Console Method)

1. Open Connect Console
2. Go to **Logging and Data Protection**
3. Under **Flow logs**, verify:
   - ✅ Enable flow logs is checked
   - Log group is set to: `/aws/connect/ahearnz`
   - Retention period is configured
4. Click **Save**

### Step 5: Create a Test Flow

Create a minimal test flow to isolate the issue:

1. In Connect Console → Contact flows → **Create contact flow**
2. Name it: **Test Logging Flow**
3. Add blocks:
   ```
   Entry Point
   ↓
   Play Prompt ("Testing logging")
   ↓
   Disconnect
   ```
4. **Save and Publish**
5. Assign to a phone number
6. Make a test call
7. Check if logs appear: `aws logs tail /aws/connect/ahearnz --follow`

If logs appear for this test flow but not for your IVA flow, the issue is with the specific flow configuration.

### Step 6: Check for Contact Flow Errors

```bash
# Look for any error logs in Connect
aws logs filter-log-events \
  --log-group-name /aws/connect/ahearnz \
  --start-time $(date -u -v-7d "+%s")000 \
  --filter-pattern "ERROR" \
  --output json
```

### Step 7: Verify Flow is Actually Being Called

Since you have phone numbers, verify which flow is associated:

1. In Connect Console → **Routing** → **Phone numbers**
2. Find the number you're testing with
3. Verify it's associated with **IVA Dialog Framework v1 - FIXED**
4. If not, associate it and test again

### Step 8: Check for Service Quotas

```bash
# Check if you've hit any CloudWatch Logs limits
aws service-quotas list-service-quotas \
  --service-code logs \
  --query 'Quotas[?QuotaName==`PutLogEvents requests per second`]'
```

## Immediate Action Plan

**Do these in order:**

1. **Re-publish the contact flow** (Step 1) - This should fix it in most cases
2. **Make a test call** immediately after publishing
3. **Monitor logs in real-time:**
   ```bash
   aws logs tail /aws/connect/ahearnz --follow
   ```
4. If still no logs, **create a simple test flow** (Step 5)
5. If test flow logs work but main flow doesn't, **compare flow configurations**

## Expected Results After Fix

Once logging is working, you should see logs like this:

```
2025-11-17T09:40:00 ContactId: abc123... ContactFlowId: 0bec0265... BlockName: Entry
2025-11-17T09:40:00 ContactId: abc123... ContactFlowId: 0bec0265... BlockName: Set contact attributes
2025-11-17T09:40:00 ContactId: abc123... ContactFlowId: 0bec0265... BlockName: Play prompt
2025-11-17T09:40:01 ContactId: abc123... ContactFlowId: 0bec0265... BlockName: Invoke AWS Lambda function
2025-11-17T09:40:01 ContactId: abc123... Lambda response: {...}
2025-11-17T09:40:01 ContactId: abc123... ContactFlowId: 0bec0265... BlockName: Get customer input
2025-11-17T09:40:05 ContactId: abc123... Lex response: IntentName=digits
```

## Additional Resources

- AWS Connect Logging: https://docs.aws.amazon.com/connect/latest/adminguide/logging-and-monitoring.html
- CloudWatch Logs Troubleshooting: https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/WhatIsCloudWatchLogs.html
- Contact Flow Logs Format: https://docs.aws.amazon.com/connect/latest/adminguide/contact-flow-logs.html

## Next Steps

Please try **Step 1** (re-publishing the flow) and let me know if logs start appearing. If they don't, we'll proceed with the other troubleshooting steps.

To monitor logs in real-time while testing:
```bash
aws logs tail /aws/connect/ahearnz --follow
```

Then make a test call and watch for log entries to appear.
