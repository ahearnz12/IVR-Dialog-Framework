# Known Limitation: NoInput Prompts Not Using DynamoDB Configuration

## Issue Summary

The IVR dialog framework currently cannot use custom NoInput prompts from DynamoDB configuration. Instead, NoInput scenarios use a generic prompt defined at the Lex bot slot level.

## Current Behavior

### What Works ✅
**NoMatch Prompts** (invalid input):
- User provides input that doesn't match validation rules (e.g., enters "5" when only "1" or "2" are valid)
- Lambda code-hook is invoked with the invalid input
- Code-hook retrieves custom NoMatch1/NoMatch2 prompts from DynamoDB based on DialogModuleId
- User hears dialog-specific retry prompts
- Retry count and max retries are managed per DynamoDB configuration

### What Doesn't Work ❌
**NoInput Prompts** (timeout/no input):
- User provides no input (timeout after 4 seconds)
- Lambda code-hook is **NOT** invoked (Lex handles timeout at slot level)
- Lex uses its built-in retry mechanism with static slot-level prompts
- Custom NoInput1/NoInput2 prompts from DynamoDB are never retrieved
- Generic prompt is used for all dialog modules

## Technical Root Cause

**Lex Architecture Limitation:**
- **NoMatch**: Lex receives input → calls DialogCodeHook → Lambda can provide custom prompts
- **NoInput**: Lex timeout occurs → Lex slot retry mechanism → Lambda is never invoked

The Lambda code-hook is only called when there is input to validate. When there's no input (timeout), Lex handles the retry internally at the slot level before the code-hook can be invoked.

## Current Workaround

**Temporary Solution:**
- Generic NoInput retry prompts are configured at the Lex slot level
- Same prompt is used across all dialog modules (GR1000, DM1000, DM1001, etc.)
- Prompt: "I didn't hear you. Please try again." (or similar generic message)

**Configuration Location:**
- Lex Bot: iva-dialog-pilot (NA4X6UXYIB)
- Intent: digits (ORQCRPUHPJ)
- Slot: DigitData (SEJSCEPLS1)
- Retry Configuration: promptAttemptsSpecification.Retry1 and Retry2

## Impact

**User Experience:**
- NoInput prompts are less contextual than NoMatch prompts
- All dialog modules use the same generic NoInput message
- Inconsistent with the DynamoDB-driven dialog configuration approach

**Functional Impact:**
- System is fully functional
- Retry logic works correctly
- Only the prompt content is generic rather than dialog-specific

## Proposed Solutions

### Option 1: Static Lex Slot Prompts
**Status**: Tested - Does Not Work  
**Complexity**: Low  
**Description**: Use generic retry prompts configured in Lex slot

**Testing Results (November 16, 2025):**
- Updated DigitData slot prompt to "I did not hear you. Please enter your selection."
- Deployed as bot version 21
- **Test failed**: NoInput prompt was never played

**Why It Failed:**
The architectural conflict between Connect and Lex prevents this approach from working:

1. **Connect plays the initial prompt** from DynamoDB (`$.External.prompt`)
2. **Connect invokes Lex** - Lex doesn't play its own prompt (Connect already played one)
3. **Lex only listens** for input
4. **On timeout**, Lex's retry mechanism doesn't trigger because Lex never played a prompt
5. **Connect receives error** and routes to error handler

**Root Cause:**
- Lex's NoInput retry only works when **Lex plays the prompt**
- Our architecture has **Connect play the prompt** (for dynamic DynamoDB prompts)
- These two approaches are fundamentally incompatible

**Conclusion:**
This option only works if you abandon dynamic prompts and let Lex play all prompts, which breaks the DynamoDB-driven architecture.

**Pros**:
- Simple configuration
- Works with Lex's built-in retry mechanism

**Cons**:
- **Does not work with Connect-played prompts**
- Not customizable per dialog module
- Incompatible with DynamoDB-driven prompt architecture

---

### Option 2: Contact Flow NoInput Handling
**Status**: Not implemented  
**Complexity**: Medium-High  
**Description**: 
- Modify contact flow to catch Lex timeout errors
- Add retry counter logic in contact flow
- Call Lambda to get appropriate NoInput prompt from DynamoDB
- Loop back to Lex block

**Pros**:
- Supports dynamic prompts per dialog module
- Consistent with DynamoDB-driven approach
- Full control over retry logic

**Cons**:
- Requires contact flow redesign
- More complex error handling
- Need to manage retry state in contact flow

---

### Option 3: Disable Lex Retries, Handle in Connect (Recommended)
**Status**: Not implemented  
**Complexity**: Medium  
**Description**:
- Set Lex slot maxRetries to 0 (disable Lex retry mechanism)
- Contact flow catches all NoInput events
- Lambda provides prompts from DynamoDB
- Connect manages retry counter and loops back to Lex

**Pros**:
- Complete control over retry behavior
- Dynamic prompts from DynamoDB
- Consistent with NoMatch handling
- Works with existing Connect-plays-prompt architecture
- Cleaner separation of concerns

