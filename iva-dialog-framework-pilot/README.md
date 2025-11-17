# IVA Dialog Framework - Pilot Implementation

A serverless, context-driven framework for building Interactive Voice Response (IVR) dialog modules using Amazon Lex V2, Lambda, and DynamoDB.

## Key Features

- **Context-Based Flow Control**: Uses Lex contexts to manage conversation state and intent activation
- **Reusable Dialog Modules**: Configure dialog flows in DynamoDB without code changes
- **Simple Intent Names**: Clean, lowercase intent names (digits, yesno, help, agent, mainmenu)
- **Navigation Intents**: Always-available help, agent transfer, and main menu options
- **Centralized Prompts**: Reusable prompts stored in DynamoDB
- **Go Lambda Functions**: High-performance, compiled Lambda handlers
- **Amazon Connect Integration**: Ready-to-import contact flows for production use

## Prerequisites

- AWS CLI configured with credentials
- Go 1.21+ installed
- jq (JSON processor)
- Bash shell (macOS/Linux)
- AWS account with permissions for:
  - CloudFormation
  - Lambda
  - DynamoDB
  - Lex V2
  - IAM

## Quick Start

### One-Command Deployment

```bash
./deploy-all.sh
```

This single script will:
1. ✅ Deploy CloudFormation stack (DynamoDB tables, IAM roles)
2. ✅ Build Go Lambda functions
3. ✅ Deploy Lambda functions to AWS
4. ✅ Create Lex bot with context-enabled intents
5. ✅ Load sample dialog modules and prompts

**Deployment time**: ~5-7 minutes

### Test Your Deployment

```bash
./scripts/test-bot.sh
```

### View Logs

```bash
./scripts/logs.sh code-hook
./scripts/logs.sh initializer
```

### Clean Up

```bash
./cleanup.sh
```

## Amazon Connect Integration

Ready-to-use contact flows are available in the `connect/` folder:

```bash
# Import contact flow to Amazon Connect
# See connect/CONNECT-SETUP.md for detailed instructions

# Two flows available:
# 1. contact-flow-pin-collection.json - Simple PIN collection
# 2. contact-flow-full-dialog.json - Full multi-dialog flow
```

**Quick Setup:**
1. Add Lex bot to Connect instance
2. Add Lambda functions to Connect instance  
3. Import contact flow
4. Assign phone number
5. Test!

See **[connect/CONNECT-SETUP.md](connect/CONNECT-SETUP.md)** for complete setup guide.

## Architecture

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
│  (with contexts)│ ← Input contexts control intent activation
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   Code Hook     │ ← Processes user input
│     Lambda      │ → Sets output contexts for next turn
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│    DynamoDB     │
│ • Config Table  │ ← Dialog module configurations
│ • State Table   │ ← Session state (with TTL)
│ • Prompts Table │ ← Reusable prompts
└─────────────────┘
```

## How Context-Based Flow Works

### The Problem
Without contexts, all intents are always active, leading to:
- Unintended intent matches
- No control over conversation flow
- Difficulty managing multi-step dialogs

### The Solution
Use Lex contexts to control which intents are active at each turn:

1. **Input Contexts** (on intents): Define when an intent can be triggered
   ```
   digits intent → requires "digit" context
   yesno intent → requires "yesno" context
   ```

2. **Output Contexts** (from Lambda): Activate intents for the next turn
   ```
   Lambda response → sets "digit" context → enables digits intent
   ```

3. **Flow Example**:
   ```
   Initializer → Sets "digit" context
   User: "1234" → Matches "digits" intent (has "digit" input context)
   Code Hook → Processes PIN, sets "yesno" context
   User: "yes" → Matches "yesno" intent (has "yesno" input context)
   Code Hook → Completes dialog
   ```

### Navigation Intents
Help, agent, and mainmenu intents are always available:
- Long TTL (100 turns, 3600 seconds)
- Set by both initializer and code hook
- Allow users to escape current flow

## Components

### 1. DynamoDB Tables

**iva-dialog-config-pilot**
- Stores dialog module configurations
- Key: DialogModuleId
- Contains: Intents, Prompts, Retries, Timeouts, Constraints

**iva-dialog-state-pilot**
- Stores session state
- Key: ContactId
- TTL enabled for automatic cleanup

**iva-prompts-pilot**
- Stores reusable prompts
- Key: PromptId
- Contains: PromptText, PromptType, Language, Version

### 2. Lambda Functions

**iva-dialog-initializer-pilot**
- Initializes dialog sessions
- Reads dialog config from DynamoDB
- Sets initial contexts based on enabled intents
- Returns session attributes and contexts

**iva-dialog-code-hook-pilot**
- Handles Lex fulfillment
- Processes user input
- Validates data
- Sets output contexts for next turn
- Manages navigation intents

### 3. Lex Bot

**Intents**:
- `digits` - Collects numeric input (with DigitData slot)
- `yesno` - Collects yes/no responses (with YesNoData slot)
- `help` - Provides help information
- `agent` - Transfers to human agent
- `mainmenu` - Returns to main menu

**Key Configuration**:
- All intents have input contexts
- Slots have priorities set
- Code hook enabled for all intents
- Bot uses versioned alias (not DRAFT)

## Sample Data

### Dialog Modules

**DM1000 - PIN Collection**
- Collects 4-digit PIN
- Validates digit length
- Includes retry logic

**DM1001 - Yes/No Confirmation**
- Asks yes/no question
- Handles confirmation responses

### Prompts

- `HELP_GENERAL` - General help message
- `AGENT_TRANSFER` - Agent transfer message
- `MAIN_MENU` - Main menu navigation
- `ERROR_GENERAL` - Error handling
- `TIMEOUT_GENERAL` - Timeout handling

## Detailed Documentation

- **[DEPLOYMENT-GUIDE.md](DEPLOYMENT-GUIDE.md)** - Step-by-step deployment with explanations
- **[ARCHITECTURE.md](ARCHITECTURE.md)** - Detailed architecture documentation
- **[QUICKSTART.md](QUICKSTART.md)** - Quick reference guide

## Common Issues

### Issue: Intent not triggered
**Cause**: Missing or expired input context  
**Solution**: Ensure Lambda sets appropriate output context in response

### Issue: Bot build fails with slot priority error
**Cause**: Slots defined without priorities  
**Solution**: Script now automatically sets slot priorities after slot creation

### Issue: Lambda not invoked
**Cause**: Bot alias not linked to Lambda  
**Solution**: Ensure alias has codeHookSpecification with correct Lambda ARN

### Issue: "Parameter validation failed: lambdaArn"
**Cause**: Wrong parameter name  
**Solution**: Use `lambdaARN` (all caps) not `lambdaArn`

## Development

### Build Lambda Functions

```bash
# Build both functions
cd lambda/dialog-initializer
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
zip function.zip bootstrap

