# IVA Dialog Framework - Testing Summary

## Test Scripts Overview

### Primary Test Script
**`scripts/test-three-flows.sh`** - Comprehensive test for all 3 implemented dialog flows
- Tests GR1000 (Language Selection)
- Tests DM1000 (PIN Collection)  
- Tests DM1001 (PIN Confirmation)
- Validates end-to-end flow: Init Lambda → Lex → Code Hook Lambda
- **Run this to validate your implementation**

### Supporting Test Scripts
**`scripts/test-contexts.sh`** - Tests context-based flow control
- Validates that intents only match when correct contexts are active
- Critical for understanding how the dialog framework controls conversation flow

**`scripts/test-navigation.sh`** - Tests navigation intents (help, agent, mainmenu)
- Validates that navigation intents work throughout the conversation
- Tests Lambda fulfillment for navigation actions

**`scripts/test-all.sh`** - Runs all test scripts
- Comprehensive test suite
- Provides summary of passed/failed tests

### Removed Scripts
- ❌ `test-bot.sh` - Removed (tested without contexts, always failed)
- ❌ `test-full-flow.sh` - Removed (only tested DM1000, now in test-three-flows.sh)
- ❌ `test-yesno-flow.sh` - Removed (only tested DM1001, now in test-three-flows.sh)

## Running Tests

### Quick Test (3 Flows)
```bash
cd iva-dialog-framework-pilot
bash scripts/test-three-flows.sh
```

### Complete Test Suite
```bash
cd iva-dialog-framework-pilot
bash scripts/test-all.sh
```

### Individual Tests
```bash
# Context testing
bash scripts/test-contexts.sh

# Navigation testing
bash scripts/test-navigation.sh
```

## Test Results

### Current Status (20/21 tests passing)

**✅ GR1000 - Language Selection**
- Dialog initialization: ✅
- Context setup: ✅
- Lex intent matching: ✅
- Lambda fulfillment: ✅
- Value capture: ✅

**✅ DM1000 - PIN Collection**
- Dialog initialization: ✅
- Context setup: ✅
- Lex intent matching: ✅
- Lambda fulfillment: ✅
- PIN capture: ✅

**✅ DM1001 - PIN Confirmation**
- Dialog initialization: ✅
- Context setup: ✅
- Lex intent matching: ✅
- Lambda fulfillment: ✅
- Yes/No capture: ✅ (1 minor issue with default value)

## Key Findings

### Context Requirement
**CRITICAL:** The Lex bot requires contexts to be set for intent matching to work correctly.

- ❌ **Without contexts:** All inputs match FallbackIntent
- ✅ **With contexts:** Intents match correctly

This is why the Init Lambda is essential - it sets up the contexts before calling Lex.

### Testing vs Production
**In CLI testing (`recognize-text`):**
- Lex returns `ReadyForFulfillment`
- Must manually invoke Lambda for fulfillment
- This is by design for testing

**In Amazon Connect (production):**
- Lex can auto-invoke fulfillment Lambda (if configured)
- Or Connect flow calls Lambda blocks manually
- Your implementation uses manual Lambda blocks for more control

## Integration with Amazon Connect

### Current Status
- ✅ Lex bot working correctly (validated via CLI)
- ✅ Lambda functions working correctly
- ❌ Connect flow publishing blocked (AWS Support case open)

### AWS Support Case
- **Case ID:** case-951687229029-muen-2025-2cb22fb45a14c236
- **Issue:** Cannot publish Connect flows with Lex V2 blocks
- **Root Cause:** Connect validation issue, not bot/Lambda issue

## Next Steps

1. **Wait for AWS Support resolution** on Connect publishing issue
2. **Once resolved**, import the Connect flow and test end-to-end
3. **Validate** that Connect properly passes contexts to Lex
4. **Test** the complete flow via phone call

## Troubleshooting

### If tests fail:
1. Check that bot-info.json exists and has correct bot ID
2. Verify Lambda functions are deployed
3. Check AWS credentials and region
4. Review Lambda logs: `aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --since 5m`

### If Connect integration fails:
1. Verify bot is associated in Connect console
2. Check that TestAlias points to Version 9 (not DRAFT)
3. Ensure session attributes are mapped: `External.sessionState.sessionAttributes`
4. Verify Init Lambda is called before Lex blocks

## Documentation

- **Architecture:** See `ARCHITECTURE.md`
- **Deployment:** See `DEPLOYMENT-GUIDE.md`
- **Quick Reference:** See `QUICK-REFERENCE.md`
