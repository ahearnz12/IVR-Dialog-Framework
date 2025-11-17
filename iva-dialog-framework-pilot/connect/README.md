# Amazon Connect Integration

This directory contains Amazon Connect contact flows for the IVA Dialog Framework.

## Contact Flows

### ⭐ `iva-full-dialog-flow.json` (RECOMMENDED)
**Production-ready full dialog flow with Lex integration**
- Language selection (GR1000) using Digit intent (1 or 2)
- PIN collection (DM1000) using Digit intent (4 digits)
- PIN confirmation (DM1001) using YesNo intent
- Complete Lambda code hook integration
- Demonstrates full 3-dialog chaining
- All prompts loaded dynamically from DynamoDB
- **Use this for testing and production**

### `contact-flow-pin-collection.json`
**Simplified PIN-only flow**
- Single dialog module (DM1000)
- Good for isolated testing
- Demonstrates basic Digit intent

## Quick Start

1. **Import the flow:**
   - Open Amazon Connect console → Contact flows
   - Create contact flow → Import flow (beta)
   - Select `iva-full-dialog-flow.json`

2. **Publish:**
   - Click Save → Publish

3. **Assign to phone number:**
   - Go to Channels → Phone numbers
   - Select a number
   - Choose your flow under "Contact flow / IVR"

4. **Test:**
   - Call the number or use "Test flow" in the editor

## What You'll Hear

1. "Welcome to the IVA Dialog Framework"
2. "Press 1 for English, or press 2 for Spanish" (GR1000 - from DynamoDB)
3. "Please enter your four digit PIN" (DM1000 - from DynamoDB)
4. "Do you know your PIN?" (DM1001 - from DynamoDB)
5. "Thank you. Your language selection, PIN, and confirmation have been collected successfully"

## Architecture Flow

```
Customer Call
    ↓
Welcome Message
    ↓
Initialize GR1000 (dialog-initializer Lambda)
    ↓
Play Prompt (from Lambda: "Press 1 for English...")
    ↓
Lex Bot (language selection - Digit intent)
    ↓
Process Response (code-hook Lambda)
    ↓
Initialize DM1000 (dialog-initializer Lambda)
    ↓
Play Prompt (from Lambda: "Please enter your four digit PIN")
    ↓
Lex Bot (PIN collection - Digit intent)
    ↓
Process Response (code-hook Lambda)
    ↓
Initialize DM1001 (dialog-initializer Lambda)
    ↓
Play Prompt (from Lambda: "Do you know your PIN?")
    ↓
Lex Bot (PIN collection - Digit intent)
    ↓
Process Response (code-hook Lambda)
    ↓
Success Message → Disconnect
```

## Setup Details

See `CONNECT-SETUP.md` for detailed configuration instructions.

## Monitoring

View logs:
```bash
# Lambda logs
./scripts/logs.sh initializer
./scripts/logs.sh code-hook

# Or directly
aws logs tail /aws/lambda/iva-dialog-initializer-pilot --follow
aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --follow
```

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Import fails | Ensure Lambda functions and Lex bot are associated with Connect instance |
| No audio | Check telephony settings in Connect |
| Intent not matched | Verify contexts are set correctly in dialog-initializer |
| Lambda errors | Check CloudWatch logs |

## Resources

- [CONNECT-SETUP.md](CONNECT-SETUP.md) - Detailed setup guide
- [SUMMARY.md](SUMMARY.md) - Technical summary
- [../TESTING.md](../TESTING.md) - Testing guide
