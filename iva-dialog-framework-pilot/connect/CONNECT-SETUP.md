# Amazon Connect Setup Guide

This guide walks you through setting up Amazon Connect to use the IVA Dialog Framework.

## Prerequisites

- ✅ IVA Dialog Framework deployed (CloudFormation, Lambdas, Lex bot)
- ✅ Amazon Connect instance created
- ✅ AWS account with permissions to configure Connect

## Architecture

```
Customer Call
    ↓
Amazon Connect Contact Flow
    ↓
1. Invoke dialog-initializer Lambda
    ↓ (returns session attributes & contexts)
2. Get Customer Input (Lex Bot)
    ↓ (Lex invokes code-hook Lambda)
3. Process Response
    ↓
4. Continue or End Call
```

## Step 1: Create Amazon Connect Instance

If you don't have a Connect instance:

1. Go to Amazon Connect console
2. Click "Create instance"
3. Choose identity management (Amazon Connect or SAML)
4. Provide instance alias (e.g., "iva-dialog-pilot")
5. Create administrator
6. Configure telephony (enable inbound/outbound)
7. Review and create

## Step 2: Add Lex Bot to Connect

1. Open your Connect instance
2. Go to **Contact flows** in left navigation
3. Scroll to **Amazon Lex** section
4. Click **Add Lex bot**
5. Select:
   - **Region**: us-east-1
   - **Bot**: iva-dialog-pilot
   - **Alias**: TestAlias
6. Click **Add Lex bot**

## Step 3: Add Lambda Functions to Connect

1. In Connect instance settings, go to **Contact flows**
2. Scroll to **AWS Lambda** section
3. Click **Add Lambda function**
4. Add both functions:
   - `iva-dialog-initializer-pilot`
   - `iva-dialog-code-hook-pilot` (optional, used by Lex)
5. Click **Add Lambda function**

## Step 4: Import Contact Flow

### Option A: Import via Console (Recommended)

1. Go to **Routing** → **Contact flows** in Connect
2. Click **Create contact flow**
3. Click the dropdown arrow next to **Save**
4. Select **Import flow (beta)**
5. Choose one of the flow files:
   - `contact-flow-pin-collection.json` - Simple PIN collection
   - `contact-flow-full-dialog.json` - Full flow with confirmation
6. Click **Import**
7. Review the flow in the visual editor
8. Update Lambda ARNs if needed (replace account ID)
9. Click **Save** then **Publish**

### Option B: Create Manually

Follow the flow diagram below to create the contact flow manually.

## Contact Flow: PIN Collection (Simple)

```
Start
  ↓
Set Contact Attributes
  - ContactId: $.ContactId
  - DialogModuleId: DM1000
  ↓
Play Welcome Message
  "Welcome to the IVA Dialog Framework pilot"
  ↓
Invoke Lambda: dialog-initializer
  Input: {ContactId, DialogModuleId}
  Output: {sessionAttributes, activeContexts}
  ↓
Check Lambda Success
  ↓ (Success)
Set Lex Attributes
  - SessionAttributes: $.External.sessionAttributes
  - ActiveContexts: $.External.activeContexts
  ↓
Get Customer Input (Lex)
  Bot: iva-dialog-pilot
  Alias: TestAlias
  Region: us-east-1
  Version: V2
  Locale: en_US
  ↓
Check Intent
  ↓ (digits)
Play Success
  "Thank you, I have received your PIN"
  ↓
Disconnect
```

## Contact Flow: Full Dialog (Advanced)

```
Start
  ↓
Initialize Contact
  ↓
Play Welcome
  ↓
Initialize PIN Dialog (DM1000)
  ↓
Collect PIN via Lex
  ↓
Check Intent:
  - digits → Continue
  - help → Provide help, loop back
  - agent → Transfer to agent
  ↓
Initialize Confirmation Dialog (DM1001)
  ↓
Ask "Do you know your PIN?"
  ↓
Check Response:
  - yes → Play success
  - no → Provide support info
  ↓
Disconnect
```

## Step 5: Assign Phone Number

1. Go to **Routing** → **Phone numbers**
2. Click **Claim a number** (or use existing)
3. Select a phone number
4. In **Contact flow / IVR**, select your imported flow
5. Click **Save**

## Step 6: Test the Flow

### Test via Connect Test Chat

