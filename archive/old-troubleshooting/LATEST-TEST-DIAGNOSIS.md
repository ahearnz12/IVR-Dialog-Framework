# Latest Test Diagnosis - November 17, 2025 13:58:33 UTC

## Test Results

**ContactId:** eca8c29d-ec54-4779-9e31-e79e8ba63076
**Time:** 13:58:33 UTC (7:58 AM CST)

### What Worked ✅
1. **Welcome message played:** "Welcome to the I V A Dialog Framework"
2. **Init Lambda (GR1000) executed successfully:**
   - Fetched config from DynamoDB
   - Initialized Lex session with 2 contexts (digit + help)
   - Returned in 271ms
   - Response includes `prompt` field: "Press 1 for English, or press 2 for Spanish"

### What Failed ❌
3. **Flow stopped after Init Lambda**
   - No code-hook Lambda logs (expected after Lex interaction)
   - No Lex bot invocation
   - Flow disconnected

## Root Cause Analysis

The IVA Dialog Flow v2 has a **critical structural issue**: it's missing the intermediate "Play prompt" step OR the prompt isn't being played correctly.

### Expected Flow Structure:
```
1. Init (Welcome) 
   ↓
2. Init Lambda (GR1000) ← ✅ WORKS
   ↓
3. Play Prompt ("Press 1 for English...") ← ❌ FAILS HERE
   ↓
4. Lex Bot (Listen for input)
   ↓
5. Code Hook Lambda (Process response)
   ↓
6. Next Init Lambda (DM1000)
```

### Actual v2 Flow Behavior:
```
1. Init (Welcome) ✅
   ↓
2. Init Lambda (GR1000) ✅
   ↓
3. ??? ❌ STOPS
```

## Comparison with Working Flow

Looking at the Connect UI screenshot, the audit history shows:

**Recent versions (all from Nov 15-16):**
- 11/16/25 8:43:02 PM UTC: Published
- 11/16/25 8:42:58 PM UTC: Saved
- 11/16/25 8:39:05 PM UTC: Published
- 11/16/25 8:38:48 PM UTC: Published
- 11/16/25 8:38:42 PM UTC: Saved
- 11/16/25 8:17:37 PM UTC: Published
- 11/16/25 8:17:31 PM UTC: Saved
- **11/16/25 1:49:02 AM UTC: Published** ← This was likely working
- **11/16/25 1:14:07 AM UTC: Published** ← This was definitely working (matches log times)

**Last successful test from logs:** 02:56:33 UTC (Nov 16)
**First failed test:** 20:46:16 UTC (Nov 16)

The flow was working at 1:14:07 AM UTC and stopped working sometime after 02:56:33 UTC.

## Issue in IVA Dialog Flow v2.json

### Problem 1: Lex Block Uses Wrong Prompt Parameter

The "Spanish selection" Lex block has:
```json
"Parameters": {
  "PromptId": "$.External.Description",  // ❌ WRONG
  "LexSessionAttributes": {...}
}
```

**Issue:** `PromptId` is for pre-recorded audio prompts stored in Connect. Using a dynamic text value here will fail.

**Should be:**
```json
"Parameters": {
  "Text": "$.External.prompt",  // ✅ CORRECT for TTS
  "LexSessionAttributes": {...}
}
```

### Problem 2: Missing $.Lex.IntentName in Conditions

All three Lex blocks have incomplete conditions:
```json
"Condition": {
  "Operator": "Equals",
  "Operands": ["digits"]  // ❌ Missing first operand
}
```

**Should be:**
```json
"Condition": {
  "Operator": "Equals",
  "Operands": ["$.Lex.IntentName", "digits"]
}
```

### Problem 3: Possible Missing Code Hook Lambda Blocks

The v2 flow structure shows:
- Init Lambda → Play Prompt → Lex Bot → **Next Init Lambda**

But the working flow had:
- Init Lambda → Play Prompt → Lex Bot → **Code Hook Lambda** → Next Init Lambda

## Why It's Failing at "Play Prompt"

The most likely reason is **Problem 1**: The Lex block is trying to use `PromptId` with a dynamic text value, which Connect doesn't support. This causes the block to fail silently.

### Evidence:
1. Init Lambda returns successfully with `prompt` field
2. No Lex bot logs (Lex was never invoked)
3. No code-hook logs (never reached)
4. Flow disconnects immediately

### What's Happening:
```
Init Lambda ✅
   ↓
Play Prompt block tries to execute
   ↓
Lex block has invalid PromptId parameter
   ↓
Connect can't resolve $.External.Description as a PromptId
   ↓
Block fails
   ↓
Flow goes to error handler → Disconnect
```

## Solution

### Option 1: Fix the v2 Flow (Recommended)

Update all three Lex blocks to use `Text` instead of `PromptId`:

**Spanish selection block:**
```json
"Parameters": {
  "Text": "$.External.prompt",  // Change from PromptId
  "LexSessionAttributes": {
    "DialogModuleId": "$.External.DialogModuleId",
    "Prompts": "$.External.Prompts",
    "Retries": "$.External.Retries",
    "retryCount": "$.External.retryCount",
    "Intents": "$.External.Intents",
    "DigitConstraints": "$.External.DigitConstraints",
    "Feature": "$.External.Feature",
    "Description": "$.External.Description"
  },
  "LexV2Bot": {
    "AliasArn": "arn:aws:lex:us-east-1:951687229029:bot-alias/NA4X6UXYIB/GHHMAD5OJB"
  }
}
```

Also fix the conditions to include `$.Lex.IntentName`.

### Option 2: Use a Working Flow

Import one of these flows that were working earlier:
- **IVA-Dialog-Framework-v1-FIXED.json** (has code-hook Lambda blocks)
- **IVA-Dialog-Framework-v1-FINAL.json** (has code-hook Lambda blocks)

These flows have:
1. Correct `Text` parameter in Lex blocks
2. Complete conditions with `$.Lex.IntentName`
3. Code-hook Lambda blocks after each Lex interaction

### Option 3: Revert to Earlier Version

In the Connect UI, you can revert to the version from **11/16/25 1:14:07 AM UTC** which was working.

## Immediate Action

The quickest fix is to:

1. **Open the v2 flow in Connect UI**
2. **Click on "Spanish selection" Lex block**
3. **Remove the PromptId parameter**
4. **Add Text parameter:** `$.External.prompt`
5. **Repeat for "Pin selection" and "Pin confirmation" blocks**
6. **Save and Publish**

Or simply import **IVA-Dialog-Framework-v1-FIXED.json** which has all the correct configurations.

## Verification

After fixing, test and you should see in logs:
```
1. Init Lambda: Initializing dialog: ContactId=..., DialogModuleId=GR1000
2. Lex session initialized
3. (User presses 1 or 2)
4. Code Hook: Processing intent: digits, state: InProgress
5. Code Hook: Digit validation passed: 1
6. Init Lambda: Initializing dialog: ContactId=..., DialogModuleId=DM1000
```

Currently, you're only seeing steps 1-2, then it stops.
