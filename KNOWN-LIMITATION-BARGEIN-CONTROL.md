# Known Limitation: Barge-In Control Not Using DynamoDB Configuration

## Issue Summary

The IVR dialog framework currently cannot dynamically control barge-in behavior based on the `BargeIn` setting in DynamoDB configuration. All prompts either allow or disallow barge-in statically, regardless of the dialog module's configuration.

## Current Behavior

### DynamoDB Configuration
Each dialog module has a `BargeIn` setting:

```json
{
  "DialogModuleId": "GR1000",
  "BargeIn": true,
  "Prompts": {
    "Initial": "Press 1 for English, or press 2 for Spanish"
  }
}
```

### What Works ✅
- Lex slot prompts support barge-in when `allowInterrupt: true` is configured
- Lex already has barge-in enabled for digit collection

### What Doesn't Work ❌
- Connect MessageParticipant blocks (used to play prompts from DynamoDB) have static `Interruptible` setting
- The `BargeIn` setting from DynamoDB is not being used to control prompt interruptibility
- All dialog modules have the same barge-in behavior regardless of their configuration

## Technical Root Cause

**Amazon Connect Limitation:**
- MessageParticipant block's `Interruptible` parameter is **static** (set at design time)
- Cannot be dynamically controlled at runtime based on contact attributes
- The parameter is either present or absent in the contact flow JSON

**Current Contact Flow:**
```json
{
  "Type": "MessageParticipant",
  "Parameters": {
    "Text": "$.External.prompt"
  },
  "Identifier": "Play spanish selection"
  // No "Interruptible" parameter = barge-in disabled
}
```

**What We Need:**
```json
{
  "Type": "MessageParticipant",
  "Parameters": {
    "Text": "$.External.prompt",
    "Interruptible": <dynamic value from $.External.BargeIn>  // Not supported!
  }
}
```

## Current Workaround

**Temporary Solution:**
- Barge-in is currently **disabled** on all MessageParticipant prompt blocks
- Users must wait for prompts to finish before entering input
- The `BargeIn` setting in DynamoDB is ignored

## Impact

**User Experience:**
- Users cannot interrupt prompts even when BargeIn is configured as `true`
- Longer interaction times
- Less flexible than intended design

**Functional Impact:**
- System is fully functional
- Only affects user convenience, not core functionality
- Inconsistent with DynamoDB-driven configuration approach

## Proposed Solutions

### Option 1: Conditional Flow with Dual Prompt Blocks (Recommended)
**Status**: Not implemented  
**Complexity**: Medium  
**Description**: Create two prompt blocks per dialog - one interruptible, one not - and route based on DynamoDB BargeIn setting

**Implementation Steps:**
1. **Update Initializer Lambda** to return BargeIn flag:
   ```go
   response["BargeIn"] = dialogConfig.BargeIn // "true" or "false"
   ```

2. **Modify Contact Flow** to add conditional routing:
   ```
   [Init Lambda] 
       ↓
   [Check BargeIn Attribute]
       ↓
   If $.External.BargeIn = "true":
       → [Play Prompt - Interruptible]
   Else:
       → [Play Prompt - Non-Interruptible]
       ↓
   [Lex Block]
   ```

3. **Create Duplicate Prompt Blocks**:
   - "Play prompt (interruptible)" - with `Interruptible: true`
   - "Play prompt (non-interruptible)" - without Interruptible parameter
   - Both play `$.External.prompt`

4. **Repeat for Each Dialog**:
   - Language selection (GR1000)
   - PIN entry (DM1000)
   - PIN confirmation (DM1001)

**Contact Flow JSON Example:**
```json
{
  "Type": "CheckAttribute",
  "Parameters": {
    "Attribute": "BargeIn",
    "ComparisonValue": "true"
  },
  "Transitions": {
    "NextAction": "Play prompt interruptible",
    "Conditions": [
      {
        "NextAction": "Play prompt interruptible",
        "Condition": {
          "Operator": "Equals",
          "Operands": ["true"]
        }
      }
    ],
    "Errors": [
      {
        "NextAction": "Play prompt non-interruptible",
        "ErrorType": "NoMatchingCondition"
      }
    ]
  }
},
{
  "Type": "MessageParticipant",
  "Parameters": {
    "Text": "$.External.prompt",
    "Interruptible": true
  },
  "Identifier": "Play prompt interruptible",
  "Transitions": {
    "NextAction": "Lex Block"
  }
},
{
  "Type": "MessageParticipant",
  "Parameters": {
    "Text": "$.External.prompt"
  },
  "Identifier": "Play prompt non-interruptible",
  "Transitions": {
    "NextAction": "Lex Block"
  }
}
```

**Pros**:
- Fully honors DynamoDB BargeIn configuration
- Maintains DynamoDB-driven architecture
- Flexible per dialog module

**Cons**:
- Doubles the number of prompt blocks in contact flow
- More complex flow design
- Harder to maintain

---

### Option 2: Always Enable Barge-In
**Status**: Not implemented  
**Complexity**: Low  
**Description**: Enable barge-in on all prompt blocks, ignore DynamoDB BargeIn setting

