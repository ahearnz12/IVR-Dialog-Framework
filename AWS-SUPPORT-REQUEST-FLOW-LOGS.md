# AWS Support Request: Amazon Connect Flow Logs Not Writing to CloudWatch

## Case Information
- **Instance ID:** 3fd44650-4de4-4277-82a7-2d1aad682987
- **Instance Alias:** ahearnz
- **Region:** us-east-1
- **Account ID:** 951687229029
- **Previous Case:** 176295484800265 (Lex V2 integration - resolved by Ian)

## Issue Summary

Contact flow logs are enabled in the Amazon Connect console but are not writing any events to CloudWatch Logs, preventing us from troubleshooting a contact flow issue.

## Problem Statement

**Flow logs are enabled but not writing to CloudWatch:**
- Checkbox is checked: "Enable Flow logs" ✅
- Log group is configured: `/aws/connect/ahearnz` ✅
- Log group exists in CloudWatch ✅
- But NO log events are being written ❌

**Impact:**
- Cannot troubleshoot contact flow failures
- Cannot see which blocks are executing
- Cannot see error messages or transition paths
- Blocking production deployment

## Configuration Details

### Flow Logs Configuration
**Location in Console:** Flows → Flow logs section

**Settings:**
```
☑ Enable Flow logs
Your logs will be stored in the following Amazon CloudWatch log group:
📋 aws/connect/ahearnz
```

**Actions Taken:**
1. Enabled flow logs via UI
2. Clicked "Save" button
3. Toggled off and back on
4. Clicked "Save" again
5. Made multiple test calls
6. Waited 10+ minutes
7. Still no logs appearing

### CloudWatch Log Group Status

**Log Group:** `/aws/connect/ahearnz`
- **Exists:** Yes ✅
- **Region:** us-east-1 ✅
- **Recent Events:** None ❌
- **Last Event Time:** November 5, 2025 (12 days ago)

**Log Streams:**
```
2025/11/05/02/stream-Btj8fxhSvog2oDeiW3lkyA== - No recent events
2025/01/04/21/stream-OEUyj2ucxMsiR7sPJTaM8w== - No recent events
ahearnz-n7tiiodvronvl2b7xcezdlbz84 - No recent events
```

### Test Call Evidence

**Recent test calls that should have generated logs:**

1. **Test 1:** November 17, 2025 at 15:13:45 UTC (9:13 AM CST)
   - ContactId: 4cc31bdb-e773-4f0a-84d9-1e1f191ed180
   - Lambda executed: ✅ (confirmed in Lambda logs)
   - Flow logs: ❌ (nothing in CloudWatch)

2. **Test 2:** November 17, 2025 at 15:24:09 UTC (9:24 AM CST)
   - ContactId: 98b60bfa-db66-4e0b-924b-493039885220
   - Lambda executed: ✅
   - Flow logs: ❌

3. **Test 3:** November 17, 2025 at 15:28:25 UTC (9:28 AM CST)
   - ContactId: f5faedc4-fa1d-4e57-91d3-476962e0f7b2
   - Lambda executed: ✅
   - Flow logs: ❌

4. **Test 4:** November 17, 2025 at 17:36:28 UTC (11:36 AM CST)
   - ContactId: 590ec1e4-2932-413f-aff4-9f0cfd462b78
   - Lambda executed: ✅
   - Flow logs: ❌

**All tests confirmed via Lambda CloudWatch logs, but no corresponding Connect flow logs.**

## IAM Permissions

### Connect Service Role
```
arn:aws:iam::951687229029:role/aws-service-role/connect.amazonaws.com/AWSServiceRoleForAmazonConnect_jEWG6DLoCuAwfIBqPxwR
```

**Permissions Verified:** ✅
- **Managed Policy:** AmazonConnectServiceLinkedRolePolicy (v30)
- **CloudWatch Logs Permissions:**
  - `logs:CreateLogStream` ✅
  - `logs:DescribeLogStreams` ✅
  - `logs:PutLogEvents` ✅
- **Resource Scope:** `arn:aws:logs:*:*:log-group:/aws/connect/*:*` ✅
- **Trust Policy:** Allows `connect.amazonaws.com` to assume role ✅

### Log Group Configuration
**Log Group:** `/aws/connect/ahearnz`
- **ARN:** `arn:aws:logs:us-east-1:951687229029:log-group:/aws/connect/ahearnz:*`
- **Retention:** None (indefinite)
- **KMS Encryption:** None
- **Resource Policy:** None (no blocking policies) ✅

**Permissions Verification:**
We have verified that this is NOT a permissions issue:
- Service-linked role has all required CloudWatch Logs permissions
- No resource policies blocking writes
- Log group is accessible and properly configured
- IAM configuration matches AWS best practices

## What We've Tried

1. ✅ Enabled flow logs in Connect console (Flows → Flow logs)
2. ✅ Clicked "Save" button
3. ✅ Toggled setting off and back on
4. ✅ Verified log group exists: `/aws/connect/ahearnz`
5. ✅ Made multiple test calls (4+ tests)
6. ✅ Waited 10+ minutes for logs to appear
7. ✅ Checked all log streams in the log group
8. ✅ Verified Lambda logs are working (proves calls are happening)
9. ✅ Checked IAM service role exists
10. ✅ **Republished the contact flow** (common solution for logging issues)
    - Opened the flow in the editor
    - Clicked "Save"
    - Clicked "Publish"
    - Made test calls after republishing
    - Still no logs appearing
