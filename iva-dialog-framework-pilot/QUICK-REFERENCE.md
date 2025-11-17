# IVA Dialog Framework - Quick Reference

## One-Line Commands

```bash
# Deploy everything
./deploy-all.sh

# Test the bot
./scripts/test-bot.sh

# View logs
./scripts/logs.sh code-hook
./scripts/logs.sh initializer

# Clean up
./cleanup.sh
```

## Key Concepts

### Context Flow
```
Initializer → Sets "digit" context
User Input → Lex matches "digits" intent (requires "digit" context)
Code Hook → Processes input, sets next context
```

### Intent Names
- `digits` - Numeric input
- `yesno` - Yes/no responses
- `help` - Help information
- `agent` - Agent transfer
- `mainmenu` - Main menu

### Context Mapping
| Intent | Input Context | Purpose |
|--------|--------------|---------|
| digits | digit | Collect numeric input |
| yesno | yesno | Collect yes/no |
| help | help | Always available |
| agent | agent | Always available |
| mainmenu | mainmenu | Always available |

## AWS Resources

### DynamoDB Tables
- `iva-dialog-config-pilot` - Dialog configurations
- `iva-dialog-state-pilot` - Session state
- `iva-prompts-pilot` - Reusable prompts

### Lambda Functions
- `iva-dialog-initializer-pilot` - Initialize dialogs
- `iva-dialog-code-hook-pilot` - Handle fulfillment

### Lex Bot
- Bot ID: In `lex/bot-info.json`
- Alias ID: In `lex/bot-info.json`
- Region: us-east-1

## Common Tasks

### Update Lambda Code
```bash
cd lambda/code-hook
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
zip function.zip bootstrap
aws lambda update-function-code \
  --function-name iva-dialog-code-hook-pilot \
  --zip-file fileb://function.zip \
  --region us-east-1
```

### Test Specific Intent
```bash
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)

aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id test-$(date +%s) \
  --text "YOUR_TEXT" \
  --region us-east-1
```

### View DynamoDB Data
```bash
# Dialog configs
aws dynamodb scan \
  --table-name iva-dialog-config-pilot \
  --region us-east-1

# Prompts
aws dynamodb scan \
  --table-name iva-prompts-pilot \
  --region us-east-1

# Session state
aws dynamodb scan \
  --table-name iva-dialog-state-pilot \
  --region us-east-1
```

### Add New Dialog Module
```bash
# Create JSON file in data/dialog-configs/
# Then load it:
aws dynamodb put-item \
  --table-name iva-dialog-config-pilot \
  --item file://data/dialog-configs/YOUR_MODULE.json \
  --region us-east-1
```

### Add New Prompt
```bash
# Create JSON file in data/prompts/
# Then load it:
aws dynamodb put-item \
  --table-name iva-prompts-pilot \
  --item file://data/prompts/YOUR_PROMPT.json \
  --region us-east-1
```

## Troubleshooting

### Intent Not Triggering
```bash
# Check if context is set
aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id test-$(date +%s) \
  --text "YOUR_TEXT" \
  --region us-east-1 | jq '.sessionState.activeContexts'
```

### Lambda Not Invoked
```bash
# Check Lambda logs
./scripts/logs.sh code-hook

# Verify Lambda is linked to bot alias
aws lexv2-models describe-bot-alias \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --region us-east-1 | jq '.botAliasLocaleSettings'
```

### Bot Build Failed
```bash
# Check bot locale status
aws lexv2-models describe-bot-locale \
  --bot-id $BOT_ID \
  --bot-version DRAFT \
  --locale-id en_US \
  --region us-east-1 | jq '{status: .botLocaleStatus, failures: .failureReasons}'
```

## File Locations

| File | Purpose |
|------|---------|
| `lex/bot-info.json` | Bot ID, Alias ID, Version |
| `lambda/code-hook/main.go` | Fulfillment logic |
| `lambda/dialog-initializer/main.go` | Initialization logic |
| `data/dialog-configs/*.json` | Dialog module configs |
| `data/prompts/*.json` | Prompt definitions |

## Environment Variables

### Lambda Functions
```bash
# dialog-initializer
CONFIG_TABLE=iva-dialog-config-pilot
STATE_TABLE=iva-dialog-state-pilot
PROMPT_TABLE=iva-prompts-pilot

# code-hook
# (No environment variables needed)
```

## Important Notes

1. **Always use contexts**: Without contexts, intents are always active
2. **Navigation intents**: help, agent, mainmenu have long TTL (100 turns)
3. **Slot priorities**: Required for intents with slots
4. **Bot versions**: Use versioned aliases, not DRAFT
5. **Lambda ARN**: Use `lambdaARN` (all caps) in bot alias config

## Quick Checks

```bash
# Is everything deployed?
aws cloudformation describe-stacks --stack-name iva-pilot --region us-east-1
aws lambda list-functions --query 'Functions[?contains(FunctionName, `iva-dialog`)]' --region us-east-1
aws dynamodb list-tables --query 'TableNames[?contains(@, `iva`)]' --region us-east-1

# How many dialog modules?
aws dynamodb scan --table-name iva-dialog-config-pilot --query 'Count' --region us-east-1

# How many prompts?
aws dynamodb scan --table-name iva-prompts-pilot --query 'Count' --region us-east-1

# What intents exist?
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region us-east-1 --query 'intentSummaries[].intentName'
```
