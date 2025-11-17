# Response Package for AWS Support Case 176326709200399

## To: Anushika K., AWS Lex Support Team

Hi Anushika,

Thank you for taking ownership of this case and for replicating a basic version of the scenario. Your understanding is correct, and I appreciate your detailed response.

---

## Confirming Your Understanding

Yes, your understanding is accurate:
> "You are seeking guidance on the best practice for handling both voice commands ("yes"/"no") and DTMF inputs (1/2) for a single intent, while avoiding conflicts with a separate intent that collects PIN digits."

**Additional Context:** We use **context-based intent activation** where only specific intents are active at any given time based on the dialog state. This is managed through Lex contexts set by our Lambda code hook.

---

## Key Difference: Your Approach vs Our Attempts

Your successful test implementation uses:
- **Custom slot** in yesno intent accepting: "yes", "no", "one", "two", "1", "2"

Our failed attempts:
1. **Attempt 1 (Bot v15-17):** Added "1" and "2" as **sample utterances** to yesno intent → Bot failed at runtime immediately after welcome prompt
2. **Attempt 2 (Bot v19-20):** Created custom slot type with **synonyms** ("1" → "yes", "2" → "no") → Bot failed at runtime immediately after welcome prompt
3. **Current (Bot v21):** Using custom slot type YesNoType with synonyms as in Attempt 2, but WITHOUT input contexts

**Current Status (Bot v21):**
- Voice "yes"/"no" works ✅
- DTMF "1"/"2" routes to digits intent instead of yesno intent ❌
- Bot doesn't fail immediately, but DTMF routing is incorrect

**Critical Question:** Your test implementation works with a custom slot accepting "1" and "2". The key differences might be:
- Are you using input contexts in your test?
- How did you configure the slot values vs synonyms?
- Are there any other configuration differences we should check?

---

## Our Architecture Overview

### Context-Based Intent Activation

We use Lex **input contexts** set dynamically via the **PutSession API** to control which intents are active at each dialog step:

1. **Init Lambda** (invoked before each Lex interaction)
   - Reads dialog configuration from DynamoDB (which intents are enabled for this module)
   - Calls **Lex PutSession API** to set `activeContexts` before Connect invokes the bot
   - For DM1001 (PIN confirmation): Only activates "yesno" context
   - Returns session attributes to Connect

2. **Lex Bot** (context-driven intents at runtime)
   - Intent definitions have NO static input contexts (set dynamically via PutSession)
   - `digits` intent - Activated when "digit" context is set
   - `yesno` intent - Activated when "yesno" context is set
   - Only ONE data collection intent should be active at a time

3. **Code Hook Lambda** (processes intent results)
   - Validates collected data
   - Determines next dialog step
   - Next Init Lambda call will set new contexts for next interaction

### Example Flow: PIN Confirmation (DM1001)

```
1. Connect → Init Lambda (DialogModuleId=DM1001)
   ↓
2. Init Lambda:
   - Reads DM1001 config: YesNo intent enabled, Digit intent disabled
   - Calls Lex PutSession API with activeContexts: [{name: "yesno", ...}]
   - Returns to Connect: SessionAttributes, prompt text, etc.
   ↓
3. Connect plays prompt, then → Lex Bot (yesno context already set via PutSession)
   - User says "yes" → ✅ Routes to yesno intent
   - User presses "1" → ❌ Routes to digits intent (WRONG! Only yesno context is active)
   ↓
4. Lex → Code Hook Lambda
   - If yesno intent: Process confirmation ✅
   - If digits intent: ERROR - unexpected intent ❌
   ↓
5. Connect receives response:
   - If yesno: Proceeds to success
   - If digits: Routes to error handler (intent mismatch)
```

---

## The Core Problem

When a user presses "1" or "2" during a yes/no prompt:
- Init Lambda has called PutSession to activate ONLY the "yesno" context
- User presses "1" (DTMF)
- Lex routes to the **digits intent** (ignoring the active context restriction)
- Connect expects **yesno intent** based on the dialog configuration
- Connect rejects the Lambda response with "NoMatchingError"

**Critical Questions:**
1. Why does DTMF "1" route to digits intent when only yesno context is active via PutSession?
2. Does Lex honor input contexts for DTMF input the same way it does for voice input?
3. Is there a difference in how Connect passes DTMF vs voice to Lex that bypasses context checking?

---

## Materials Being Provided

### 1. Lex Bot Export
**File:** `iva-dialog-pilot-v21-export.zip` (attached)
- Bot ID: NA4X6UXYIB (production)
- Bot Version: 21 (latest, updated November 16, 2025)
- Includes all intents, slots, and configurations

**Key Intents:**
- `digits` - Slot: DigitData (AMAZON.Number), Sample utterances: "one", "two", "three"
- `yesno` - Slot: YesNoData (YesNoType custom slot), Sample utterances: "yes", "no", "{YesNoData}"
- `alphanumeric` - Slot: AlphanumericData (AMAZON.AlphaNumeric)
- `agent`, `help`, `mainmenu` - Global navigation intents

