# CRITICAL ISSUE FOUND - Contact Flow Configuration Error

## Test Details
- **Time:** 14:09:40 UTC (8:09 AM CST)
- **ContactId:** 6089e0c6-b3ba-436c-9ece-4e7062b0ddf6
- **Flow:** IVA Dialog Flow v2 (ID: 0bec0265-6be6-47e8-b18b-b956759bd472)

## Issue Confirmed

I exported the currently published flow and found the exact problem in the **"Spanish selection" Lex block**:

### Problem 1: Invalid PromptId Parameter ⚠️ CRITICAL

```json
{
  "Parameters": {
    "PromptId": "$.External.Description",  // ❌ WRONG - This causes the failure
    "LexV2Bot": {...},
    "LexSessionAttributes": {...}
  }
}
```

**Why this fails:**
- `PromptId` is for **pre-recorded audio files** stored in Amazon Connect
- You cannot use a dynamic text value (like `$.External.Description`) as a PromptId
- Connect tries to look up a prompt with ID "Language selection" (the value of Description)
- No such prompt exists
- The block fails silently
- Flow goes to error handler → Disconnect

**The fix:**
```json
{
  "Parameters": {
    "Text": "$.External.prompt",  // ✅ CORRECT - Use Text for TTS
    "LexV2Bot": {...},
    "LexSessionAttributes": {...}
  }
}
```

### Problem 2: Incomplete Condition Check

```json
"Condition": {
  "Operator": "Equals",
  "Operands": ["digits"]  // ❌ Missing $.Lex.IntentName
}
```

**Why this fails:**
- The condition is comparing "digits" to... nothing
- It should compare `$.Lex.IntentName` to "digits"
- This will cause the condition to never match
- Flow will go to "NoMatchingCondition" error handler

**The fix:**
```json
"Condition": {
  "Operator": "Equals",
  "Operands": ["$.Lex.IntentName", "digits"]  // ✅ CORRECT
}
```

## Why the Flow Stops After Welcome Prompt

**Execution sequence:**

1. ✅ "Init" block plays: "Welcome to the I V A Dialog Framework"
2. ✅ "Init for spanish selection" Lambda executes successfully
   - Returns: `prompt: "Press 1 for English, or press 2 for Spanish"`
   - Returns: `Description: "Language selection"`
3. ✅ "Play spanish selection" block plays the prompt correctly
   - Uses: `Text: "$.External.prompt"` ✅
4. ❌ **"Spanish selection" Lex block FAILS**
   - Tries to use: `PromptId: "$.External.Description"`
   - Connect looks for a prompt file with ID "Language selection"
   - Prompt doesn't exist
   - Block fails
   - Goes to error handler
5. ❌ "z9999999..." error block plays: "I'm sorry, there was an error..."
6. ❌ "x0000000..." disconnect block ends the call

## The Same Issue Exists in All 3 Lex Blocks

✅ **CONFIRMED:** All three Lex blocks have the same issues:

1. **Spanish selection** (GR1000) - ❌ Has `PromptId: $.External.Description` + incomplete condition
2. **Pin selection** (DM1000) - ❌ Has `PromptId: $.External.Description` + incomplete condition
3. **Pin confirmation** (DM1001) - ❌ Has `PromptId: $.External.Description` + incomplete condition

## Solution

I've created a corrected version of the flow: **IVA-Dialog-Flow-v2-CORRECTED.json**

### Changes Made:

**For all 3 Lex blocks (Spanish selection, Pin selection, Pin confirmation):**

1. ✅ Removed `PromptId` parameter
2. ✅ Added `Text: "$.External.prompt"` parameter
3. ✅ Fixed conditions to include `$.Lex.IntentName` as first operand

### How to Apply the Fix

**Option 1: Import the Corrected Flow (Recommended)**

```bash
# The corrected flow is saved as: IVA-Dialog-Flow-v2-CORRECTED.json
```

1. Open Amazon Connect console
2. Go to Routing → Contact flows
3. Open "IVA Dialog Flow v2"
4. Click dropdown next to "Save" → "Import flow (beta)"
5. Select `IVA-Dialog-Flow-v2-CORRECTED.json`
6. Click "Import"
7. Click "Save"
8. Click "Publish"

**Option 2: Manual Fix in Connect UI**

1. Open "IVA Dialog Flow v2" in Connect console
2. For each Lex block (Spanish selection, Pin selection, Pin confirmation):
   - Click on the block
   - In the "Text to play" section:
     - Remove any PromptId reference
     - Select "Text" option
     - Enter: `$.External.prompt`
   - In the "Intents" section, for each condition:
     - Change from: `Equals: digits`
     - To: `$.Lex.IntentName Equals digits`
   - Click "Save"
3. Click "Save" (top right)
4. Click "Publish"

## Verification

After applying the fix, test the flow. You should see in the logs:

```
1. Init Lambda: Initializing dialog: ContactId=..., DialogModuleId=GR1000 ✅
2. Lex session initialized ✅
3. (User hears: "Press 1 for English, or press 2 for Spanish") ✅
4. (User presses 1 or 2) ✅
5. Code Hook: Processing intent: digits, state: InProgress ✅
6. Code Hook: Digit validation passed: 1 ✅
7. Init Lambda: Initializing dialog: ContactId=..., DialogModuleId=DM1000 ✅
8. (Flow continues to PIN collection) ✅
```

Currently, the flow stops at step 3 because the Lex block fails when trying to use PromptId.

## Why This Happened

The flow was likely created or edited using the Connect UI, and someone selected "Prompt" instead of "Text" for the Lex block's customer input prompt. This caused Connect to save `PromptId` instead of `Text` in the JSON.

The "Prompt" option is for pre-recorded audio files stored in Connect's prompt library, while "Text" is for dynamic text-to-speech.

## Root Cause Summary

**The flow fails because:**
1. Lex blocks use `PromptId` (for audio files) instead of `Text` (for TTS)
2. Connect tries to find an audio prompt with ID "Language selection"
3. No such prompt exists
4. Block fails silently
5. Flow goes to error handler → "I'm sorry, there was an error" → Disconnect

**The fix:**
- Change all Lex blocks to use `Text: "$.External.prompt"` instead of `PromptId`
- Fix conditions to include `$.Lex.IntentName`