11. ✅ Verified permissions are correct (not a rights issue)
12. ✅ Checked CloudTrail (configuration API succeeded, but no log write attempts)
13. ❌ Still no flow logs appearing

## Expected Behavior

When flow logs are enabled, each contact flow execution should write log events to CloudWatch showing:
- Contact ID
- Flow name and ID
- Each block executed
- Parameters passed to blocks
- Transitions taken
- Error messages
- Timestamps

**Example of expected log format:**
```json
{
  "ContactId": "590ec1e4-2932-413f-aff4-9f0cfd462b78",
  "ContactFlowId": "0bec0265-6be6-47e8-b18b-b956759bd472",
  "ContactFlowName": "IVA Dialog Flow v3",
  "ContactFlowModuleType": "InvokeLambdaFunction",
  "Identifier": "Init for spanish selection",
  "Timestamp": "2025-11-17T17:36:28.000Z",
  "Parameters": {...}
}
```

## Actual Behavior

**No log events are written to CloudWatch despite:**
- Flow logs being enabled
- Test calls being made
- Lambda functions being invoked (proven by Lambda logs)
- Log group existing and accessible

## Business Impact

**Severity:** High - Blocking troubleshooting and production deployment

**Current Situation:**
- Contact flow fails after welcome prompt
- Cannot determine which block is failing
- Cannot see error messages
- Cannot debug without flow logs
- Blocking project timeline

**Workaround:** None - flow logs are essential for troubleshooting

## Questions for AWS Support

1. **Why are flow logs not writing to CloudWatch despite being enabled?**
   - Is there a permissions issue with the service-linked role?
   - Is there a configuration step we're missing?
   - Is there a known issue with flow logs in this region/instance?

2. **How can we verify flow logs are properly configured?**
   - Is there a CLI command to check the actual configuration?
   - Are there any hidden settings or prerequisites?

3. **Is there a delay in log delivery?**
   - We've waited 10+ minutes - is that sufficient?
   - Should we see logs immediately or is there a batch delay?

4. **Can you check the instance configuration on your end?**
   - Is flow logging actually enabled at the instance level?
   - Are there any errors in AWS internal logs?

5. **Is this related to the previous Lex V2 integration issue?**
   - Previous case: 176295484800265
   - Could there be a configuration conflict?

## CloudTrail Evidence

**Flow logs configuration was set correctly:**

CloudTrail event from November 17, 2025 at 16:39:11Z (10:39 AM CST):
```json
{
  "eventName": "UpdateInstanceAttribute",
  "requestParameters": {
    "InstanceId": "3fd44650-4de4-4277-82a7-2d1aad682987",
    "AttributeType": "CONTACTFLOW_LOGS",
    "Value": "true"
  },
  "responseElements": null  // No error - API call succeeded
}
```

**Connect service is not attempting to write logs:**
- ❌ No `PutLogEvents` calls from Connect service
- ❌ No `CreateLogStream` calls from Connect service
- ❌ No access denied or error events

**Conclusion from CloudTrail:**
The configuration API call succeeded, but the Connect service is not attempting to write any log events to CloudWatch. This indicates an internal issue with Connect's logging service, not a permissions or configuration problem.

## Diagnostic Commands Run

```bash
# Verify log group exists
aws logs describe-log-groups --log-group-name-prefix "/aws/connect" --region us-east-1

# Check for recent log streams
aws logs describe-log-streams \
  --log-group-name /aws/connect/ahearnz \
  --order-by LastEventTime \
  --descending \
  --max-items 10 \
  --region us-east-1

# Attempt to tail logs
aws logs tail /aws/connect/ahearnz --since 1h --follow --region us-east-1
# Result: No output

# Verify Lambda logs ARE working (for comparison)
aws logs tail /aws/lambda/iva-dialog-initializer-pilot --since 1h --region us-east-1
# Result: Logs appear correctly ✅

# Check CloudTrail for UpdateInstanceAttribute
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=UpdateInstanceAttribute
# Result: Configuration set to CONTACTFLOW_LOGS=true ✅

# Check CloudTrail for PutLogEvents from Connect
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=PutLogEvents
# Result: No log write attempts from Connect ❌
```

## Request

Please investigate why flow logs are not being written to CloudWatch and provide:

1. **Root cause** of why logs aren't writing
2. **Configuration fix** to enable log writing
3. **Verification steps** to confirm logs are working
4. **Any known issues** with flow logs in our instance/region

## Additional Context

### Related Issue
We are also troubleshooting a contact flow that fails after the welcome prompt. The flow logs would help us identify the exact failure point, but we cannot proceed without them.

**Flow behavior:**
1. Welcome message plays ✅
2. Init Lambda executes ✅
3. Flow stops/disconnects ❌
4. No error message visible to caller ❌

Without flow logs, we cannot determine:
- Which block is failing
- What error is occurring
- What parameters are being passed
- Which transition path is taken

### Files Available
- Contact flow JSON exports
- Lambda function logs
- DynamoDB configuration data
- Previous support case details

## Contact Information

Available for screen-sharing session to demonstrate the issue in real-time.

**Preferred contact method:** Email
**Urgency:** High - blocking production deployment
**Best time for call:** 9 AM - 5 PM CST (UTC-6)

---

## Summary

Flow logs are enabled in the Connect console UI but are not writing any events to the CloudWatch log group `/aws/connect/ahearnz`. We have made multiple test calls and waited over 10 minutes, but no logs appear. This is blocking our ability to troubleshoot a contact flow issue. Please help us identify why logs are not being written and how to fix the configuration.
