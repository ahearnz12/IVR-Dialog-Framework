# PIN Validation and Retry Flow

## Complete User Experience

```
┌─────────────────────────────────────────────────────────────────┐
│ Step 1: Dialog Initialization                                   │
└─────────────────────────────────────────────────────────────────┘

Connect → Lambda Initializer → Returns:
                                 • DialogModuleId: DM1000
                                 • Prompt: "Collect 4-digit PIN"
                                 • Active Context: digit

🤖 System: "Please enter your 4-digit PIN"


┌─────────────────────────────────────────────────────────────────┐
│ Step 2: User Enters Invalid PIN (2 digits)                      │
└─────────────────────────────────────────────────────────────────┘

👤 User: "12"
         ↓
    Lex Bot (with digit context active)
         ↓
    Matches: DigitIntent
    Slot: DigitData = "12"
         ↓
    Lambda Code Hook
         ↓
    Validation: len("12") != 4 ❌
         ↓
    Returns:
    • DialogAction: ElicitIntent (ask again)
    • Intent State: InProgress
    • Message: "Please enter exactly 4 digits for your PIN."
    • Active Context: digit (re-activated)
    • DigitData: NOT stored

🤖 System: "Please enter exactly 4 digits for your PIN."


┌─────────────────────────────────────────────────────────────────┐
│ Step 3: User Corrects and Enters Valid PIN (4 digits)           │
└─────────────────────────────────────────────────────────────────┘

👤 User: "1234"
         ↓
    Lex Bot (digit context still active)
         ↓
    Matches: DigitIntent
    Slot: DigitData = "1234"
         ↓
    Lambda Code Hook
         ↓
    Validation: len("1234") == 4 ✅
         ↓
    Returns:
    • DialogAction: Close (complete)
    • Intent State: Fulfilled
    • DigitData: "1234" (stored)
    • DM1000_complete: "true"
    • DM1000_value: "1234"

🤖 System: [Fulfillment prompt from dialog config]
         ↓
    Returns to Connect
```

## Key Features

### ✅ Validation Logic (in Lambda)
- Checks if input is exactly 4 digits
- Rejects inputs that are too short or too long
- Provides clear, actionable error message

### ✅ Context Management
- Digit context activated on initialization
- Re-activated after validation failure
- Ensures user stays in PIN collection flow

### ✅ Session State Preservation
- DialogModuleId maintained throughout
- Session attributes preserved across retries
- No data stored until validation passes

### ✅ User Experience
- Clear error messages
- Immediate feedback
- Seamless retry without restarting dialog

## Test Results

All validation scenarios tested and working:

| Input | Length | Result | Message |
|-------|--------|--------|---------|
| "1234" | 4 | ✅ Accepted | Dialog completed |
| "12" | 2 | ❌ Rejected | "Please enter exactly 4 digits for your PIN." |
| "123" | 3 | ❌ Rejected | "Please enter exactly 4 digits for your PIN." |
| "12345" | 5 | ❌ Rejected | "Please enter exactly 4 digits for your PIN." |
| "123456" | 6 | ❌ Rejected | "Please enter exactly 4 digits for your PIN." |

## Architecture Decision

**Validation in Lambda (not Lex)** ✅

**Benefits:**
- Flexible business logic
- Easy to modify validation rules
- Consistent across all channels
- Can validate against external systems
- Better error messages
- Centralized and testable

**Alternative (Lex slot validation):**
- Limited to basic patterns
- Hard to change
- Less flexible error messages
- Channel-specific only
