# AWS Support Case 176340335500967 - Flow Logs Response

**Case ID:** case-951687229029-muen-2025-73696922d51ee052  
**Display ID:** 176340335500967  
**Subject:** Amazon Connect Flow Logs Not Writing to CloudWatch - Instance ahearnz  
**Status:** Pending Customer Action  
**Support Engineer:** Julissa H.  
**Response Date:** November 17, 2025 at 3:27 PM CST (21:27 UTC)  
**Severity:** High

---

## AWS Support Response Summary

Julissa has identified a potential solution: **Add "Set logging behavior" blocks to the contact flows**.

### Key Finding

Even though logging is enabled at the instance level, **each flow needs explicit logging configuration** via a "Set logging behavior" block.

---

## Required Actions

### 1. Add "Set logging behavior" Block
- Must be placed at the **start of the flow**, before the Welcome prompt
- This is required even though instance-level logging is enabled

### 2. Configure the Block
- Set to **"Enable logging"**
- Connect it as the **first block** in the flow
- Connect its **Success path** to the Welcome prompt

### 3. Republish the Flow
- Must publish for changes to take effect
- Not just save - must click "Publish"

### 4. Apply to All Flows
- Main flow
- Any transfer flows
- Any subsequent flows

### 5. Verification Steps
- Make a test call
- Check CloudWatch logs **within 5 minutes**
- Should see new log streams being created

---

## Current Flow Structure

**Before (Not Working):**
```
Welcome Prompt → Init Lambda → Lex Bot → ...
```

**After (Should Work):**
```
Set Logging Behavior (Enable) → Welcome Prompt → Init Lambda → Lex Bot → ...
```

---

## Implementation Plan

### Step 1: Open Contact Flow in Connect Console
1. Navigate to **Routing → Contact flows**
2. Open **"IVA Dialog Framework v1 - FIXED"**

### Step 2: Add "Set logging behavior" Block
1. From the left panel, find **"Set logging behavior"** under **Set** category
2. Drag it to the canvas
3. Place it as the **first block** (before Welcome prompt)

### Step 3: Configure the Block
1. Click on the "Set logging behavior" block
2. Select **"Enable"** for logging
3. Click **Save**

### Step 4: Reconnect Flow
1. Disconnect the Entry point from Welcome prompt
2. Connect **Entry point** → **Set logging behavior** block
3. Connect **Set logging behavior (Success)** → **Welcome prompt**
4. Verify all connections are correct

### Step 5: Publish
1. Click **Save**
2. Click **Publish**
3. Confirm publication

### Step 6: Test
1. Make a test call
2. Wait 5 minutes
3. Check CloudWatch logs: `/aws/connect/ahearnz`
4. Look for new log streams with today's date

---

## Why This Might Be the Issue

According to Julissa:
- Instance-level logging enables the **capability** to log
- Flow-level "Set logging behavior" block **activates** logging for that specific flow
- Without the block, the flow doesn't generate logs even if instance logging is enabled

This explains why:
- ✅ Instance setting shows "enabled"
- ✅ CloudTrail shows UpdateInstanceAttribute succeeded
- ❌ No logs are being written (flow-level activation missing)

---

## Expected Outcome

After adding the "Set logging behavior" block:
- New log streams should appear in `/aws/connect/ahearnz`
- Each call should generate flow logs
- Can see which blocks execute and any errors

---

## If Issue Persists

Julissa offers:
1. **Confirm** we've added the "Set logging behavior" blocks
2. **Schedule a Chime call** for live troubleshooting
3. **Request chat or phone** for faster assistance

---

## Next Steps

1. ✅ Add "Set logging behavior" block to IVA Dialog Framework v1 - FIXED
2. ✅ Publish the updated flow
3. ✅ Make a test call
4. ✅ Verify logs appear in CloudWatch
5. 📧 Respond to AWS Support with results

---

## Response to Send

**If it works:**
```
Hi Julissa,

Thank you for the solution! Adding the "Set logging behavior" block resolved the issue.

Test Results:
- Added "Set logging behavior" block as first block in flow
- Set to "Enable logging"
- Published flow
- Made test call at [TIME]
- Logs now appearing in /aws/connect/ahearnz ✅

The flow logs are now working correctly. Thank you for your help!

Best regards
```

**If it doesn't work:**
```
Hi Julissa,

I've added the "Set logging behavior" block as instructed:
- Placed as first block before Welcome prompt
- Set to "Enable logging"
- Connected Entry → Set logging behavior → Welcome prompt
- Published flow
- Made test call at [TIME]
- Still no logs appearing in /aws/connect/ahearnz ❌

I'd like to schedule a Chime call to troubleshoot further.

Available times:
- [List availability]

Contact: 210-505-5684

Thank you
```

---

## Notes

- This is a **common issue** that's not well documented
- The "Set logging behavior" block requirement is not obvious from the UI
- Instance-level setting alone is not sufficient
- This explains why CloudTrail showed no PutLogEvents - the flow wasn't configured to log

---

**Action Required:** Add "Set logging behavior" block and test  
**Priority:** High (blocking production deployment)  
**ETA:** Can be done immediately
