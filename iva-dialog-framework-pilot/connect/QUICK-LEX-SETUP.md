# Quick Lex Block Setup Checklist

After importing `iva-full-dialog-flow.json`, configure the 3 Lex blocks:

## Block 1: Language Selection (after "Play Prompt" for GR1000)

1. ☐ Click on the "Get customer input" block (after GR1000 prompt)
2. ☐ Change dropdown from "Text to speech" to **"Amazon Lex"**
3. ☐ Bot: `iva-dialog-pilot`
4. ☐ Alias: `TestAlias`
5. ☐ Session attributes → Add parameter:
   - Type: **External**
   - Attribute: `External.sessionState.sessionAttributes`
6. ☐ Intents → Add: **Digit**
7. ☐ Click "Save"

## Block 2: PIN Collection (after "Play Prompt" for DM1000)

1. ☐ Click on the "Get customer input" block (after DM1000 prompt)
2. ☐ Change dropdown from "Text to speech" to **"Amazon Lex"**
3. ☐ Bot: `iva-dialog-pilot`
4. ☐ Alias: `TestAlias`
5. ☐ Session attributes → Add parameter:
   - Type: **External**
   - Attribute: `External.sessionState.sessionAttributes`
6. ☐ Intents → Add: **Digit**
7. ☐ Click "Save"

## Block 3: Confirmation (after "Play Prompt" for DM1001)

1. ☐ Click on the "Get customer input" block (after DM1001 prompt)
2. ☐ Change dropdown from "Text to speech" to **"Amazon Lex"**
3. ☐ Bot: `iva-dialog-pilot`
4. ☐ Alias: `TestAlias`
5. ☐ Session attributes → Add parameter:
   - Type: **External**
   - Attribute: `External.sessionState.sessionAttributes`
6. ☐ Intents → Add: **YesNo**
7. ☐ Click "Save"

## Final Steps

1. ☐ Click "Save" on the flow
2. ☐ Click "Publish"
3. ☐ Assign to a phone number (Channels → Phone numbers)
4. ☐ Test by calling the number

## Expected Flow

1. "Welcome to the IVA Dialog Framework"
2. "Press 1 for English, or press 2 for Spanish" (from DynamoDB)
3. "Please enter your four digit PIN" (from DynamoDB)
4. "Do you know your PIN?" (from DynamoDB)
5. "Thank you. Your language selection, PIN, and confirmation have been collected successfully."

## Troubleshooting

- **Prompts don't play**: Check Lambda logs with `./scripts/logs.sh initializer`
- **Lex doesn't match intent**: Verify session attributes are set correctly
- **Lambda errors**: Check logs with `./scripts/logs.sh code-hook`