**Current YesNoType Slot Configuration (Version 21):**
- Slot values: "yes", "no"
- Synonyms for "yes": "yeah", "yep", "sure", "correct", "1"
- Synonyms for "no": "nope", "nah", "incorrect", "2"
- Resolution strategy: TOP_RESOLUTION

**IMPORTANT NOTE ABOUT CONTEXTS:** 
- The bot export shows NO input contexts in the intent definitions
- This is CORRECT - contexts are set dynamically at runtime via Lex PutSession API
- Our Init Lambda calls PutSession to activate only the required contexts before each interaction
- For DM1001 (PIN confirmation), only the "yesno" context is activated
- This means only the yesno intent should be active when the user responds

### 2. Contact Flow Export
**Location:** `IVA Dialog Flow v3.json`
- Shows three dialog modules: Language selection (GR1000), PIN collection (DM1000), PIN confirmation (DM1001)
- Each module has: Init Lambda → Lex Block → Code Hook Lambda

### 3. Lambda Functions

**Init Lambda:** `iva-dialog-initializer-pilot`
- Reads dialog configuration from DynamoDB
- Sets activeContexts based on enabled intents
- Returns session attributes for Lex

**Code Hook Lambda:** `iva-dialog-code-hook-pilot`
- Processes intent results
- Validates data
- Determines next dialog step

### 4. Dialog Configuration Example (DM1001 - PIN Confirmation)

```json
{
  "DialogModuleId": "DM1001",
  "Feature": "PIN",
  "Description": "PIN Confirmation",
  "Intents": {
    "YesNo": {"Enabled": true},
    "Digit": {"Enabled": false},
    "Alphanumeric": {"Enabled": false},
    "Help": {"Enabled": false},
    "MainMenu": {"Enabled": false}
  },
  "Prompts": {
    "Initial": "DM1001ini",
    "NoMatch": "DM1001nom",
    "NoInput": "DM1001noi"
  },
  "Retries": {
    "NoInput": 2,
    "NoMatch": 2
  }
}
```

---

## Specific Questions for Anushika

### 1. Custom Slot Configuration
In your working test, how exactly did you configure the custom slot to accept "1" and "2"?
- Did you add them as **slot values** or **synonyms**?
- What slot type did you use (custom vs AMAZON.Confirmation)?
- Can you share the slot configuration JSON?

### 2. Context Behavior and PutSession
In your test:
- Did you use input contexts to control intent activation?
- If yes, did you set them via PutSession API or statically in the intent definition?
- When you activated only the yesno context, did DTMF "1"/"2" still route correctly to yesno intent?
- **Critical:** Does Connect honor contexts set via PutSession for DTMF routing?

### 3. Intent Priority
- Is there a way to configure intent priority when multiple intents could match the same input?
- Does Lex have disambiguation logic for DTMF vs voice inputs?

### 4. Connect Integration
- Does Amazon Connect have any special handling for DTMF routing to Lex intents?
- Can Connect map DTMF keys to specific intents before sending to Lex?

---

## Test Scenario to Replicate

To fully replicate our issue:

1. Create two intents with input contexts:
   - `digits` intent with context `digits`
   - `yesno` intent with context `yesno`

2. Set up a flow where:
   - First interaction: Activate `digits` context, collect 4-digit PIN
   - Second interaction: Activate `yesno` context, ask for confirmation

3. Test the second interaction:
   - Say "yes" → Should route to yesno intent ✅
   - Press "1" → Should route to yesno intent ❌ (routes to digits instead)

---

## CloudWatch Logs

I can provide CloudWatch logs showing:
- Init Lambda successfully setting yesno context
- Code Hook Lambda receiving digits intent when DTMF "1" is pressed
- Connect routing to error handler

**Would you like me to upload specific log excerpts or full log streams?**

---

## Files to Upload

I will prepare a zip file containing:
1. Lex bot export (JSON)
2. Contact flow export (JSON)
3. Lambda function code (Go)
4. Sample dialog configurations (JSON)
5. CloudWatch log excerpts
6. Architecture diagram

**Should I upload this via the S3 uploader or attach to the case?**

---

## Availability for Screen Share

I'm available for a screen-sharing session to demonstrate:
- The working voice input flow
- The failing DTMF input flow
- Lambda logs showing the issue
- Lex bot configuration

**Availability:**
- Monday-Friday: 9 AM - 6 PM CST (UTC-6)
- Phone: 210-505-5684

---

## Summary

The key question is: **How can we configure the yesno intent to accept DTMF "1" and "2" without causing conflicts with the digits intent, especially when using context-based intent activation?**

Your test implementation suggests this is possible. Understanding the specific configuration difference between your working test and our failed attempts will help us resolve this issue.

Thank you for your assistance!

Best regards,
Alexander Hearnz