**Cons**:
- Requires contact flow modifications
- Additional Lambda invocation per retry
- More complex flow logic
- Lex retry mechanism unused

---

## Detailed Implementation Guide for Option 3

### Step 1: Update Lex Slot Configuration

Disable Lex's built-in retry mechanism:

```bash
aws lexv2-models update-slot \
  --bot-id NA4X6UXYIB \
  --bot-version DRAFT \
  --locale-id en_US \
  --intent-id ORQCRPUHPJ \
  --slot-id SEJSCEPLS1 \
  --slot-name DigitData \
  --slot-type-id AMAZON.Number \
  --value-elicitation-setting '{
    "slotConstraint": "Required",
    "promptSpecification": {
      "messageGroups": [
        {
          "message": {
            "plainTextMessage": {
              "value": "."
            }
          }
        }
      ],
      "maxRetries": 0,
      "allowInterrupt": true
    }
  }'
```

Build and deploy new bot version.

---

### Step 2: Modify Contact Flow Architecture

**Current Flow:**
```
[Init Lambda] → [Play Prompt] → [Lex Block] → [Success]
                                      ↓ (error)
                                 [Error Handler]
```

**New Flow:**
```
[Init Lambda] → [Set retryCount=0] → [Play Prompt] → [Lex Block] → [Success]
                                           ↑              ↓ (NoInput error)
                                           |         [Check retryCount]
                                           |              ↓
                                           |         [Increment retryCount]
                                           |              ↓
                                           |    [retryCount > maxRetries?]
                                           |         ↓ No        ↓ Yes
                                           |    [Get NoInput  [Error Handler]
                                           |     Prompt Lambda]
                                           |         ↓
                                           └─────────┘
```

---

### Step 3: Add Contact Flow Blocks

#### Block A: Set Initial Retry Counter
Add after Init Lambda, before Play Prompt:

```json
{
  "Type": "SetAttributes",
  "Parameters": {
    "Attributes": {
      "retryCount": "0"
    }
  },
  "Identifier": "Set Initial Retry Count",
  "Transitions": {
    "NextAction": "Play Prompt"
  }
}
```

#### Block B: Catch Lex NoInput Error
Modify Lex block error handling:

```json
{
  "Type": "ConnectParticipantWithLexBot",
  "Identifier": "Spanish selection",
  "Transitions": {
    "NextAction": "Init for Pin selection",
    "Errors": [
      {
        "NextAction": "Check Retry Count",
        "ErrorType": "NoMatchingError"  // This includes NoInput timeouts
      }
    ]
  }
}
```

#### Block C: Check Retry Count
```json
{
  "Type": "CheckAttribute",
  "Parameters": {
    "Attribute": "retryCount",
    "ComparisonValue": "2"
  },
  "Identifier": "Check Retry Count",
  "Transitions": {
    "Conditions": [
      {
        "NextAction": "Increment Retry Count",
        "Condition": {
          "Operator": "NumberLessThan",
          "Operands": ["2"]
        }
      }
    ],
    "Errors": [
      {
        "NextAction": "Max Retries Error Handler",
        "ErrorType": "NoMatchingCondition"
      }
    ]
  }
}
```

#### Block D: Increment Retry Counter
```json
{
  "Type": "SetAttributes",
  "Parameters": {
    "Attributes": {
      "retryCount": "$.Attributes.retryCount + 1"
    }
  },
  "Identifier": "Increment Retry Count",
  "Transitions": {
    "NextAction": "Get NoInput Prompt"
  }
}
```

Note: Connect doesn't support arithmetic in SetAttributes. Use this workaround:

```json
{
  "Type": "InvokeLambdaFunction",
  "Parameters": {
    "FunctionArn": "arn:aws:lambda:us-east-1:951687229029:function:iva-dialog-initializer-pilot",
    "InvocationType": "SYNCHRONOUS",
    "LambdaInvocationAttributes": {
      "action": "incrementRetry",
      "retryCount": "$.Attributes.retryCount"
    }
  },
  "Identifier": "Increment Retry Count",
  "Transitions": {
    "NextAction": "Get NoInput Prompt"
  }
}
```

#### Block E: Get NoInput Prompt
```json
{
  "Type": "InvokeLambdaFunction",
  "Parameters": {
    "FunctionArn": "arn:aws:lambda:us-east-1:951687229029:function:iva-dialog-initializer-pilot",
    "InvocationType": "SYNCHRONOUS",
    "LambdaInvocationAttributes": {
      "action": "getNoInputPrompt",
      "DialogModuleId": "$.External.DialogModuleId",
      "retryCount": "$.External.retryCount"
    },
    "ResponseValidation": {
      "ResponseType": "STRING_MAP"
    }
  },
  "Identifier": "Get NoInput Prompt",
  "Transitions": {
    "NextAction": "Play NoInput Prompt"
  }
}
```

