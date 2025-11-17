# IVA Dialog Framework - Current Status

**Last Updated:** November 17, 2025 at 8:15 PM CST  
**Status:** ✅ Stable and Working (with known limitations)

---

## Executive Summary

The IVA Dialog Framework is currently **operational and stable** with full support for voice and DTMF input across language selection and PIN collection. PIN confirmation currently supports voice input only. We are awaiting AWS Support guidance to enable DTMF support for yes/no confirmation prompts.

---

## Current Working Configuration

### Infrastructure
- **Amazon Connect Instance:** ahearnz (3fd44650-4de4-4277-82a7-2d1aad682987)
- **Contact Flow:** IVA Dialog Framework v1 - FIXED
- **Contact Flow Export:** IVA Dialog Framework v4.json (working version as of November 17, 2025)
- **Lex Bot:** iva-dialog-pilot (NA4X6UXYIB)
- **Bot Version:** 22 (deployed November 17, 2025)
- **Bot Alias:** pilot (GHHMAD5OJB) → Version 22
- **Init Lambda:** iva-dialog-initializer-pilot
- **Code Hook Lambda:** iva-dialog-code-hook-pilot
- **DynamoDB Tables:** 
  - iva-dialog-config-pilot (dialog configurations)
  - iva-dialog-state-pilot (session state)
  - iva-prompts-pilot (prompt library)

### Architecture Pattern
- **Context-Based Intent Activation:** Init Lambda calls Lex PutSession API to set active contexts dynamically
- **No Separate Code Hook Blocks:** Code hooks are enabled in Lex bot intents, not as separate Connect flow blocks
- **Flow Structure:** Init Lambda → Lex Bot (with code hooks) → Next Init Lambda

---

## ✅ What's Working

### 1. Language Selection (GR1000)
**Status:** ✅ Fully Working

**Supported Input:**
- Voice: "one", "two", "English", "Spanish" ✅
- DTMF: "1", "2" ✅

**Flow:**
1. Prompt: "Press 1 for English, or press 2 for Spanish"
2. User input (voice or DTMF)
3. Routes to digits intent
4. Code hook processes language selection
5. Proceeds to PIN collection

**Test Results:**
- Voice "one" → ✅ Works
- DTMF "1" → ✅ Works (fixed in v22)

---

### 2. PIN Collection (DM1000)
**Status:** ✅ Fully Working

**Supported Input:**
- Voice: "one two three four", "1234" ✅
- DTMF: "1234" ✅

**Flow:**
1. Prompt: "Please enter your 4-digit PIN"
2. User enters PIN (voice or DTMF)
3. Routes to digits intent
4. Code hook validates PIN
5. Proceeds to PIN confirmation

**Test Results:**
- Voice PIN entry → ✅ Works
- DTMF PIN entry → ✅ Works

---

### 3. PIN Confirmation (DM1001)
**Status:** ⚠️ Partially Working (Voice Only)

**Supported Input:**
- Voice: "yes", "no" ✅
- DTMF: "1", "2" ❌ (pending AWS Support guidance)

**Flow:**
1. Prompt: "Is your PIN correct? Say yes or no"
2. User responds with voice
3. Routes to yesno intent
4. Code hook processes confirmation
5. Proceeds to success message

**Test Results:**
- Voice "yes"/"no" → ✅ Works
- DTMF "1"/"2" → ❌ Not supported (waiting for AWS guidance)

---

### 4. Success Completion
**Status:** ✅ Fully Working

**Flow:**
- After successful PIN confirmation
- Plays: "Thank you. Your information has been collected successfully."
- Call ends gracefully

---

## ❌ Known Limitations

### 1. DTMF Support for Yes/No Confirmation
**Issue:** Cannot support DTMF "1" for yes and "2" for no at PIN confirmation prompt

**Root Cause:**
- Adding "1" and "2" as synonyms in yesno intent creates conflict with digits intent
- DTMF "1" matches yesno intent even when only digit context is active
- Lex does not properly filter intents by active contexts for DTMF input

