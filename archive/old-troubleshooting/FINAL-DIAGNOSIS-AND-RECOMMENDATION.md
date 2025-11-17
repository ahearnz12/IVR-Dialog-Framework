# Final Diagnosis and Recommendation

## What We Know

### ✅ Working Components
1. **Init Lambda** - Executes successfully every time
   - Returns correct data structure
   - Initializes Lex session with contexts
   - Returns both `prompt` and `Description` fields
   - Duration: ~250-350ms (well under timeout)

2. **DynamoDB** - Data is loaded correctly
   - GR1000, DM1000, DM1001 all exist
   - Prompts are configured properly

3. **Lex Bot** - Configured correctly
   - Bot ID: NA4X6UXYIB
   - Alias: GHHMAD5OJB
   - Associated with Connect instance

### ❌ Failing Component
**The Lex block in the Contact Flow** - Never gets invoked

**Evidence:**
- Init Lambda logs show successful execution
- No code-hook Lambda logs (would appear after Lex interaction)
- No Lex bot invocation
- Flow disconnects immediately after Init Lambda

### 🔍 Root Cause Analysis

Based on all testing, the issue is one of these:

1. **Incomplete Conditions** - The Lex block has `["$.Lex.IntentName"]` instead of `["$.Lex.IntentName", "digits"]`
   - Connect's UI bug: Selecting intent from dropdown doesn't save the second operand
   - Import function also fails to preserve both operands
   
2. **Missing Prompt Parameter** - Some flow versions use `$.External.Description` instead of `$.External.prompt`
   - Lambda returns both fields
   - `Description` = "Language selection" (short description)
   - `prompt` = "Press 1 for English..." (actual prompt text)

3. **Connect Flow Logs Not Working** - Can't see the actual error
   - Logs are "enabled" in UI but not writing to CloudWatch
   - Prevents us from seeing the exact error message

## The Problem with Current Approaches

### Why Import Doesn't Work
- Connect's import function has a bug with condition operands
- It only imports the first operand, leaving conditions incomplete
- This has been consistent across all import attempts

### Why UI Editing Doesn't Work  
- Selecting intent from dropdown should create the full condition
- But it only creates `["$.Lex.IntentName"]` without the second value
- There's no separate "Conditions" section to manually add the second operand

### Why We Can't Debug Further
- Connect flow logs aren't writing despite being "enabled"
- Without these logs, we can't see the exact error message
- We're limited to inferring from Lambda logs

## Recommended Solution

Since we've exhausted troubleshooting options without Connect flow logs, I recommend **opening a new AWS Support case** with this specific issue:

### Support Case Details

**Title:** "Connect Lex V2 block conditions not saving correctly - UI and import both fail"

**Description:**
```
We are unable to get Lex V2 blocks in Contact Flows to work correctly due to 
condition operands not being saved properly.

Issue 1: UI Bug
- When selecting an intent from the Lex block dropdown (e.g., "digits")
- The condition is created with only ONE operand: ["$.Lex.IntentName"]
- It should have TWO operands: ["$.Lex.IntentName", "digits"]
- This causes "NoMatchingCondition" error and flow fails

Issue 2: Import Bug  
- When importing a flow JSON with correct conditions
- The second operand is stripped during import
- Correct: ["$.Lex.IntentName", "digits"]
- After import: ["$.Lex.IntentName"]

Issue 3: Flow Logs Not Writing
- Flow logs are enabled in UI (Flows → Flow logs → Enable Flow logs)
- Checkbox is checked, log group is /aws/connect/ahearnz
- But no logs are being written to CloudWatch
- This prevents debugging the actual error

Environment:
- Instance ID: 3fd44650-4de4-4277-82a7-2d1aad682987
- Instance Alias: ahearnz
- Region: us-east-1
- Lex Bot ID: NA4X6UXYIB
- Lex Alias ID: GHHMAD5OJB

Previous Case: 176295484800265 (resolved by Ian with session attribute fixes)

Request:
1. How to properly configure Lex block conditions with both operands?
2. Why are flow logs not writing despite being enabled?
3. Is there a known bug with Lex V2 condition operands?
```

### What to Include
1. **This diagnosis document**
2. **IVA Dialog Flow v3.json** (current flow)
3. **contact-flow-FIXED.json** (the version that should work)
4. **Lambda logs** showing Init Lambda works but flow stops
5. **Screenshot** of the Lex block configuration in UI

## Alternative: Manual Workaround

If you can't wait for AWS Support, try this workaround:

### Option 1: Remove Conditions Entirely
Create a flow where Lex blocks always route to the next step regardless of intent:
- No condition checking
- Always proceed: Lex → Next Init Lambda
- This won't handle error cases (help, agent) but will get basic flow working

### Option 2: Use Code-Hook Lambda for Routing
Instead of conditions in Connect:
- Lex block always routes to Code-Hook Lambda
- Code-Hook Lambda checks the intent and returns routing decision
- Connect reads Lambda response to determine next step
- This is more complex but bypasses the condition bug

### Option 3: Wait for Logs
- Sometimes CloudWatch logs take 5-10 minutes to start flowing
- Wait 10 minutes and check logs again
- If logs appear, we can see the exact error and fix it

## What We've Tried (For AWS Support Reference)

1. ✅ Verified Lambda functions work correctly
2. ✅ Verified DynamoDB data is loaded
3. ✅ Verified Lex bot is configured and associated
4. ✅ Verified IAM permissions
5. ✅ Applied Ian's fixes (session attributes, prompts)
6. ✅ Tried multiple flow versions (v2, v3, FIXED)
7. ✅ Tried importing corrected JSON files
8. ✅ Tried manual UI configuration
9. ✅ Enabled flow logs (but they don't write)
10. ❌ Cannot get Lex block conditions to save with both operands

## Next Steps

1. **Open AWS Support case** with details above
2. **Or** try Option 1 workaround (remove conditions)
3. **Or** wait 10 minutes and check if flow logs start appearing

The core issue is that we cannot get the Lex block conditions to save correctly, 
and without flow logs, we cannot see the exact error message to debug further.

This requires AWS Support assistance to either:
- Fix the condition operand bug
- Explain the correct way to configure conditions
- Help enable flow logs so we can see the actual error
