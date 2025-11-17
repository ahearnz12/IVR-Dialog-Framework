# Connect Flow Logs Issue - RESOLVED ✅

**Date Resolved:** November 17, 2025  
**AWS Support Case:** 176340335500967  
**Support Engineer:** Julissa H.  
**Resolution Time:** ~3 hours from case submission

---

## Issue Summary

Contact flow logs were not being written to CloudWatch log group `/aws/connect/ahearnz` despite:
- Instance-level logging enabled ✅
- Log group existing ✅
- Multiple test calls made ✅
- IAM permissions verified ✅
- CloudTrail showing UpdateInstanceAttribute succeeded ✅

**Last log before fix:** November 5, 2025 (12 days gap)

---

## Root Cause

**Missing "Set logging behavior" block in the contact flow.**

### Key Learning

Instance-level logging and flow-level logging are **two separate requirements**:

1. **Instance-level logging** (Settings → Logging)
   - Enables the **capability** to log
   - Creates the log group
   - Sets up IAM permissions

2. **Flow-level logging** ("Set logging behavior" block)
   - **Activates** logging for that specific flow
   - Must be added to each flow that needs logging
   - Must be the **first block** in the flow

**Both are required** for logs to be written.

---

## Solution

### Step 1: Add "Set logging behavior" Block
1. Open contact flow in Connect console
2. From left panel, find "Set logging behavior" under **Set** category
3. Drag to canvas as the **first block**

### Step 2: Configure Block
1. Click on "Set logging behavior" block
2. Select **"Enable"** for logging
3. Save

### Step 3: Reconnect Flow
1. Disconnect Entry point from current first block
2. Connect: **Entry point** → **Set logging behavior**
3. Connect: **Set logging behavior (Success)** → **Previous first block**

### Step 4: Publish
1. Save the flow
2. **Publish** (not just save)

### Step 5: Verify
1. Make a test call
2. Wait 2-5 minutes
3. Check CloudWatch logs
4. New log streams should appear

---

## Results

### Before Fix
```
CloudWatch Logs: /aws/connect/ahearnz
Last log: November 5, 2025
Status: ❌ No new logs despite test calls
```

### After Fix
```
CloudWatch Logs: /aws/connect/ahearnz
New log stream: 2025/11/17/22/stream-HiL3jEZq1Oyx484dkr5AlQ==
Status: ✅ Complete execution trace visible
```

### Sample Log Output
```json
{
  "ContactId": "386a7282-69b6-4658-a764-904ee4c91872",
  "ContactFlowName": "IVA Dialog Framework v4",
  "ContactFlowModuleType": "SetLoggingBehavior",
  "Timestamp": "2025-11-17T22:10:58.496Z",
  "Parameters": {"LoggingBehavior": "Enable"}
}
```

---

## What We Can Now See in Logs

✅ **Every block execution** with timestamps  
✅ **All parameters** passed to blocks  
✅ **Lambda invocations** and responses  
✅ **Lex bot interactions** and results  
✅ **User input** and routing decisions  
✅ **Error messages** if any occur  
✅ **Complete flow trace** from start to finish

---

## Why This Wasn't Obvious

1. **UI doesn't indicate requirement** - Instance-level setting appears sufficient
2. **No error messages** - Flows work fine, just no logs
3. **CloudTrail shows success** - UpdateInstanceAttribute succeeds, suggesting it should work
4. **Documentation gap** - Not clearly documented that both levels are required
5. **Common misconception** - Assumption that instance-level setting is enough

---

## Impact

### Before Resolution
- ❌ Could not troubleshoot flow issues
- ❌ No visibility into block execution
- ❌ Relied solely on Lambda logs
- ❌ Blocking production deployment

### After Resolution
- ✅ Complete flow visibility
- ✅ Can debug any issues quickly
- ✅ Production deployment unblocked
- ✅ Comprehensive logging for all flows

---

## Best Practices Learned

1. **Always add "Set logging behavior" block** as first block in every flow
2. **Verify logs after publishing** - Make a test call and check CloudWatch
3. **Don't assume instance-level is enough** - Flow-level activation required
4. **Check both Lambda and flow logs** - Complementary information
5. **Document the requirement** - Not obvious from UI

---

## Updated Flow Structure

### Old Structure (No Logs)
```
Entry Point → Welcome Prompt → Init Lambda → Lex Bot → ...
```

### New Structure (With Logs)
```
Entry Point → Set Logging Behavior (Enable) → Welcome Prompt → Init Lambda → Lex Bot → ...
```

---

## Files Updated

1. ✅ `IVA-DIALOG-FRAMEWORK-STATUS-2025-11-17.md` - Updated status
2. ✅ `AWS-SUPPORT-FLOW-LOGS-RESPONSE.md` - Documented AWS guidance
3. ✅ `FLOW-LOGS-ISSUE-RESOLVED.md` - This resolution document
4. ✅ Contact flow in Connect - Added "Set logging behavior" block
5. ✅ AWS Support case - Sent success confirmation

---

## AWS Support Case Status

**Case ID:** case-951687229029-muen-2025-73696922d51ee052  
**Display ID:** 176340335500967  
**Status:** ✅ Resolved  
**Response sent:** November 17, 2025

**Support Quality:** Excellent
- Quick response (3 hours)
- Clear solution provided
- Issue resolved on first attempt
- Julissa H. provided excellent support

---

## Lessons for Future

1. When troubleshooting Connect issues, check **both** instance and flow-level settings
2. "Set logging behavior" block is **required** for flow logs, not optional
3. Always test logging after flow changes
4. Document non-obvious requirements for team
5. AWS Support is responsive and helpful for Connect issues

---

## Related Documentation

- [AWS Support Response](./AWS-SUPPORT-FLOW-LOGS-RESPONSE.md)
- [Current Status](./IVA-DIALOG-FRAMEWORK-STATUS-2025-11-17.md)
- [Contact Flow](./IVA%20Dialog%20Framework%20v4.json)

---

**Status:** ✅ Resolved and Documented  
**Production Impact:** Unblocked  
**Logging:** Fully operational