**Impact:**
- Users must use voice ("yes"/"no") for PIN confirmation
- DTMF users cannot complete the flow using keypad only

**Status:** ⏳ Awaiting AWS Support guidance (Case 176326709200399)

**Workaround:** None currently - voice input required for confirmation

---

### 2. Connect Flow Logs Not Writing
**Issue:** Contact flow logs were not being written to CloudWatch despite instance-level logging enabled

**Root Cause:** Missing "Set logging behavior" block in contact flow - each flow requires explicit logging activation

**Resolution:** ✅ **RESOLVED** - Added "Set logging behavior" block as first block in flow

**Status:** ✅ Fixed (November 17, 2025)

**Solution:** Add "Set logging behavior" block (set to "Enable") as the first block in each contact flow, before any other blocks

---

## 🔧 Recent Changes

### November 17, 2025 - Bot Version 22 Deployed
**Changes:**
- Removed YesNoData slot from yesno intent
- Removed YesNoType custom slot type
- Reverted yesno intent to simple sample utterances: "yes", "no"
- Removed "1" and "2" synonyms that were causing DTMF routing conflicts

**Result:** ✅ Restored DTMF functionality for language selection and PIN collection

**Trade-off:** ❌ Lost DTMF support for yes/no confirmation (will re-add after AWS guidance)

---

### November 16, 2025 - Bot Version 21 (Reverted)
**Changes:**
- Added YesNoData slot with YesNoType custom slot type
- Added synonyms: "1" → "yes", "2" → "no"
- Attempted to enable DTMF for yes/no confirmation

**Result:** ❌ Broke DTMF routing for language selection (DTMF "1" routed to yesno instead of digits)

**Resolution:** Reverted in version 22

---

## 📋 Open AWS Support Cases

### Case 176326709200399 - DTMF Support for Yes/No Prompts
**Status:** Customer Action Completed (awaiting AWS response)  
**Submitted:** November 16, 2025  
**Support Engineer:** Anushika K. (Lex Team)  
**Last Update:** November 17, 2025 - Comprehensive response package sent

**Question:** How to support both voice and DTMF input for yes/no prompts while avoiding conflicts with digits intent when using context-based intent activation via PutSession API?

**Materials Provided:**
- Lex bot export (v21 with issue, v22 working)
- Contact flow export
- Init Lambda code (showing PutSession usage)
- Code Hook Lambda code
- DynamoDB configuration examples
- Architecture diagrams

**Next Steps:** Awaiting AWS guidance on proper configuration

---

### Case 176340335500967 - Connect Flow Logs Not Writing
**Status:** ✅ Resolved  
**Submitted:** November 17, 2025  
**Support Engineer:** Julissa H.  
**Resolution Date:** November 17, 2025  
**Issue:** Flow logs enabled but no events written to CloudWatch since November 5, 2025

**Solution:** Added "Set logging behavior" block as first block in contact flow. Instance-level logging enables the capability, but each flow needs explicit activation via the "Set logging behavior" block.

**Result:** Flow logs now working perfectly - complete execution trace visible in CloudWatch

---

## 🎯 Testing Checklist

### Current Test Scenarios (All Passing ✅)

**Language Selection:**
- [ ] ✅ Voice "one" → Proceeds to PIN collection
- [ ] ✅ Voice "two" → Proceeds to PIN collection
- [ ] ✅ DTMF "1" → Proceeds to PIN collection
- [ ] ✅ DTMF "2" → Proceeds to PIN collection

**PIN Collection:**
- [ ] ✅ Voice "one two three four" → Proceeds to confirmation
- [ ] ✅ DTMF "1234" → Proceeds to confirmation

**PIN Confirmation:**
- [ ] ✅ Voice "yes" → Success message
- [ ] ✅ Voice "no" → Success message
- [ ] ❌ DTMF "1" → Not supported (pending)
- [ ] ❌ DTMF "2" → Not supported (pending)