**Implementation Steps:**
1. Update all MessageParticipant blocks to include `"Interruptible": true`
2. Document that BargeIn setting in DynamoDB is not enforced
3. Update DynamoDB configs to set BargeIn=true for all dialogs

**Pros**:
- Simple implementation
- Standard IVR behavior (most systems allow barge-in)
- No flow complexity

**Cons**:
- Loses flexibility of per-dialog barge-in control
- DynamoDB setting becomes documentation only
- Not consistent with framework's configuration-driven approach

---

### Option 3: Remove Connect Prompts, Use Lex Only
**Status**: Not implemented  
**Complexity**: High  
**Description**: Remove MessageParticipant blocks, let Lex play all prompts with barge-in

**Implementation Steps:**
1. Remove all "Play prompt" MessageParticipant blocks
2. Configure Lex slot prompts to use session attributes: `{prompt}`
3. Lex plays prompts with barge-in automatically enabled
4. BargeIn setting would control Lex's `allowInterrupt` parameter

**Pros**:
- Lex natively supports barge-in
- Could potentially make prompts dynamic via session attributes
- Cleaner flow

**Cons**:
- Lex slot prompts don't support session attribute substitution in practice
- Would lose dynamic prompt capability
- Same issue as NoInput prompts (static Lex configuration)
- Not viable with current architecture

---

### Option 4: Accept Current Limitation
**Status**: Current state  
**Complexity**: None  
**Description**: Document that barge-in is not configurable per dialog

**Pros**:
- No additional work
- System is functional

**Cons**:
- User experience not optimal
- Inconsistent with DynamoDB-driven design
- BargeIn setting in DynamoDB is misleading

---

## Implementation Attempt and Findings

**Attempted Solution: Option 1 - Conditional Flow with Dual Prompt Blocks**

**Date Attempted**: November 16, 2025

**Implementation Steps Taken**:
1. ✅ Verified Dialog Initializer returns BargeIn attribute from DynamoDB
2. ✅ Created conditional Compare block to check `$.External.BargeIn`
3. ✅ Created two MessageParticipant blocks:
   - "Play spanish selection - interruptible" with `Interruptible: true` parameter
   - "Play spanish selection - non-interruptible" without parameter
4. ✅ Implemented routing logic based on BargeIn value
5. ✅ Successfully imported flow into Amazon Connect

**Result**: ❌ **Does Not Work**

**Root Cause**: Amazon Connect MessageParticipant blocks do not support the `Interruptible` parameter.

**Technical Details**:
- The `Interruptible: true` parameter can be added to the contact flow JSON
- The flow imports successfully without errors
- However, the parameter has **no effect** on runtime behavior
- The Connect UI does not expose any "Interruptible" or "Barge-in" setting for MessageParticipant blocks
- Barge-in behavior for MessageParticipant blocks is controlled globally at the instance level, not per-block

**Conclusion**: This approach is **not viable** due to Amazon Connect platform limitations.

## Recommendation

**Accept Option 4: Accept Current Limitation**

**Rationale**:
- Option 1 (Conditional Flow) is not technically possible due to Connect limitations
- Option 2 (Always Enable) would require global instance settings, not per-dialog control
- Option 3 (Lex Only) is not viable as Lex doesn't support dynamic prompts from session attributes
- The BargeIn setting in DynamoDB cannot be enforced for MessageParticipant blocks

**Updated Assessment**:
- This is a **platform limitation** of Amazon Connect, not a framework design issue
- Dynamic barge-in control per dialog module is not achievable with current Connect capabilities
- The framework should document this limitation and set consistent barge-in behavior globally

## Implementation Priority

**Status**: ❌ **Not Implementable**

**Reasoning**:
- Amazon Connect does not support per-block barge-in control for MessageParticipant blocks
- The `Interruptible` parameter in contact flow JSON has no effect
- This is a platform limitation, not a framework issue
- Alternative approaches (Lex-only prompts, global settings) do not meet the requirement for dynamic per-dialog control

## Related Issues

- Similar to NoInput prompt limitation (KNOWN-LIMITATION-NOINPUT-PROMPTS.md)
- Part of broader challenge of dynamic configuration in static Connect flows
- May inform future architectural decisions about Connect vs Lex responsibility

## Related Files

- Contact Flow: `IVA Dialog Flow v2.json`
- Initializer Lambda: `iva-dialog-framework-pilot/lambda/dialog-initializer/main.go`
- DynamoDB Config Table: `iva-dialog-config-pilot`

## DynamoDB Configuration Example

```json
{
  "DialogModuleId": "GR1000",
  "BargeIn": true,
  "Description": "Language Selection",
  "Prompts": {
    "Initial": "Press 1 for English, or press 2 for Spanish"
  }
}
```

**Current State**: `BargeIn: true` is defined but not enforced.

## Date Identified

November 16, 2025

## Status

**Closed - Not Implementable** - Amazon Connect platform limitation prevents dynamic barge-in control per dialog module

**Date Closed**: November 16, 2025

**Resolution**: Documented as permanent platform limitation. The BargeIn setting in DynamoDB will remain for future use if AWS adds this capability, but currently has no effect on MessageParticipant block behavior.
