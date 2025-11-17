# Quick Start Guide

## Prerequisites

Before you begin, ensure you have:

- ✅ AWS CLI installed and configured (`aws configure`)
- ✅ Go 1.21+ installed (`go version`)
- ✅ jq installed (`brew install jq` on macOS)
- ✅ AWS account with appropriate permissions
- ✅ Internet connection for initial deployment

## One-Command Deployment

```bash
cd iva-dialog-framework-pilot
./deploy.sh
```

**Time: ~10-15 minutes**

This single command will:
1. Create CloudFormation stack (DynamoDB, Lambda, IAM)
2. Build Go Lambda functions
3. Deploy Lambda code to AWS
4. Create Lex bot with 6 intents
5. Load sample data (2 Dialog Module configs)

## Test Your Bot

After deployment completes:

```bash
# Run automated tests
./scripts/test-bot.sh

# Or test manually
aws lexv2-runtime recognize-text \
  --bot-id YOUR_BOT_ID \
  --bot-alias-id YOUR_ALIAS_ID \
  --locale-id en_US \
  --session-id test-123 \
  --text "1234"
```

## View Logs

```bash
# View code-hook logs
./scripts/logs.sh code-hook

# View dialog-initializer logs
./scripts/logs.sh initializer
```

## Clean Up

When you're done testing:

```bash
./cleanup.sh
```

This will delete all AWS resources created by the pilot.

## What Gets Created

### AWS Resources

- **CloudFormation Stack**: `iva-pilot`
- **Lambda Functions**:
  - `iva-dialog-initializer-pilot` (Go)
  - `iva-dialog-code-hook-pilot` (Go)
- **DynamoDB Tables**:
  - `iva-dialog-config-pilot` (Dialog Module configs)
  - `iva-dialog-state-pilot` (Session state)
  - `iva-prompts-pilot` (TTS prompts)
- **Lex Bot**: `iva-dialog-pilot`
  - DigitIntent (collect numbers)
  - YesNoIntent (yes/no questions)
  - HelpIntent (help requests)
  - RepIntent (agent transfer)
  - MainMenuIntent (main menu navigation)
  - RepeatIntent (repeat last message)

### Sample Data

- **DM1000**: PIN collection (4 digits)
- **DM1001**: Yes/No confirmation

## Troubleshooting

### "AWS CLI not found"
```bash
# Install AWS CLI
brew install awscli  # macOS
# or visit: https://aws.amazon.com/cli/
```

### "Go not found"
```bash
# Install Go
brew install go  # macOS
# or visit: https://go.dev/dl/
```

### "jq not found"
```bash
# Install jq
brew install jq  # macOS
```

### "AWS credentials not configured"
```bash
aws configure
# Enter your AWS Access Key ID, Secret Access Key, and region
```

### Lambda deployment fails
```bash
# Rebuild and redeploy
cd lambda/dialog-initializer
make clean
make build
make deploy

cd ../code-hook
make clean
make build
make deploy
```

### Lex bot creation fails
```bash
# Delete bot-info.json and try again
rm lex/bot-info.json
cd lex
./create-bot.sh
```

### View detailed logs
```bash
# CloudFormation events
aws cloudformation describe-stack-events --stack-name iva-pilot

# Lambda logs
aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --follow

# DynamoDB tables
aws dynamodb list-tables | grep iva-dialog
```

## Next Steps

After the pilot is working:

1. **Add More Intents**
   - Implement AlphanumericIntent
   - Add PicklistIntent with Bedrock
   - Implement Wait/Resume intents

2. **Add Validation**
   - Implement digit validation in code-hook
   - Add retry logic (NMNI Handler)
   - Add confirmation utility

3. **Connect to Amazon Connect**
   - Create Contact Flow
   - Integrate with Lex bot
   - Test with voice calls

4. **Add More Dialog Modules**
   - Create additional configs in `data/dialog-configs/`
   - Load with `data/load-data.sh`

## Cost Estimate

For pilot/testing with low volume:
- Lambda: ~$0.20/month (free tier)
- DynamoDB: ~$0.25/month (free tier)
- Lex: ~$0.75/month (free tier: 10,000 requests)
- CloudWatch Logs: ~$0.50/month

**Total: ~$1-2/month** (mostly free tier)

## Support

- AWS Lambda Go: https://docs.aws.amazon.com/lambda/latest/dg/golang-handler.html
- AWS Lex V2: https://docs.aws.amazon.com/lexv2/
- CloudFormation: https://docs.aws.amazon.com/cloudformation/

## File Structure

```
iva-dialog-framework-pilot/
├── deploy.sh              ← Start here!
├── cleanup.sh             ← Delete everything
├── README.md              ← Full documentation
├── QUICKSTART.md          ← This file
├── infrastructure/        ← CloudFormation templates
├── lambda/                ← Go Lambda functions
├── lex/                   ← Lex bot scripts
├── data/                  ← Sample data
└── scripts/               ← Utility scripts
```
