# AWS Support Request: DTMF Support for Yes/No Prompts in Connect + Lex V2

## Issue Summary

We are implementing an IVR dialog framework using Amazon Connect with Lex V2 and need to support both voice and DTMF input for yes/no confirmation prompts. While voice input ("yes"/"no") works correctly, DTMF input ("1" for yes, "2" for no) consistently fails.

## Environment

- **Service**: Amazon Connect with Lex V2 integration
- **Region**: us-east-1
- **Lex Bot ID**: NA4X6UXYIB
- **Working Bot Version**: 18
- **Lambda Code Hook**: iva-dialog-code-hook-pilot

## Current Behavior

### What Works
- Voice input "yes" or "no" at yes/no prompts → ✅ Routes to yesno intent, processes correctly
- DTMF input for digit collection (e.g., 4-digit PIN) → ✅ Routes to digits intent, processes correctly
- Voice input for digit selection → ✅ Routes to digits intent, processes correctly

### What Fails
- DTMF input "1" or "2" at yes/no prompts → ❌ Routes to digits intent, Connect rejects response with error

## Attempted Solutions

### Attempt 1: Add DTMF keys as sample utterances
**Action**: Added "1" and "2" as sample utterances to the yesno intent

**Result**: Bot build succeeded, but runtime failures occurred:
- Bot versions 15, 16, 17 all failed immediately after the welcome prompt
- Error occurred before any user input, suggesting configuration conflict
- Suspected conflict between digits intent and yesno intent both matching "1"

### Attempt 2: Custom slot type with synonyms
**Action**: 
- Created custom slot type "YesNoType" with values "yes" and "no"
- Added synonyms: "1" → "yes", "2" → "no"
- Added slot "YesNoData" to yesno intent using this slot type

**Result**: Same runtime failures as Attempt 1
- Bot versions 19, 20 failed after welcome prompt
- Ambiguity between digits and yesno intents caused failures

### Attempt 3: Lambda code-hook workaround
**Action**:
- Detected when DialogModuleId indicates yes/no context (DM1001)
- When DTMF "1" or "2" received in digits intent, interpreted as yes/no
- Stored yes/no result in session attributes
- Returned "Fulfilled" state with digits intent name

**Result**: Lambda processed correctly, but Connect rejected the response
- Lambda logs show successful processing and "Fulfilled" response
- Connect still routes to error handler
- Suggests Connect validates intent type against dialog configuration

## Technical Details

### Lex Bot Configuration (v18 - Working)
```
digits intent:
  - Sample utterances: "one", "two", "three"
  - Slot: DigitData (AMAZON.Number)
  - Code hooks: Enabled (dialog + fulfillment)
  - Handles both voice and DTMF successfully

yesno intent:
  - Sample utterances: "yes", "no"
  - No slots
  - Code hooks: Enabled (dialog + fulfillment)
  - Handles voice only
```

### Contact Flow Configuration
```json
{
  "Type": "ConnectParticipantWithLexBot",
  "Parameters": {
    "LexV2Bot": {
      "AliasArn": "arn:aws:lex:us-east-1:951687229029:bot-alias/NA4X6UXYIB/GHHMAD5OJB"
    },
    "LexSessionAttributes": {
      "DialogModuleId": "$.External.DialogModuleId",
      "Prompts": "$.External.Prompts",
      ...
    }
  },
  "Transitions": {
    "NextAction": "success-message",
    "Errors": [{"NextAction": "error-handler", "ErrorType": "NoMatchingError"}]
  }
}
```

### Lambda Code-Hook Response (Attempt 3)
```go
return &LexResponse{
    SessionState: ResponseSessionState{
        DialogAction: DialogAction{Type: "Close"},
        Intent: Intent{
            Name:  "digits",  // Original intent from Lex
            State: "Fulfilled",
            Slots: event.SessionState.Intent.Slots,
        },
        SessionAttributes: sessionAttrs,
        ActiveContexts:    buildContexts(nextContext),
    },
}
```

## Questions for AWS Support

1. **What is the recommended pattern for supporting both voice and DTMF input for yes/no prompts in Connect + Lex V2?**
   - Should we use separate intents for DTMF vs voice?
   - Is there a specific slot configuration that avoids conflicts?

2. **Why does adding "1" and "2" to the yesno intent cause runtime failures when the digits intent successfully handles both voice and DTMF?**
   - Is there a way to configure intent priority or disambiguation?
   - Should DTMF keys be handled differently than voice utterances?

3. **Is there a way to configure DTMF key mapping at the Connect level to route specific keys to specific intents?**
   - Can we map "1"/"2" to yesno intent only in certain dialog contexts?
   - Does Connect support context-aware DTMF routing?

4. **Can the Lambda code-hook change the intent name in the response, or does Connect validate against the original Lex-matched intent?**
   - Our testing suggests Connect rejects responses where the intent doesn't match expectations
   - Is there documentation on Connect's intent validation logic?

5. **Are there any known limitations or best practices for mixing digit collection intents with yes/no intents in the same bot?**

## Expected Behavior

When a user is prompted "Press 1 or say 'yes' to continue, press 2 or say 'no' to cancel":
- Pressing "1" should be interpreted as "yes" and proceed to success
- Pressing "2" should be interpreted as "no" and proceed to cancellation
- Saying "yes" should proceed to success (currently works)
- Saying "no" should proceed to cancellation (currently works)

## Business Impact

This is blocking our IVR dialog framework implementation. Yes/no confirmations are critical for user experience, and DTMF support is required for accessibility and user preference.

## Request

Please provide guidance on the correct architecture pattern for supporting both voice and DTMF input for yes/no prompts in Amazon Connect with Lex V2, or confirm if this is a known limitation with a workaround.

---

**Contact Information:**
- AWS Account ID: 951687229029
- Preferred Contact Method: [Email/Phone]
- Severity: [Business Impact]