#### Block F: Play NoInput Prompt
```json
{
  "Type": "MessageParticipant",
  "Parameters": {
    "Text": "$.External.NoInputPrompt"
  },
  "Identifier": "Play NoInput Prompt",
  "Transitions": {
    "NextAction": "Spanish selection"  // Loop back to Lex
  }
}
```

---

### Step 4: Update Initializer Lambda

Add new actions to handle retry logic:

```go
func handler(ctx context.Context, event InitializerEvent) (*InitializerResponse, error) {
	action := event.Details.Parameters["action"]
	
	switch action {
	case "incrementRetry":
		return handleIncrementRetry(event)
	case "getNoInputPrompt":
		return handleGetNoInputPrompt(ctx, event)
	default:
		// Existing initialization logic
		return handleInitialization(ctx, event)
	}
}

func handleIncrementRetry(event InitializerEvent) (*InitializerResponse, error) {
	retryCountStr := event.Details.Parameters["retryCount"]
	retryCount := 0
	if retryCountStr != "" {
		count, _ := strconv.Atoi(retryCountStr)
		retryCount = count
	}
	
	retryCount++
	
	response := InitializerResponse{
		"retryCount": fmt.Sprintf("%d", retryCount),
	}
	
	return &response, nil
}

func handleGetNoInputPrompt(ctx context.Context, event InitializerEvent) (*InitializerResponse, error) {
	dialogModuleID := event.Details.Parameters["DialogModuleId"]
	retryCountStr := event.Details.Parameters["retryCount"]
	
	retryCount, _ := strconv.Atoi(retryCountStr)
	
	// Fetch dialog config
	config, err := fetchDialogConfig(ctx, dialogModuleID)
	if err != nil {
		return nil, err
	}
	
	// Select appropriate NoInput prompt
	promptKey := fmt.Sprintf("NoInput%d", retryCount)
	prompt, ok := config.Prompts[promptKey]
	if !ok {
		// Fallback to generic prompt
		prompt = "I didn't hear you. Please try again."
	}
	
	response := InitializerResponse{
		"NoInputPrompt": prompt,
		"retryCount": retryCountStr,
	}
	
	return &response, nil
}
```

---

### Step 5: Repeat for Each Dialog

Apply the same pattern to:
- Language selection (GR1000) - "Spanish selection" Lex block
- PIN entry (DM1000) - "Pin selection" Lex block
- PIN confirmation (DM1001) - "Pin confirmation" Lex block

Each needs its own retry counter and NoInput handling loop.

---

### Step 6: Testing

Test each dialog module:

1. **NoInput Retry 1**:
   - Call system
   - Wait for prompt
   - Don't respond
   - Should hear NoInput1 prompt from DynamoDB

2. **NoInput Retry 2**:
   - Don't respond again
   - Should hear NoInput2 prompt from DynamoDB

3. **Max Retries Exceeded**:
   - Don't respond third time
   - Should route to error handler

4. **Successful Input After Retry**:
   - Hear NoInput1 prompt
   - Provide valid input
   - Should proceed normally

---

### Estimated Effort

- **Lex configuration**: 30 minutes
- **Contact flow modifications**: 3-4 hours (6 new blocks × 3 dialogs)
- **Lambda updates**: 1-2 hours
- **Testing**: 1-2 hours
- **Total**: 5-8 hours

---

### Alternative: Simplified Approach

If the full implementation is too complex, consider:
- Implement only for critical dialogs (e.g., PIN entry)
- Use a single generic NoInput prompt instead of NoInput1/NoInput2
- Reduce retry count to 1 to simplify logic

---

## Recommendation

**Implement Option 3** when time permits to achieve:
- Consistency between NoInput and NoMatch handling
- Full DynamoDB-driven dialog configuration
- Better user experience with context-specific prompts

## Related Files

- Lambda Code-Hook: `iva-dialog-framework-pilot/lambda/code-hook/main.go`
- Contact Flow: `IVA Dialog Flow v2.json`
- DynamoDB Config Table: `iva-dialog-config-pilot`
- Lex Bot: NA4X6UXYIB (iva-dialog-pilot)
- Bot Version: 18 (current working version)

## DynamoDB Configuration Example

Each dialog module has NoInput prompts configured but they're currently unused:

```json
{
  "DialogModuleId": "GR1000",
  "Prompts": {
    "Initial": "Press 1 for English, or press 2 for Spanish",
    "NoInput1": "I did not hear you. Press 1 for English, or press 2 for Spanish",
    "NoInput2": "Please press 1 for English, or press 2 for Spanish",
    "NoMatch1": "I did not understand. Press 1 for English, or press 2 for Spanish",
    "NoMatch2": "Please enter 1 or 2"
  },
  "Retries": {
    "NoInput": 2,
    "NoMatch": 2
  }
}
```

**Current State**: NoInput1 and NoInput2 are defined but not used. NoMatch1 and NoMatch2 work correctly.

## Date Identified

November 16, 2025

## Status

**Open** - Workaround in place, permanent solution pending prioritization