1. In the contact flow editor, click **Test**
2. Click **Start test chat**
3. Follow the prompts:
   - System: "Welcome to the IVA Dialog Framework pilot"
   - You: "1234"
   - System: "Thank you, I have received your PIN"

### Test via Phone

1. Call the phone number you assigned
2. Follow the voice prompts
3. Say or enter your 4-digit PIN
4. Verify the flow completes successfully

## Configuration Details

### Lambda Function ARNs

Update these in the contact flow JSON before importing:

```json
"LambdaFunctionARN": "arn:aws:lambda:us-east-1:YOUR_ACCOUNT_ID:function:iva-dialog-initializer-pilot"
```

Replace `YOUR_ACCOUNT_ID` with your AWS account ID (951687229029 in the provided files).

### Lex Bot Configuration

```json
{
  "BotName": "iva-dialog-pilot",
  "BotAlias": "TestAlias",
  "BotRegion": "us-east-1",
  "LexVersion": "V2",
  "LexV2BotLocaleId": "en_US"
}
```

### Session Attributes Flow

1. **dialog-initializer** returns:
   ```json
   {
     "sessionAttributes": {
       "DialogModuleId": "DM1000",
       "Prompts": {...},
       "Intents": {...}
     },
     "activeContexts": [
       {"name": "digit", "timeToLive": {...}},
       {"name": "help", "timeToLive": {...}}
     ]
   }
   ```

2. **Connect** passes to Lex:
   - Session attributes
   - Active contexts (enables correct intents)

3. **Lex** invokes code-hook Lambda:
   - Processes user input
   - Returns updated session attributes
   - Sets new contexts for next turn

4. **Connect** receives Lex response:
   - Intent name
   - Updated session attributes
   - Can route based on intent

## Troubleshooting

### Issue: "Bot not found"
**Solution**: Ensure Lex bot is added to Connect instance (Step 2)

### Issue: "Lambda function not found"
**Solution**: Ensure Lambda is added to Connect instance (Step 3)

### Issue: "No response from Lex"
**Solution**: 
- Check Lex bot is published and has TestAlias
- Verify bot version in alias
- Check Lambda code hook is configured

### Issue: "Intent not matched"
**Solution**:
- Verify contexts are being set by initializer
- Check Lex bot has input contexts configured
- Test Lex bot directly first

### Issue: "Lambda timeout"
**Solution**:
- Increase timeout in contact flow (default 8s)
- Check Lambda execution time in CloudWatch
- Optimize Lambda code if needed

## Monitoring

### CloudWatch Logs

Monitor these log groups:
- `/aws/lambda/iva-dialog-initializer-pilot`
- `/aws/lambda/iva-dialog-code-hook-pilot`
- `/aws/connect/YOUR_INSTANCE_ALIAS`

### Connect Metrics

Track in Connect dashboard:
- Contact flow success rate
- Average handle time
- Lex bot success rate
- Lambda invocation errors

### Test Commands

```bash
# View initializer logs
aws logs tail /aws/lambda/iva-dialog-initializer-pilot --follow --region us-east-1

# View code-hook logs
aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --follow --region us-east-1

# View Connect logs (replace instance ID)
aws logs tail /aws/connect/YOUR_INSTANCE_ID --follow --region us-east-1
```

## Advanced Configuration

### Adding More Dialog Modules

1. Create dialog config in DynamoDB
2. Update contact flow to invoke initializer with new DialogModuleId
3. Add routing logic based on intent responses

### Error Handling

Add error handling blocks for:
- Lambda invocation failures
- Lex timeout
- No match conditions
- Network errors

### Multi-Language Support

1. Create additional Lex bot locales
2. Detect customer language in contact flow
3. Set `LexV2BotLocaleId` dynamically
4. Load language-specific prompts from DynamoDB

## Next Steps

1. ✅ Import contact flow
2. ✅ Test with Connect test chat
3. ✅ Test with phone call
4. ✅ Monitor logs and metrics
5. ✅ Add error handling
6. ✅ Create additional dialog modules
7. ✅ Integrate with your application

## Resources

- [Amazon Connect Documentation](https://docs.aws.amazon.com/connect/)
- [Lex V2 Integration](https://docs.aws.amazon.com/connect/latest/adminguide/amazon-lex.html)
- [Lambda Integration](https://docs.aws.amazon.com/connect/latest/adminguide/connect-lambda-functions.html)
- [Contact Flow Best Practices](https://docs.aws.amazon.com/connect/latest/adminguide/best-practices.html)
