# AWS Support Case 176326709200399 - Response Required

## Case Status
**Status:** Pending Customer Action  
**Case ID:** case-951687229029-muen-2025-25305fbd8a795f20  
**Display ID:** 176326709200399  
**Subject:** DTMF Support for Yes/No Prompts in Connect + Lex V2  
**Support Engineer:** Anushika K. (Lex Team)  
**Response Date:** November 17, 2025 12:04 PM UTC

---

## Summary of AWS Response

Anushika has reviewed the case and successfully replicated a basic version of the scenario. She created:

1. **digits intent** - Handles number inputs, collects 4-digit PIN using AMAZON.Number slot
2. **yesno intent** - Processes both voice and DTMF through a custom slot accepting "yes", "no", "one", "two", "1", "2"
   - Uses Slot Capture Success Response branching to confirm Yes/No
   - Basic flow works with bot transitioning from digit collection to yes/no responses

---

## Information Requested from Us

To provide more specific guidance, Anushika needs:

### 1. Lex Bot Export File and Conversation Logs
- Export of the Lex bot (Bot ID: NA4X6UXYIB)
- Conversation logs showing the failure scenario

### 2. Detailed Bot Flow Description
- Sequence of intent invocations
- Complete use case walkthrough
- How intents transition between each other

### 3. Amazon Connect Flow Screenshots and CloudWatch Logs
- Contact flow configuration screenshots
- Relevant CloudWatch logs showing the failures

### 4. Lambda Function Details
- How the Lambda code hook works
- Lambda function code or detailed explanation

---

## Her Understanding of the Issue

Anushika's interpretation:
> "You are seeking guidance on the best practice for handling both voice commands ("yes"/"no") and DTMF inputs (1/2) for a single intent, while avoiding conflicts with a separate intent that collects PIN digits."

**She asks us to confirm if this understanding is correct.**

---

## Her Test Implementation Approach

She used a **custom slot** in the yesno intent that accepts:
- "yes", "no" (voice)
- "one", "two" (voice numbers)
- "1", "2" (DTMF)

This differs from our attempts where we tried:
- Adding "1" and "2" as sample utterances (failed)
- Using synonyms in custom slot type (failed)

---

## Action Items for Us

1. ✅ **Export Lex Bot** - Export bot NA4X6UXYIB
2. ✅ **Gather Conversation Logs** - Get Lex conversation logs showing DTMF failures
3. ✅ **Document Bot Flow** - Write detailed flow description
4. ✅ **Provide Connect Flow** - Screenshots and/or JSON export
5. ✅ **Share CloudWatch Logs** - Relevant logs from Connect and Lambda
6. ✅ **Explain Lambda Function** - Share code or detailed explanation

---

## Key Questions to Address in Response

1. Confirm or correct her understanding of the issue
2. Explain why her approach (custom slot with "1", "2" values) might differ from our attempts
3. Clarify the context-based intent activation we're using
4. Explain the Lambda code hook's role in our architecture

---

## Next Steps

1. Prepare comprehensive response package with all requested materials
2. Upload to AWS Support case
3. Clarify any misunderstandings about our architecture
4. Ask specific questions about her test implementation vs our attempts

---

## Notes

- She apologized for the delay in response
- She has taken full ownership of the case
- She successfully created a working basic version
- The key difference may be in HOW the custom slot is configured vs our attempts
