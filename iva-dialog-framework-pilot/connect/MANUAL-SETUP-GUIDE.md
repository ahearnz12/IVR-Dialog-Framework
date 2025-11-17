# Manual Connect Flow Setup Guide

Since the JSON import has Lex block validation issues, here's how to build the flow manually in the Connect UI. This will take about 10 minutes.

## Flow Structure

```
Welcome Message
    ↓
Initialize GR1000 (Lambda)
    ↓
Play Prompt (from Lambda)
    ↓
Get customer input (Lex) - Language
    ↓
Process (Lambda code-hook)
    ↓
Initialize DM1000 (Lambda)
    ↓
Play Prompt (from Lambda)
    ↓
Get customer input (Lex) - PIN
    ↓
Process (Lambda code-hook)
    ↓
Initialize DM1001 (Lambda)
    ↓
Play Prompt (from Lambda)
    ↓
Get customer input (Lex) - Confirmation
    ↓
Process (Lambda code-hook)
    ↓
Success Message
    ↓
Disconnect
```

## Step-by-Step Instructions

### 1. Create New Flow
1. Go to Amazon Connect → Contact flows
2. Click "Create contact flow"
3. Name it "IVA Dialog Framework - Full Flow"

### 2. Add Welcome Block
1. Drag "Play prompt" block
2. Set text: "Welcome to the I V A Dialog Framework"
3. This is your Entry point

### 3. Add GR1000 Dialog (Language Selection)

**Block 1: Initialize GR1000**
- Drag "Invoke AWS Lambda function"
- Function: `iva-dialog-initializer-pilot`
- Timeout: 8 seconds
- Function input parameters:
  - Key: `DialogModuleId`, Value: `GR1000`

**Block 2: Play GR1000 Prompt**
- Drag "Play prompt"
- Type: "Text to speech"
- Select "Use attribute"
- Type: External
- Attribute: `External.prompt`

**Block 3: Get Language Input (Lex)**
- Drag "Get customer input"
- Select "Amazon Lex"
- Bot: `iva-dialog-pilot`
- Alias: `TestAlias`
- Session attributes:
  - Click "Add a parameter"
  - Type: External
  - Attribute: `External.sessionState.sessionAttributes`
- Intents: Add "Digit"
- Connect "Digit" output to next block

**Block 4: Process Language (Code Hook)**
- Drag "Invoke AWS Lambda function"
- Function: `iva-dialog-code-hook-pilot`
- Timeout: 8 seconds
- Function input parameters:
  - Key: `inputTranscript`, Value: `$.Lex.IntentName` (use attribute)
  - Key: `sessionState`, Value: `$.Lex.SessionAttributes` (use attribute)

### 4. Add DM1000 Dialog (PIN Collection)

**Block 5: Initialize DM1000**
- Drag "Invoke AWS Lambda function"
- Function: `iva-dialog-initializer-pilot`
- Timeout: 8 seconds
- Function input parameters:
  - Key: `DialogModuleId`, Value: `DM1000`

**Block 6: Play DM1000 Prompt**
- Drag "Play prompt"
- Type: "Text to speech"
- Select "Use attribute"
- Type: External
- Attribute: `External.prompt`

**Block 7: Get PIN Input (Lex)**
- Drag "Get customer input"
- Select "Amazon Lex"
- Bot: `iva-dialog-pilot`
- Alias: `TestAlias`
- Session attributes:
  - Type: External
  - Attribute: `External.sessionState.sessionAttributes`
- Intents: Add "Digit"
- Connect "Digit" output to next block

**Block 8: Process PIN (Code Hook)**
- Drag "Invoke AWS Lambda function"
- Function: `iva-dialog-code-hook-pilot`
- Timeout: 8 seconds
- Function input parameters:
  - Key: `inputTranscript`, Value: `$.Lex.IntentName` (use attribute)
  - Key: `sessionState`, Value: `$.Lex.SessionAttributes` (use attribute)

### 5. Add DM1001 Dialog (Confirmation)

**Block 9: Initialize DM1001**
- Drag "Invoke AWS Lambda function"
- Function: `iva-dialog-initializer-pilot`
- Timeout: 8 seconds
- Function input parameters:
  - Key: `DialogModuleId`, Value: `DM1001`

**Block 10: Play DM1001 Prompt**
- Drag "Play prompt"
- Type: "Text to speech"
- Select "Use attribute"
- Type: External
- Attribute: `External.prompt`

**Block 11: Get Confirmation Input (Lex)**
- Drag "Get customer input"
- Select "Amazon Lex"
- Bot: `iva-dialog-pilot`
- Alias: `TestAlias`
- Session attributes:
  - Type: External
  - Attribute: `External.sessionState.sessionAttributes`
- Intents: Add "YesNo"
- Connect "YesNo" output to next block

**Block 12: Process Confirmation (Code Hook)**
- Drag "Invoke AWS Lambda function"
- Function: `iva-dialog-code-hook-pilot`
- Timeout: 8 seconds
- Function input parameters:
  - Key: `inputTranscript`, Value: `$.Lex.IntentName` (use attribute)
  - Key: `sessionState`, Value: `$.Lex.SessionAttributes` (use attribute)

### 6. Add Success and Error Handling

**Block 13: Success Message**
- Drag "Play prompt"
- Set text: "Thank you. Your language selection, PIN, and confirmation have been collected successfully."

**Block 14: Error Handler**
- Drag "Play prompt"
- Set text: "I'm sorry, there was an error processing your request. Please try again later."
- Connect all error outputs from Lambda blocks to this

**Block 15: Disconnect**
- Drag "Disconnect / hang up"
- Connect success and error messages to this

### 7. Connect All Blocks

Connect the blocks in the order shown in the flow structure above. Make sure:
- All Lambda error outputs go to the error handler
- All Lex intent outputs go to the next Lambda code-hook
- Success path flows through all dialogs to the success message

### 8. Save and Publish

1. Click "Save"
2. Click "Publish"
3. Assign to a phone number for testing

## Testing

Call the assigned number. You should hear:
1. "Welcome to the IVA Dialog Framework"
2. "Press 1 for English, or press 2 for Spanish"
3. "Please enter your four digit PIN"
4. "Do you know your PIN?"
5. "Thank you..."

## Troubleshooting

- If prompts don't play: Check that `External.prompt` attribute is set correctly
- If Lex doesn't match: Check that session attributes are configured
- If Lambda fails: Check CloudWatch logs with `./scripts/logs.sh initializer` or `./scripts/logs.sh code-hook`
