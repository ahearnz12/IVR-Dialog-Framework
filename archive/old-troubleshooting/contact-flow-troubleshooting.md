# AWS Connect Contact Flow Import Troubleshooting

## Issue: "Failed to import flow"

This error typically occurs due to AWS Connect's strict JSON schema validation. Let's diagnose and fix it.

## Step 1: Get Your Connect's Expected Format

The best way to understand the exact format Connect expects is to export an existing flow:

### Export a Sample Flow

1. **Go to AWS Connect Console** → Your Instance
2. **Navigate to:** Routing → Contact flows
3. **Select any existing flow** (or create a simple new one with just 2 blocks)
4. **Click the dropdown** next to "Save" → Select **"Export flow (beta)"**
5. **Save the JSON file** and examine its structure

This will show you:
- Exact UUID format required
- Required metadata fields
- Proper action parameter structures
- Your specific Connect version's schema

### Compare with Our Flow

Compare the exported flow structure with `iva-call-start-minimal.json` to identify differences.

## Step 2: Try the Minimal Flow

I've created `iva-call-start-minimal.json` with just the essential blocks:

```
Set Attributes → Invoke Lambda → Message → Disconnect
```

**Before importing:**

Replace `ACCOUNT_ID` with your AWS account ID:
```json
"LambdaFunctionARN": "arn:aws:lambda:us-east-1:ACCOUNT_ID:function:iva-dialog-initializer"
```

**Import steps:**
1. Open Connect console → Contact flows
2. Create contact flow (Type: Contact flow)
3. Click dropdown next to "Save" → "Import flow (beta)"
4. Select `iva-call-start-minimal.json`
5. Click Import

**If this fails too**, the issue is likely:
- Connect version compatibility
- Region-specific schema differences
- Missing prerequisites (Lambda not associated)

## Step 3: Common Issues & Solutions

### Issue A: Lambda Function Not Found

**Symptom:** Import fails when Lambda ARN is present

**Solution:**
1. First **associate Lambda with Connect**:
   - Connect console → Contact flows
   - Scroll to "AWS Lambda" section
   - Click "+ Add Lambda Function"
   - Select `iva-dialog-initializer`
   - Click "Add Lambda Function"

2. Then try importing again

### Issue B: Invalid JSON Format

**Symptom:** "Invalid JSON" or "Parse error"

**Solution:** Validate JSON syntax
```bash
cd /Users/alexanderhearnz/codebase/VOIC-19615

# Use Python to validate
python3 -m json.tool iva-call-start-minimal.json > validated.json

# Or use jq
jq '.' iva-call-start-minimal.json > validated.json
```

### Issue C: Unsupported Action Types

**Symptom:** Import fails silently or with "unsupported action"

**Solution:** Check Connect supports these action types:
- `UpdateContactAttributes` ✓ (standard)
- `InvokeLambdaFunction` ✓ (requires Lambda association)
- `MessageParticipant` ✓ (standard)
- `DisconnectParticipant` ✓ (standard)

### Issue D: Wrong Flow Type

**Symptom:** Import button grayed out or wrong format error

**Solution:** Ensure you're creating the right flow type:
1. Click "Create contact flow" (not "Create customer queue flow")
2. Select **"Contact flow"** type specifically

## Step 4: Manual Build Alternative

If import continues to fail, build manually using the visual designer:

### Block-by-Block Build

**Block 1: Set contact attributes**
```
Type: Set contact attributes
Attributes to set:
  - Key: dialogId, Value: DM1000
  - Key: botId, Value: LUXX6ZDDDO
  - Key: botAliasId, Value: TSTALIASID
  - Key: localeId, Value: en_US
```

**Block 2: Invoke AWS Lambda function**
```
Type: Invoke AWS Lambda function
Function ARN: Select "iva-dialog-initializer" from dropdown
Timeout: 8 seconds
```

**Block 3: Check contact attributes**
```
Type: Check contact attributes
Attribute to check: External.success
Conditions:
  - Equals: true → Success path
  - No match → Error path
```

**Block 4: Play prompt**
```
Type: Play prompt
Text to speech: "Please enter your four digit PIN"
```

**Block 5: Get customer input**
```
Type: Get customer input
Amazon Lex:
  - Select bot: iva-dialog-bot
  - Select alias: TSTALIASID
Session attributes:
  - dialogId → $.Attributes.dialogId
```

**Block 6: Check contact attributes (Intent check)**
```
Type: Check contact attributes
Attribute to check: Lex.IntentName
Conditions:
  - Equals: Digits → Validation path
  - Equals: Agent → Transfer path
  - Equals: Help → Help path
  - No match → Loop back to Block 5
```

