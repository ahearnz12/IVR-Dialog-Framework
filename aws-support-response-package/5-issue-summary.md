# Amazon Connect Lex V2 Integration Issue - Detailed Summary

## Case Information
- **Case ID:** 176295484800265
- **Connect Instance ID:** 3fd44650-4de4-4277-82a7-2d1aad682987
- **Lex Bot ID:** NA4X6UXYIB
- **Lex Bot Alias ID:** GHHMAD5OJB (TestAlias)
- **Lex Bot Version:** 9
- **Region:** us-east-1

## Problem Statement
Cannot publish ANY contact flows containing Lex V2 bot blocks. Error message:
```
Invalid or missing parameter data
One or more parameters are invalid or missing.
```

This occurs even with:
- Brand new flows created from scratch
- Minimal flows (Entry → Lex → Disconnect)
- Flows where Lex blocks are recreated fresh

## Root Cause Analysis

### Key Finding: Context Dependency
The Lex bot **requires contexts to be active** for intent matching to work:

**✅ WITH Contexts (works):**
```bash
aws lexv2-runtime recognize-text \
  --session-state '{"activeContexts":[{"name":"digit",...}],...}' \
  --text "1234"
# Result: Matches "digits" intent ✅
```

**❌ WITHOUT Contexts (fails):**
```bash
aws lexv2-runtime recognize-text \
  --text "1234"
# Result: Matches "FallbackIntent" ❌
```

### Flow Architecture
```
1. Init Lambda (iva-dialog-initializer-pilot)
   ↓ Returns: activeContexts + sessionAttributes
2. Connect stores in: External.sessionState.sessionAttributes
3. Lex Block
   ↓ Should pass: activeContexts to Lex
4. Lex matches intent (if contexts present)
5. Code Hook Lambda processes result
```

### The Problem
Connect's validation is failing when trying to publish flows with Lex V2 blocks, possibly because:
1. Connect doesn't recognize the context-passing pattern
2. Validation doesn't account for contexts being set by Lambda
3. There's a bug in Connect's Lex V2 integration validation

## Configuration Details

### Lex Bot Configuration
- **Bot Name:** iva-dialog-pilot
- **Alias:** TestAlias → Version 9
- **Intents:** digits, yesno, help, agent, mainmenu, FallbackIntent
- **Context-based:** Yes (intents require specific contexts to be active)
- **Fulfillment Lambda:** Disabled (Connect handles fulfillment via separate Lambda blocks)

### Connect Flow Configuration
**Lex Block Settings:**
- Bot: iva-dialog-pilot
- Alias: TestAlias
- Session Attributes: `External.sessionState.sessionAttributes` → `External.sessionState.sessionAttributes`
- Intents: Selected from dropdown (digits, yesno)

**Lambda Blocks:**
- Init Lambda: `iva-dialog-initializer-pilot` (sets contexts before Lex)
- Code Hook Lambda: `iva-dialog-code-hook-pilot` (processes Lex response)

### IAM & Permissions
✅ Resource-based policy on Lex bot alias allows Connect:
```json
{
  "Effect": "Allow",
  "Principal": {"Service": "connect.amazonaws.com"},
  "Action": ["lex:RecognizeText", "lex:StartConversation"],
  "Resource": "arn:aws:lex:us-east-1:951687229029:bot-alias/NA4X6UXYIB/GHHMAD5OJB",
  "Condition": {
    "StringEquals": {"AWS:SourceAccount": "951687229029"},
    "ArnEquals": {"AWS:SourceArn": "arn:aws:connect:us-east-1:951687229029:instance/3fd44650-4de4-4277-82a7-2d1aad682987"}
  }
}
```

✅ Bot associated in Connect console: Contact flows → Amazon Lex
✅ Lex Bot Management enabled in Connect instance
✅ Bot has tag: `AmazonConnectEnabled=true`

## Testing Evidence

