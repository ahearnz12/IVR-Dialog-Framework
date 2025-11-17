# Fix Instructions - IVA Dialog Flow v2

## Problem Identified ✅

**All 3 Lex blocks** in the flow have the wrong parameter:
- Using: `PromptId: "$.External.Description"` ❌
- Should use: `Text: "$.External.prompt"` ✅

This causes the flow to fail immediately after the welcome prompt because Connect tries to find a pre-recorded audio file with ID "Language selection" which doesn't exist.

## Quick Fix - Import Corrected Flow

I've created a corrected version: **IVA-Dialog-Flow-v2-CORRECTED.json**

### Steps:

1. Open Amazon Connect console
2. Go to: **Routing → Contact flows**
3. Click on: **"IVA Dialog Flow v2"**
4. Click dropdown next to "Save" → **"Import flow (beta)"**
5. Select: **`IVA-Dialog-Flow-v2-CORRECTED.json`**
6. Click: **"Import"**
7. Click: **"Save"**
8. Click: **"Publish"**
9. **Test the flow**

## Manual Fix - Edit in Connect UI

If you prefer to fix it manually:

### For Each Lex Block (3 total):
- Spanish selection
- Pin selection  
- Pin confirmation

**Do this:**

1. Click on the Lex block
2. Scroll to **"Text to play"** section
3. Remove any "Prompt" selection
4. Select **"Text"** option
5. Enter: **`$.External.prompt`**
6. Scroll to **"Intents"** section
7. For each condition, change:
   - From: `Equals: digits` (or `yesno`)
   - To: **`$.Lex.IntentName Equals digits`** (or `yesno`)
8. Click **"Save"**

After fixing all 3 blocks:
- Click **"Save"** (top right)
- Click **"Publish"**
- **Test the flow**

## What You'll See After the Fix

**Before (current behavior):**
```
1. "Welcome to the I V A Dialog Framework" ✅
2. Lambda initializes GR1000 ✅
3. "Press 1 for English, or press 2 for Spanish" ✅
4. [FAILS - Lex block error] ❌
5. "I'm sorry, there was an error..." ❌
6. Disconnect ❌
```

**After (expected behavior):**
```
1. "Welcome to the I V A Dialog Framework" ✅
2. Lambda initializes GR1000 ✅
3. "Press 1 for English, or press 2 for Spanish" ✅
4. [User presses 1 or 2] ✅
5. Code hook processes digit ✅
6. Lambda initializes DM1000 ✅
7. "Please enter your four digit PIN" ✅
8. [User enters PIN] ✅
9. Code hook validates PIN ✅
10. Lambda initializes DM1001 ✅
11. "Is your PIN correct?" ✅
12. [User says yes/no] ✅
13. Code hook processes confirmation ✅
14. "Thank you. Your information has been collected successfully." ✅
15. Disconnect ✅
```

## Verification

After applying the fix, check the logs:

```bash
# Watch initializer Lambda
aws logs tail /aws/lambda/iva-dialog-initializer-pilot --follow

# In another terminal, watch code-hook Lambda
aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --follow
```

Make a test call. You should see:
1. Initializer logs for GR1000
2. Code-hook logs processing "digits" intent
3. Initializer logs for DM1000
4. Code-hook logs processing "digits" intent
5. Initializer logs for DM1001
6. Code-hook logs processing "yesno" intent

## Why This Happened

The Connect UI has two options for Lex block prompts:
- **"Prompt"** - For pre-recorded audio files (uses `PromptId`)
- **"Text"** - For dynamic text-to-speech (uses `Text`)

Someone selected "Prompt" and entered a dynamic attribute `$.External.Description`, which doesn't work because Connect expects a prompt file ID, not dynamic text.

## Files Created

- **IVA-Dialog-Flow-v2-CORRECTED.json** - Fixed flow ready to import
- **CRITICAL-ISSUE-FOUND.md** - Detailed analysis
- **FIX-INSTRUCTIONS.md** - This file

## Need Help?

If the fix doesn't work, check:
1. Did you publish the flow after saving?
2. Is the correct flow assigned to your phone number?
3. Are the Lambda functions deployed and working?

Run the diagnostic script:
```bash
cd iva-dialog-framework-pilot
./scripts/diagnose-connect-issue.sh
```
