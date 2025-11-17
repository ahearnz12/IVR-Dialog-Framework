# Flow Version Recovery Plan

## Timeline of Events

### Last Known Working Flow
**Date:** November 15, 2025 at 11 PM CST (November 16, 2025 at 02:56:33 AM UTC)
**Flow Version:** Published at 11/16/25 1:14:07 AM UTC
**Evidence:** Lambda logs show complete successful flows with all three modules (GR1000 → DM1000 → DM1001)

### When It Broke
**Date:** November 16, 2025 after 02:56:33 AM UTC
**First Failed Test:** 20:46:16 UTC (2:46 PM CST)
**What Changed:** Flow was modified multiple times between 8:17 PM and 8:43 PM UTC

---

## Connect Flow Version History

From the Connect UI audit history:

```
✅ 11/16/25 1:14:07 AM UTC: Published  ← LAST KNOWN WORKING VERSION
✅ 11/16/25 1:49:02 AM UTC: Published  ← Likely still working
✅ 11/16/25 2:56:33 AM UTC: Last successful test call

❌ 11/16/25 8:17:31 AM UTC: Saved
❌ 11/16/25 8:17:37 AM UTC: Published
❌ 11/16/25 8:38:42 AM UTC: Saved
❌ 11/16/25 8:38:48 AM UTC: Published
❌ 11/16/25 8:39:05 AM UTC: Published
❌ 11/16/25 8:42:58 AM UTC: Saved
❌ 11/16/25 8:43:02 AM UTC: Published  ← Current broken version
❌ 11/16/25 8:46:16 PM UTC: First failed test call
```

---

## How to Recover the Working Flow

### Option 1: Revert to Previous Version in Connect UI (FASTEST)

1. Open Amazon Connect console
2. Navigate to **Routing → Contact flows**
3. Open **"IVA Dialog Framework v1 - FIXED"** (or whatever the flow name is)
4. Click **"Show previous versions"** or **"Version history"**
5. Select version from **11/16/25 1:14:07 AM UTC**
6. Click **"Restore this version"**
7. Click **"Save"** then **"Publish"**

### Option 2: Import a Working Flow File

Import one of these files that have the correct structure:

**Best Option:**
- `IVA-Dialog-Framework-v1-FIXED.json` - Has all fixes from AWS Support

**Alternative:**
- `IVA-Dialog-Framework-v1-FINAL.json`
- `contact-flow-FIXED.json`

**Steps:**
1. Open Amazon Connect console
2. Navigate to **Routing → Contact flows**
3. Click **"Create contact flow"** → **"Import flow (beta)"**
4. Upload the JSON file
5. Click **"Save"** then **"Publish"**
6. Update your phone number to use this flow

### Option 3: Fix the Current Flow Manually

The current flow has these issues:

**Issue 1: Wrong prompt parameter in Lex blocks**
- Current: `"PromptId": "$.External.Description"`
- Should be: `"Text": "$.External.prompt"`

**Issue 2: Incomplete conditions**
- Current: `"Operands": ["digits"]`
- Should be: `"Operands": ["$.Lex.IntentName", "digits"]`

**Steps to fix:**
1. Open the flow in Connect UI
2. Click on each Lex block (Spanish selection, Pin selection, Pin confirmation)
3. Remove `PromptId` parameter
4. Add `Text` parameter with value `$.External.prompt`
5. Fix all conditions to include `$.Lex.IntentName`
6. Save and Publish

---

## What Was Working on November 15/16

**Complete successful flow execution:**
1. Welcome message: "Welcome to the I V A Dialog Framework"
2. Init Lambda (GR1000) - Language selection
3. Lex Bot (plays prompt + listens + code hook processes via Lex) - User presses 1 or 2
4. Init Lambda (DM1000) - PIN collection
5. Lex Bot (plays prompt + listens + code hook processes via Lex) - User enters PIN
6. Init Lambda (DM1001) - PIN confirmation
7. Lex Bot (plays prompt + listens + code hook processes via Lex) - User says yes/no
8. Success message: "Thank you. Your information has been collected successfully."

**Important:** No separate code hook Lambda blocks in Connect flow. Code hooks are enabled in the Lex bot itself, so Lex invokes the Lambda directly during the conversation.

---

## Current Broken Behavior

**What happens now:**
1. Welcome message: "Welcome to the I V A Dialog Framework" ✅
2. Init Lambda (GR1000) executes successfully ✅
3. **STOPS HERE** ❌
4. Flow disconnects ❌

**Why it's broken:**
- Lex block tries to use `PromptId` with dynamic text value
- Connect can't resolve this and fails silently
- Flow goes to error handler and disconnects

---

## Recommended Action

**FASTEST FIX:** Use Option 1 to revert to the version from 11/16/25 1:14:07 AM UTC

This will immediately restore the working flow without any manual edits or imports.

---

## Verification After Recovery

After restoring the working version, make a test call and verify:

1. Lambda logs show Init Lambda for GR1000
2. Lambda logs show Code Hook processing digits intent
3. Lambda logs show Init Lambda for DM1000
4. Lambda logs show Code Hook processing digits intent (PIN)
5. Lambda logs show Init Lambda for DM1001
6. Lambda logs show Code Hook processing yesno intent
7. You hear: "Thank you. Your information has been collected successfully."

---

## Files Available

**Working flow files in your workspace:**
- `IVA-Dialog-Framework-v1-FIXED.json` ← Recommended
- `IVA-Dialog-Framework-v1-FINAL.json`
- `contact-flow-FIXED.json`
- `iva-dialog-framework-pilot/connect/contact-flow-FIXED.json`

**Broken flow files (for reference):**
- `IVA Dialog Flow v2.json` ← Current broken version
- `IVA Dialog Flow v3.json`

---

## Next Steps

1. **Recover the working flow** using Option 1 (revert) or Option 2 (import)
2. **Test the flow** to confirm it works end-to-end
3. **Document what changes were made** on Nov 16 between 8:17 AM and 8:43 AM UTC
4. **Avoid making those changes again** without testing

Would you like me to help you revert to the working version or import one of the working flow files?