### CLI Testing Results
| Test | Context | Input | Result | Status |
|------|---------|-------|--------|--------|
| 1 | ✅ digit | "1234" | digits intent | ✅ PASS |
| 2 | ❌ none | "1234" | FallbackIntent | ❌ FAIL |
| 3 | ✅ yesno | "yes" | yesno intent | ✅ PASS |
| 4 | ❌ none | "yes" | FallbackIntent | ❌ FAIL |

### Lambda Testing Results
| Lambda | Test | Result | Status |
|--------|------|--------|--------|
| iva-dialog-initializer-pilot | GR1000 | Returns digit context | ✅ PASS |
| iva-dialog-initializer-pilot | DM1000 | Returns digit context | ✅ PASS |
| iva-dialog-initializer-pilot | DM1001 | Returns yesno context | ✅ PASS |
| iva-dialog-code-hook-pilot | digits intent | Processes correctly | ✅ PASS |
| iva-dialog-code-hook-pilot | yesno intent | Processes correctly | ✅ PASS |

### Connect Flow Testing Results
| Action | Result | Status |
|--------|--------|--------|
| Create new flow | ✅ Success | ✅ |
| Add Lex block | ✅ Success | ✅ |
| Configure bot | ✅ Success | ✅ |
| Select intent from dropdown | ✅ Success | ✅ |
| Save flow | ✅ Success | ✅ |
| **Publish flow** | ❌ **Invalid parameter data** | ❌ |

## Troubleshooting Attempted

### 1. Bot Configuration
- ✅ Rebuilt bot multiple times
- ✅ Created new versions (up to Version 9)
- ✅ Updated alias to point to built version (not DRAFT)
- ✅ Disabled fulfillment Lambda in Lex
- ✅ Added required tag
- ✅ Verified intents exist in version

### 2. Connect Configuration
- ✅ Removed and re-added bot association
- ✅ Enabled Lex Bot Management
- ✅ Verified resource-based policy
- ✅ Recreated Lex blocks from scratch
- ✅ Created minimal test flows
- ✅ Tried different session attribute mappings

### 3. JSON Editing
- ✅ Exported flow and manually fixed JSON
- ✅ Corrected Operands array format
- ✅ Added LexInitializationData parameter
- ✅ Fixed metadata conditionMetadata
- ❌ CLI import still rejected with InvalidContactFlowException

## Questions for AWS Support

1. **Context Validation:** Does Connect's publish validation check if contexts will be available at runtime? Our Init Lambda provides contexts, but validation might not account for this.

2. **Session State Format:** What is the exact format Connect expects for passing `activeContexts` to Lex V2? Our mapping is `External.sessionState.sessionAttributes` - is this correct for contexts?

3. **LexInitializationData:** The CLI error mentioned this parameter is required, but the UI doesn't provide a way to configure it. Should this be auto-generated?

4. **Known Issues:** Are there any known issues with Lex V2 context-based intent matching in Connect?

5. **Validation vs Runtime:** Is the validation checking something that would work at runtime but fails validation?

## Files Included

1. `1-successful-cli-test.json` - Lex bot working WITH contexts
2. `2-failed-cli-test-without-context.json` - Lex bot failing WITHOUT contexts
3. `3-init-lambda-response.json` - Init Lambda returning correct contexts
4. `4-contact-flow-export.json` - The flow that won't publish
5. `5-issue-summary.md` - This document

## Next Steps Requested

1. **Validation Analysis:** Can AWS review why the flow validation is failing?
2. **Context Passing:** Confirm the correct way to pass activeContexts from Lambda to Lex in Connect
3. **Workaround:** Is there a configuration change that would allow publishing?
4. **Bug Confirmation:** If this is a bug, can it be escalated to the Connect service team?

## Business Impact

- **Severity:** High - Blocking production deployment
- **Timeline:** Urgent - Project deadline approaching
- **Workaround:** None available
- **Scope:** Cannot deploy ANY flows with Lex V2 integration

## Contact Information

Available for screen-sharing session to demonstrate the issue in real-time.