**Block 7: Check validation result**
```
Type: Check contact attributes
Attribute to check: Attributes.validationResult
Conditions:
  - Equals: valid → Success
  - No match → Error, loop to Block 5
```

**Block 8: Transfer to queue** (for Agent intent)
```
Type: Transfer to queue
Select queue: BasicQueue (or your agent queue)
```

**Block 9: Disconnect**
```
Type: Disconnect
```

### Connect Blocks

```
┌─────────────┐
│ Set contact │
│ attributes  │
│  dialogId   │
└──────┬──────┘
       │
       ▼
┌─────────────┐    Error
│   Invoke    ├────────────┐
│   Lambda    │            │
│ initializer │            │
└──────┬──────┘            │
       │ Success           │
       ▼                   ▼
┌─────────────┐      ┌──────────┐
│ Play prompt │      │ Transfer │
│  "Enter PIN"│      │ to agent │
└──────┬──────┘      └─────┬────┘
       │                   │
       ▼                   │
┌─────────────┐            │
│ Get input - │            │
│  Lex bot    │◄───────┐   │
└──────┬──────┘        │   │
       │               │   │
       ▼               │   │
┌─────────────┐        │   │
│ Check intent│        │   │
│   Digits?   │        │   │
│   Agent?    ├────────┤   │
│   Help?     │   Loop │   │
└──────┬──────┘        │   │
       │               │   │
       ▼               │   │
┌─────────────┐        │   │
│  Validation │        │   │
│   Check     ├────────┘   │
└──────┬──────┘  Invalid   │
       │ Valid              │
       ▼                    │
┌─────────────┐             │
│ Disconnect  │◄────────────┘
└─────────────┘
```

## Step 5: Check Prerequisites

Ensure all resources exist before importing:

### 1. Lambda Function
```bash
aws lambda get-function \
  --function-name iva-dialog-initializer \
  --region us-east-1
```

**Expected:** Function details returned
**If fails:** Deploy Lambda first

### 2. Lex Bot
```bash
aws lexv2-models describe-bot \
  --bot-id LUXX6ZDDDO \
  --region us-east-1
```

**Expected:** Bot details with status "Available"
**If fails:** Deploy Lex bot first or check bot ID

### 3. Lex Bot Alias
```bash
aws lexv2-models describe-bot-alias \
  --bot-id LUXX6ZDDDO \
  --bot-alias-id TSTALIASID \
  --region us-east-1
```

**Expected:** Alias details
**If fails:** Create bot alias or check alias ID

### 4. Lambda Permission for Connect
```bash
aws lambda get-policy \
  --function-name iva-dialog-initializer \
  --region us-east-1
```

**Expected:** Policy showing connect.amazonaws.com principal
**If missing:** Add permission:
```bash
aws lambda add-permission \
  --function-name iva-dialog-initializer \
  --statement-id AllowConnectInvoke \
  --action lambda:InvokeFunction \
  --principal connect.amazonaws.com \
  --source-arn "arn:aws:connect:us-east-1:YOUR_ACCOUNT:instance/YOUR_INSTANCE_ID" \
  --region us-east-1
```

## Step 6: Alternative - Use Terraform

If manual import keeps failing, consider using Terraform to deploy the contact flow:

```hcl
resource "aws_connect_contact_flow" "iva_call_start" {
  instance_id = var.connect_instance_id
  name        = "iva-call-start"
  description = "IVA Dialog Framework entry point"
  type        = "CONTACT_FLOW"

  content = file("${path.module}/iva-call-start-contact-flow.json")
}
```

## Step 7: Enable Detailed Logging

To see more specific error messages:

1. **Enable CloudWatch Logs** for Connect:
   - Connect console → Logging and reporting
   - Enable "Contact flow logs"
   - Select or create log group: `/aws/connect/YOUR_INSTANCE_ID`

2. **Try importing again**

3. **Check CloudWatch Logs**:
```bash
aws logs tail /aws/connect/YOUR_INSTANCE_ID --follow
```

## Next Steps

Please try in this order:

1. ✅ **Export an existing flow** from your Connect instance to see the exact format
2. ✅ **Associate Lambda function** with Connect (if not already done)
3. ✅ **Try importing `iva-call-start-minimal.json`** (after replacing ACCOUNT_ID)
4. ✅ **If still fails, build manually** using the visual designer
5. ✅ **Share the exported flow format** so I can match it exactly

## What I Need to Help Further

If the minimal flow still fails, please provide:

1. **Exported flow JSON** from your Connect instance (any simple flow)
2. **Exact error message** (screenshot if possible)
3. **Connect instance region** (us-east-1, us-west-2, etc.)
4. **Lambda association status**: Is `iva-dialog-initializer` already added to Connect?
5. **Connect version**: Check in console under "Instance details"

With this info, I can create a flow that matches your Connect instance's exact requirements.