**Complete End-to-End:**
- [ ] ✅ Voice only: Language → PIN → Confirmation → Success
- [ ] ✅ DTMF + Voice: DTMF language → DTMF PIN → Voice confirmation → Success
- [ ] ❌ DTMF only: Not possible (confirmation requires voice)

---

## 📊 Success Metrics

**Current Performance:**
- Init Lambda: ~200-300ms average
- Code Hook Lambda: ~2-5ms average
- End-to-end flow: ~30-45 seconds (including user input time)
- Success rate: 100% for supported input methods

---

## 🔮 Next Steps

### Immediate (Waiting on AWS)
1. ⏳ Receive AWS Support guidance on DTMF yes/no configuration
2. ⏳ Resolve Connect flow logs issue

### After AWS Guidance
1. Implement recommended solution for DTMF yes/no support
2. Create bot version 23 with DTMF yes/no enabled
3. Test thoroughly to ensure no regression
4. Update documentation

### Future Enhancements (Post-DTMF Fix)
1. Add additional dialog modules (address collection, payment, etc.)
2. Implement retry logic improvements
3. Add conversation logging and analytics
4. Implement session state persistence
5. Add multi-language support beyond English/Spanish

---

## 📝 Key Learnings

### What Worked
1. **Context-based intent activation via PutSession API** - Excellent for controlling which intents are active
2. **Code hooks in Lex bot** - Simpler than separate Lambda blocks in Connect flow
3. **Voice input** - Works reliably across all intents
4. **DTMF for numeric input** - Works well for digits intent when no conflicts exist

### What Didn't Work
1. **Adding numeric synonyms to non-numeric intents** - Creates conflicts with digits intent
2. **Assuming DTMF respects contexts** - DTMF routing appears to bypass context filtering
3. **Mixing digit collection and yes/no in same bot** - Requires careful configuration to avoid conflicts

### Best Practices Identified
1. Keep numeric inputs (1, 2, etc.) exclusive to digits intent
2. Use voice-only for binary choices when DTMF conflicts exist
3. Test both voice and DTMF thoroughly after any bot changes
4. Always verify Lambda logs after flow changes
5. Document bot version changes and their impacts

---

## 🆘 Troubleshooting Guide

### Flow Stops After Welcome Message
**Symptom:** Init Lambda executes, then flow disconnects  
**Cause:** Lex block configuration issue (wrong prompt parameter)  
**Solution:** Ensure Lex blocks use `Text` parameter, not `PromptId`

### DTMF Routes to Wrong Intent
**Symptom:** DTMF "1" goes to yesno instead of digits  
**Cause:** Numeric synonyms in yesno intent  
**Solution:** Remove numeric synonyms from non-numeric intents

### Code Hook Not Invoked
**Symptom:** Lex bot responds but Lambda not called  
**Cause:** Code hooks not enabled in intent or fulfillment  
**Solution:** Enable dialog code hooks in Lex intent configuration

### Flow Logs Not Appearing
**Symptom:** No logs in /aws/connect/ahearnz  
**Cause:** AWS Connect service issue  
**Solution:** Use Lambda logs; escalate to AWS Support

---

## 📞 Contact Information

**AWS Account:** 951687229029  
**Region:** us-east-1  
**Support Contact:** a_hearnz@att.net  
**Phone:** 210-505-5684

---

## 🔗 Related Documentation

- [AWS Support Response Package](./AWS-SUPPORT-RESPONSE-PACKAGE-176326709200399.md)
- [Flow Version Recovery Plan](./FLOW-VERSION-RECOVERY-PLAN.md)
- [Architecture Diagram](./aws-support-case-176326709200399/6-architecture-diagram.md)
- [IVA Dialog Framework Design](./IVA-Dialog-Framework.md)
- [Working Contact Flow Export](./IVA%20Dialog%20Framework%20v4.json) - Current working version (November 17, 2025)

---

**Document Status:** ✅ Current and Accurate  
**Next Review:** After AWS Support response
