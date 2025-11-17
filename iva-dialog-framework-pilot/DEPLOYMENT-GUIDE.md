# IVA Dialog Framework - Streamlined Deployment Guide

This guide provides a step-by-step deployment process incorporating all corrections and best practices.

## Prerequisites

- AWS CLI configured with appropriate credentials
- Go 1.21+ installed
- jq installed for JSON processing
- Bash shell environment

## Architecture Overview

The IVA Dialog Framework consists of:
1. **DynamoDB Tables**: Store dialog configurations, session state, and reusable prompts
2. **Lambda Functions**: Handle dialog initialization and Lex fulfillment
3. **Lex Bot**: Manages conversation flow with context-based intent activation

## Deployment Steps

### Step 1: Deploy Infrastructure

Deploy the CloudFormation stack with DynamoDB tables and IAM roles:

```bash
cd iva-dialog-framework-pilot

aws cloudformation create-stack \
  --stack-name iva-pilot \
  --template-body file://infrastructure/stack-simple.yaml \
  --parameters file://infrastructure/parameters.json \
  --capabilities CAPABILITY_NAMED_IAM \
  --region us-east-1

# Wait for stack creation
aws cloudformation wait stack-create-complete \
  --stack-name iva-pilot \
  --region us-east-1
```

**What this creates:**
- `iva-dialog-config-pilot` - Dialog module configurations
- `iva-dialog-state-pilot` - Session state (with TTL)
- `iva-prompts-pilot` - Reusable prompts
- `iva-dialog-lambda-role-pilot` - IAM role for Lambda functions

### Step 2: Build and Deploy Lambda Functions

Build the Go Lambda functions:

```bash
# Build dialog-initializer
cd lambda/dialog-initializer
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
zip function.zip bootstrap
cd ../..

# Build code-hook
cd lambda/code-hook
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
zip function.zip bootstrap
cd ../..
```

Get the Lambda role ARN:

```bash
LAMBDA_ROLE_ARN=$(aws cloudformation describe-stacks \
  --stack-name iva-pilot \
  --query 'Stacks[0].Outputs[?OutputKey==`LambdaRoleArn`].OutputValue' \
  --output text \
  --region us-east-1)
```

Deploy Lambda functions:

```bash
# Deploy dialog-initializer
aws lambda create-function \
  --function-name iva-dialog-initializer-pilot \
  --runtime provided.al2 \
  --role $LAMBDA_ROLE_ARN \
  --handler bootstrap \
  --zip-file fileb://lambda/dialog-initializer/function.zip \
  --timeout 30 \
  --memory-size 512 \
  --environment Variables="{CONFIG_TABLE=iva-dialog-config-pilot,STATE_TABLE=iva-dialog-state-pilot,PROMPT_TABLE=iva-prompts-pilot}" \
  --region us-east-1

# Deploy code-hook
aws lambda create-function \
  --function-name iva-dialog-code-hook-pilot \
  --runtime provided.al2 \
  --role $LAMBDA_ROLE_ARN \
  --handler bootstrap \
  --zip-file fileb://lambda/code-hook/function.zip \
  --timeout 30 \
  --memory-size 512 \
  --region us-east-1
```

**Key Points:**
- Both functions use Go custom runtime (`provided.al2`)
- Code hook needs access to DynamoDB tables via environment variables
- Timeout set to 30 seconds for Lex compatibility

### Step 3: Create Lex Bot with Contexts

Run the bot creation script:

```bash
bash lex/create-bot.sh
```

**What this does:**
1. Creates bot with simple intent names: `digits`, `yesno`, `help`, `agent`, `mainmenu`
2. Configures input contexts for each intent (critical for dialog flow control)
3. Sets up slots with proper priorities for `digits` and `yesno` intents
4. Creates a versioned bot (not DRAFT) for alias creation
5. Links Lambda code hook to bot alias
6. Saves bot info to `lex/bot-info.json`

**Critical Configuration:**
- **Input Contexts**: Each intent requires a specific context to be active
  - `digits` requires `digit` context
  - `yesno` requires `yesno` context
  - Navigation intents (`help`, `agent`, `mainmenu`) have long-lived contexts
- **Output Contexts**: Lambda must set contexts in responses to control next turn
- **Slot Priorities**: Required for intents with slots to build successfully

### Step 4: Load Sample Data

Load dialog configurations and prompts:

```bash
cd data
bash load-data.sh
cd ..
```

**What this loads:**

**Dialog Modules:**
- `DM1000`: PIN collection (4-digit input)
- `DM1001`: Yes/No confirmation

**Prompts:**
- `HELP_GENERAL`: General help message
- `AGENT_TRANSFER`: Agent transfer message
- `MAIN_MENU`: Main menu navigation
- `ERROR_GENERAL`: Error handling
- `TIMEOUT_GENERAL`: Timeout handling

### Step 5: Verify Deployment

Check all components:

```bash
# Verify CloudFormation stack
aws cloudformation describe-stacks \
  --stack-name iva-pilot \
  --query 'Stacks[0].StackStatus' \
  --region us-east-1

# Verify Lambda functions
aws lambda list-functions \
  --query 'Functions[?contains(FunctionName, `iva-dialog`)].FunctionName' \
  --region us-east-1

# Verify DynamoDB data
aws dynamodb scan \
  --table-name iva-dialog-config-pilot \
  --query 'Items[].{DialogModuleId:DialogModuleId.S,Feature:Feature.S}' \
  --region us-east-1

aws dynamodb scan \
  --table-name iva-prompts-pilot \
  --query 'Count' \
  --region us-east-1

# Verify Lex bot
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
aws lexv2-models list-intents \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --query 'intentSummaries[].intentName' \
  --region us-east-1
```

## Testing

### Quick Test

Run the automated test script:

```bash
./scripts/test-bot.sh
```

### Manual Test

Test individual intents:

```bash
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)

# Test with digit context (won't work without context set)
aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id test-$(date +%s) \
  --text "1234" \
  --region us-east-1
```

### Full Dialog Flow Test

To test a complete dialog flow, you need to:
1. Call the dialog-initializer Lambda to set up contexts
2. Use the returned session attributes and contexts in Lex calls
3. The code hook will manage context transitions

## Key Concepts

### Context-Based Flow Control

The framework uses Lex contexts to control which intents are active:

1. **Input Contexts**: Define when an intent can be triggered
   - Set on intent configuration in Lex
   - Example: `digits` intent requires `digit` context

2. **Output Contexts**: Set by Lambda to activate intents for next turn
   - Returned in Lambda response's `activeContexts` array
   - Example: After initialization, set `digit` context to enable digit collection

3. **Context Lifecycle**:
   ```
   Initializer Lambda → Sets initial context (e.g., "digit")
   User Input → Lex matches "digits" intent (has "digit" input context)
   Code Hook Lambda → Processes input, sets next context
   ```

### Navigation Intents

Navigation intents (`help`, `agent`, `mainmenu`) are always available:
- Long TTL (100 turns, 3600 seconds)
- Set by both initializer and code hook
- Allow users to escape current dialog flow

### Dialog Module Configuration

Dialog modules define:
- **Intents**: Which intents are enabled
- **Prompts**: Inline prompts for this specific dialog
- **Retries**: NoMatch and NoInput retry counts
- **Timeouts**: Speech detection timeouts
- **Constraints**: Validation rules (e.g., digit length)

## Common Issues and Solutions

### Issue: Intent not triggered
**Cause**: Missing or expired input context
**Solution**: Ensure Lambda sets appropriate output context

### Issue: Bot build fails with slot priority error
**Cause**: Slots defined without priorities
**Solution**: Use `update-intent` to set `slot-priorities` after creating slots

### Issue: Lambda not invoked
**Cause**: Bot alias not linked to Lambda
**Solution**: Ensure alias has `codeHookSpecification` with correct Lambda ARN

### Issue: "Parameter validation failed: lambdaArn"
**Cause**: Wrong parameter name (should be `lambdaARN` not `lambdaArn`)
**Solution**: Use all caps `lambdaARN` in bot alias configuration

## Cleanup

To remove all resources:

```bash
./cleanup.sh
```

This will:
1. Delete Lex bot
2. Delete Lambda functions
3. Delete CloudFormation stack (including DynamoDB tables)

## Next Steps

1. **Add More Dialog Modules**: Create additional dialog configurations in DynamoDB
2. **Implement Dialog Flow Logic**: Enhance code hook to manage multi-step dialogs
3. **Add Validation**: Implement constraint validation in code hook
4. **Integrate with Amazon Connect**: Connect the Lex bot to Amazon Connect contact flows
5. **Add Monitoring**: Set up CloudWatch dashboards and alarms

## Architecture Diagram

```
┌─────────────────┐
│ Amazon Connect  │
│  Contact Flow   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│Dialog Initializer│ ← Reads config from DynamoDB
│     Lambda      │ → Sets initial contexts
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   Lex Bot V2    │
│  (with contexts)│
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   Code Hook     │ ← Processes user input
│     Lambda      │ → Sets next contexts
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│    DynamoDB     │
│ Config/State/   │
│    Prompts      │
└─────────────────┘
```

## File Structure

```
iva-dialog-framework-pilot/
├── infrastructure/
│   ├── stack-simple.yaml      # CloudFormation template
│   └── parameters.json         # Stack parameters
├── lambda/
│   ├── code-hook/
│   │   └── main.go            # Lex fulfillment handler (with contexts)
│   └── dialog-initializer/
│       └── main.go            # Dialog initialization (sets contexts)
├── lex/
│   ├── create-bot.sh          # Bot creation script (with contexts)
│   ├── update-contexts.sh     # Context update script
│   └── bot-info.json          # Bot configuration (generated)
├── data/
│   ├── dialog-configs/        # Sample dialog modules
│   ├── prompts/               # Sample prompts
│   ├── load-data.sh           # Load all sample data
│   └── load-prompts.sh        # Load prompts
└── scripts/
    ├── test-bot.sh            # Test script
    └── logs.sh                # View Lambda logs
```