cd ../code-hook
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
zip function.zip bootstrap
```

### Update Lambda Code

```bash
# Update code-hook
aws lambda update-function-code \
  --function-name iva-dialog-code-hook-pilot \
  --zip-file fileb://lambda/code-hook/function.zip \
  --region us-east-1

# Update initializer
aws lambda update-function-code \
  --function-name iva-dialog-initializer-pilot \
  --zip-file fileb://lambda/dialog-initializer/function.zip \
  --region us-east-1
```

### Update Lex Bot

After making changes to intents or contexts:

```bash
# Rebuild bot
aws lexv2-models build-bot-locale \
  --bot-id <BOT_ID> \
  --bot-version DRAFT \
  --locale-id en_US \
  --region us-east-1

# Create new version
aws lexv2-models create-bot-version \
  --bot-id <BOT_ID> \
  --bot-version-locale-specification '{"en_US":{"sourceBotVersion":"DRAFT"}}' \
  --region us-east-1

# Update alias to new version
aws lexv2-models update-bot-alias \
  --bot-id <BOT_ID> \
  --bot-alias-id <ALIAS_ID> \
  --bot-alias-name TestAlias \
  --bot-version <NEW_VERSION> \
  --region us-east-1
```

## Project Structure

```
iva-dialog-framework-pilot/
├── deploy-all.sh              # One-command deployment
├── cleanup.sh                 # Remove all resources
├── DEPLOYMENT-GUIDE.md        # Detailed deployment guide
├── README.md                  # This file
│
├── infrastructure/
│   ├── stack-simple.yaml      # CloudFormation template
│   └── parameters.json        # Stack parameters
│
├── lambda/
│   ├── code-hook/
│   │   └── main.go           # Lex fulfillment (with context support)
│   └── dialog-initializer/
│       └── main.go           # Dialog initialization (sets contexts)
│
├── lex/
│   ├── create-bot.sh         # Bot creation (with contexts)
│   ├── update-contexts.sh    # Update intent contexts
│   └── bot-info.json         # Bot configuration (generated)
│
├── data/
│   ├── dialog-configs/       # Sample dialog modules
│   │   ├── DM1000-pin.json
│   │   └── DM1001-yesno.json
│   ├── prompts/              # Sample prompts
│   │   ├── common-prompts.json
│   │   ├── agent-transfer.json
│   │   ├── main-menu.json
│   │   ├── error-general.json
│   │   └── timeout.json
│   ├── load-data.sh          # Load all sample data
│   └── load-prompts.sh       # Load prompts
│
└── scripts/
    ├── test-bot.sh           # Test Lex bot
    └── logs.sh               # View Lambda logs
```

## Next Steps

1. **Add More Dialog Modules**: Create additional configurations in DynamoDB
2. **Implement Validation**: Add constraint validation in code hook
3. **Multi-Step Dialogs**: Enhance code hook to manage complex flows
4. **Connect to Amazon Connect**: Integrate with contact flows
5. **Add Monitoring**: Set up CloudWatch dashboards and alarms
6. **Error Handling**: Implement comprehensive error handling and retries

## Contributing

This is a pilot implementation. Feedback and improvements are welcome!

## License

This project is provided as-is for demonstration purposes.
