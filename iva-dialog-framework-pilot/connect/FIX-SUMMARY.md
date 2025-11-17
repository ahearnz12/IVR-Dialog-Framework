# Contact Flow Fixes - Per AWS Support Recommendations

## Issues Identified by Ian (AWS Support)

### Issue 1: Missing Customer Prompt
**Problem:** Lex blocks had no Text/SSML/Prompt configured
**Fix:** Added `"Text": "$.External.Description"` to all Lex blocks

### Issue 2: Wrong Session Attribute Mapping
**Problem:** Using `"External.sessionState.sessionAttributes": "External.sessionState.sessionAttributes"`
**Fix:** Changed to individual attribute mapping:
```json
"LexSessionAttributes": {
  "DialogModuleId": "$.External.DialogModuleId",
  "Prompts": "$.External.Prompts",
  "Retries": "$.External.Retries",
  "retryCount": "$.External.retryCount"
}
```

## Changes Made

### All 3 Lex Blocks Fixed:
1. **Spanish selection** (GR1000)
2. **Pin selection** (DM1000)
3. **Pin confirmation** (DM1001)

### What Changed:
- Added customer prompt using Description from Lambda
- Removed incorrect External.sessionState.sessionAttributes mapping
- Added proper session attribute mapping from Lambda response
- Attributes now passed directly without nested External reference

## Next Steps

1. Import `contact-flow-FIXED.json` into Amazon Connect
2. Verify configuration in Connect console
3. Attempt to publish
4. Test if publishing succeeds
5. Report results to AWS Support
