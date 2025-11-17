# AWS Support Case 176295484800265 - Response Package

## Package Contents

### 1. successful-cli-test.json
Demonstrates the Lex bot working correctly when proper contexts are provided via CLI.
- Command used
- Full Lex response
- Shows "digits" intent matched successfully

### 2. failed-cli-test-without-context.json
Demonstrates the Lex bot falling back when NO contexts are provided.
- Command used
- Full Lex response
- Shows "FallbackIntent" matched (expected behavior)

### 3. init-lambda-response.json
Shows the Init Lambda (iva-dialog-initializer-pilot) returning the correct context structure.
- Lambda payload
- Full Lambda response with activeContexts
- Session attributes structure

### 4. contact-flow-export.json
The complete contact flow JSON that fails to publish in Connect.
- Contains 3 Lex blocks (Spanish selection, PIN selection, PIN confirmation)
- All blocks configured with bot, alias, session attributes, and intents
- Saves successfully but fails on publish

### 5. issue-summary.md
Comprehensive summary of the issue including:
- Root cause analysis
- Configuration details
- Testing evidence
- Troubleshooting attempted
- Questions for AWS Support

## Key Findings

**The Lex bot works perfectly via CLI when contexts are provided.**

The issue is with Amazon Connect's validation or context-passing mechanism when publishing flows with Lex V2 blocks.

## Test Results Summary

- ✅ Lex bot: Working (validated via CLI)
- ✅ Init Lambda: Working (returns correct contexts)
- ✅ Code Hook Lambda: Working (processes intents correctly)
- ❌ Connect flow publishing: **BLOCKED**

## Requested Analysis

1. Why does Connect validation fail when the Lex bot works correctly via CLI?
2. How should Connect pass activeContexts from Lambda to Lex?
3. Is there a configuration issue or is this a Connect bug?

## Contact Flow Logs

Note: We cannot provide contact flow logs for the failure because the flow cannot be published. The error occurs during the publish validation step, before any calls can be made.

However, we can provide:
- Successful Lambda invocation logs
- Successful Lex CLI test logs
- Flow export JSON showing configuration

## Availability for Call

Available for screen-sharing session to demonstrate:
- Lex bot working via CLI
- Lambda functions working
- Connect flow configuration
- Publish failure in real-time
