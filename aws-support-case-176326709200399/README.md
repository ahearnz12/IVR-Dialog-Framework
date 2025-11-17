# AWS Support Case 176326709200399 - Response Package

## Case Summary
**Issue:** DTMF input ("1"/"2") routes to wrong intent despite context-based activation
**Support Engineer:** Anushika K. (Lex Team)
**Date:** November 17, 2025

---

## Package Contents

### 1. `1-lex-bot-export-v21.zip`
Complete Lex bot export (Bot ID: NA4X6UXYIB, Version 21)
- Updated: November 16, 2025
- Contains all intents, slots, and configurations
- **Key intents:** digits, yesno, alphanumeric, agent, help, mainmenu

### 2. `2-contact-flow-export.json`
Amazon Connect contact flow showing three dialog modules:
- GR1000: Language selection
- DM1000: PIN collection (4 digits)
- DM1001: PIN confirmation (yes/no)

### 3. `3-init-lambda-code.go`
Initializer Lambda function that:
- Reads dialog configuration from DynamoDB
- **Calls Lex PutSession API to set active contexts**
- Returns session attributes to Connect

### 4. `4-code-hook-lambda.go`
Dialog code hook Lambda that:
- Processes intent results
- Validates collected data
- Determines next dialog step

### 5. `5-dm1001-config-example.json`
DynamoDB configuration for DM1001 (PIN confirmation)
- Shows YesNo intent enabled, Digit intent disabled
- This config drives which contexts are activated

### 6. `6-architecture-diagram.md`
Visual representation of the flow and context activation

### 7. `7-cloudwatch-logs.txt`
Sample logs showing the issue (if needed)

---

## Key Architecture Points

### Context Activation via PutSession

**Critical Detail:** Our Lex bot does NOT have static input contexts in intent definitions.
Instead, contexts are set dynamically at runtime via the **Lex PutSession API**.

**Flow:**
1. Connect invokes Init Lambda with DialogModuleId
2. Init Lambda reads config from DynamoDB
3. Init Lambda calls **Lex PutSession** to activate only required contexts
4. Connect then invokes Lex bot (contexts already set)
5. User input is processed by Lex with active contexts

**For DM1001 (PIN Confirmation):**
- Init Lambda activates ONLY "yesno" context via PutSession
- digits intent should NOT be active
- But DTMF "1"/"2" still routes to digits intent

### Current Bot Configuration (v21)

**yesno intent:**
- Slot: YesNoData (custom slot type YesNoType)
- Sample utterances: "yes", "no", "{YesNoData}"
- Slot values: "yes", "no"
- Synonyms for "yes": "yeah", "yep", "sure", "correct", "1"
- Synonyms for "no": "nope", "nah", "incorrect", "2"

**digits intent:**
- Slot: DigitData (AMAZON.Number)
- Sample utterances: "one", "two", "three", etc.

---

## The Problem

**Voice Input (Working):**
- User says "yes" → Routes to yesno intent ✅
- User says "no" → Routes to yesno intent ✅

**DTMF Input (Failing):**
- User presses "1" → Routes to digits intent ❌ (should route to yesno)
- User presses "2" → Routes to digits intent ❌ (should route to yesno)

**Why this is wrong:**
- Only "yesno" context is active (set via PutSession)
- digits intent should not be reachable
- DTMF appears to bypass context checking

---

## Questions for AWS Support

1. **Does Lex honor input contexts for DTMF the same as voice?**
   - Voice "yes" correctly routes to yesno intent
   - DTMF "1" incorrectly routes to digits intent
   - Both should respect the active "yesno" context

2. **Does Connect handle DTMF differently than voice when calling Lex?**
   - Is DTMF preprocessed or mapped before reaching Lex?
   - Could this bypass context checking?

3. **How should we configure the bot to handle this scenario?**
   - Your test implementation works - what's the key difference?
   - Should we use static input contexts instead of PutSession?
   - Is there a specific slot configuration we're missing?

---

## Test Scenario to Replicate

1. Create a Lex bot with two intents (no static input contexts)
2. Use PutSession API to activate only "yesno" context
3. Test with voice "yes" → Should route to yesno ✅
4. Test with DTMF "1" → Should route to yesno ❌ (routes to digits)

---

## Additional Information Available

- CloudWatch logs from Init Lambda showing PutSession calls
- CloudWatch logs from Code Hook Lambda showing wrong intent received
- Connect contact flow logs (if flow logs start working)
- DynamoDB dialog configurations
- Full Lambda function code

Please let us know what additional information would be helpful!
