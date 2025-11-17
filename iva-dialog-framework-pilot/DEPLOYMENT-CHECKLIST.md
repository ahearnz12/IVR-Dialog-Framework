# IVA Dialog Framework - Deployment Checklist

Use this checklist to ensure a successful deployment.

## Pre-Deployment

### Prerequisites
- [ ] AWS CLI installed and configured
- [ ] Go 1.21+ installed
- [ ] jq installed
- [ ] Bash shell available
- [ ] AWS credentials configured with sufficient permissions

### Permissions Required
- [ ] CloudFormation (create/update/delete stacks)
- [ ] Lambda (create/update/delete functions)
- [ ] DynamoDB (create/delete tables, read/write items)
- [ ] Lex V2 (create/update/delete bots)
- [ ] IAM (create roles and policies)
- [ ] CloudWatch Logs (create log groups)

### Environment Check
```bash
# Verify AWS CLI
aws --version

# Verify Go
go version

# Verify jq
jq --version

# Verify AWS credentials
aws sts get-caller-identity

# Verify region
echo $AWS_REGION  # Should be us-east-1 or set explicitly
```

## Deployment Steps

### Step 1: Infrastructure
- [ ] Run CloudFormation deployment
- [ ] Wait for stack creation to complete
- [ ] Verify stack status is CREATE_COMPLETE
- [ ] Verify all 3 DynamoDB tables created
- [ ] Verify IAM role created

**Commands:**
```bash
aws cloudformation describe-stacks --stack-name iva-pilot --region us-east-1
aws dynamodb list-tables --region us-east-1 | grep iva
```

### Step 2: Lambda Functions
- [ ] Build dialog-initializer Lambda
- [ ] Build code-hook Lambda
- [ ] Deploy dialog-initializer to AWS
- [ ] Deploy code-hook to AWS
- [ ] Verify both functions exist
- [ ] Verify environment variables set

**Commands:**
```bash
aws lambda list-functions --query 'Functions[?contains(FunctionName, `iva-dialog`)]' --region us-east-1
aws lambda get-function-configuration --function-name iva-dialog-initializer-pilot --region us-east-1
```

### Step 3: Lex Bot
- [ ] Create bot with simple intent names
- [ ] Create all 5 intents (digits, yesno, help, agent, mainmenu)
- [ ] Set input contexts on all intents
- [ ] Create slots for digits and yesno intents
- [ ] Set slot priorities
- [ ] Build bot locale
- [ ] Create bot version
- [ ] Create bot alias with Lambda link
- [ ] Verify bot-info.json created

**Commands:**
```bash
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region us-east-1
```

### Step 4: Sample Data
- [ ] Load dialog configurations (DM1000, DM1001)
- [ ] Load prompts (5 prompts)
- [ ] Verify data in config table
- [ ] Verify data in prompts table

**Commands:**
```bash
aws dynamodb scan --table-name iva-dialog-config-pilot --query 'Count' --region us-east-1
aws dynamodb scan --table-name iva-prompts-pilot --query 'Count' --region us-east-1
```

## Post-Deployment Verification

### Infrastructure Checks
- [ ] CloudFormation stack status: CREATE_COMPLETE
- [ ] All DynamoDB tables exist and accessible
- [ ] IAM role has correct permissions
- [ ] CloudWatch log groups created

### Lambda Checks
- [ ] Both Lambda functions deployed
- [ ] Functions have correct runtime (provided.al2)
- [ ] Functions have correct timeout (30s)
- [ ] Functions have correct memory (512MB)
- [ ] Environment variables set correctly
- [ ] Functions can access DynamoDB tables

### Lex Bot Checks
- [ ] Bot status: Available
- [ ] All 5 intents exist
- [ ] All intents have input contexts
- [ ] Slots have priorities set
- [ ] Bot locale built successfully
- [ ] Bot version created
- [ ] Bot alias linked to Lambda
- [ ] bot-info.json contains correct IDs

### Data Checks
- [ ] 2 dialog modules in config table
- [ ] 5 prompts in prompts table
- [ ] State table exists (empty is OK)

## Testing

### Automated Tests
- [ ] Run `./scripts/test-bot.sh`
- [ ] All tests pass
- [ ] No errors in output

### Manual Tests
- [ ] Test digits intent (requires context)
- [ ] Test yesno intent (requires context)
- [ ] Test help intent
- [ ] Test agent intent
- [ ] Test mainmenu intent

### Log Verification
- [ ] Check code-hook logs: `./scripts/logs.sh code-hook`
- [ ] Check initializer logs: `./scripts/logs.sh initializer`
- [ ] No errors in logs
- [ ] Context setting visible in logs

## Critical Configurations

### Context Configuration
- [ ] digits intent has "digit" input context
- [ ] yesno intent has "yesno" input context
- [ ] help intent has "help" input context
- [ ] agent intent has "agent" input context
- [ ] mainmenu intent has "mainmenu" input context
- [ ] Navigation contexts have long TTL (100 turns)
- [ ] Dialog contexts have short TTL (1 turn)

### Lambda Configuration
- [ ] Code hook returns activeContexts in response
- [ ] buildContexts() function includes navigation contexts
- [ ] Intent handlers set appropriate next context
- [ ] Both old and new intent names supported

### Slot Configuration
- [ ] digits intent has DigitData slot
- [ ] yesno intent has YesNoData slot
- [ ] Both slots have priorities set
- [ ] Slot types are correct (AMAZON.Number, AMAZON.AlphaNumeric)

## Common Issues Checklist

### If Intent Not Triggering
- [ ] Check if input context is set on intent
- [ ] Check if Lambda is setting output context
- [ ] Check context TTL hasn't expired
- [ ] Check intent name matches in Lambda handler

### If Lambda Not Invoked
- [ ] Check bot alias has codeHookSpecification
- [ ] Check Lambda ARN is correct
- [ ] Check Lambda has Lex invoke permissions
- [ ] Check fulfillment code hook enabled on intent

### If Bot Build Fails
- [ ] Check slot priorities are set
- [ ] Check all required fields present
- [ ] Check for naming conflicts
- [ ] Review failure reasons in bot locale status

### If Data Not Loading
- [ ] Check table names are correct
- [ ] Check JSON format is valid
- [ ] Check IAM permissions for DynamoDB
- [ ] Check region is correct

## Cleanup Verification

### Before Cleanup
- [ ] Backup any important data
- [ ] Export dialog configurations if needed
- [ ] Document any custom changes

### After Cleanup
- [ ] Lex bot deleted
- [ ] Lambda functions deleted
- [ ] CloudFormation stack deleted
- [ ] DynamoDB tables deleted
- [ ] IAM role deleted
- [ ] CloudWatch log groups deleted (optional)
- [ ] Local build artifacts cleaned

## Documentation Review

- [ ] README.md reviewed
- [ ] DEPLOYMENT-GUIDE.md reviewed
- [ ] QUICK-REFERENCE.md available
- [ ] IMPLEMENTATION-SUMMARY.md reviewed
- [ ] All scripts have execute permissions

## Success Criteria

### Deployment Success
✅ All infrastructure deployed  
✅ All Lambda functions operational  
✅ Lex bot created with all intents  
✅ All intents have contexts configured  
✅ Sample data loaded  
✅ Tests pass  
✅ No errors in logs  

### Ready for Production
✅ Context flow working correctly  
✅ Navigation intents always available  
✅ Dialog intents activate on context  
✅ Lambda setting contexts properly  
✅ Data validation working  
✅ Error handling in place  

## Sign-Off

- [ ] Deployment completed successfully
- [ ] All tests passed
- [ ] Documentation reviewed
- [ ] Team notified
- [ ] Ready for integration

**Deployed By:** _______________  
**Date:** _______________  
**Environment:** _______________  
**Notes:** _______________

---

## Quick Commands Reference

```bash
# Deploy everything
./deploy-all.sh

# Verify deployment
aws cloudformation describe-stacks --stack-name iva-pilot --region us-east-1
aws lambda list-functions --query 'Functions[?contains(FunctionName, `iva-dialog`)]' --region us-east-1
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
aws lexv2-models list-intents --bot-id $BOT_ID --bot-version DRAFT --locale-id en_US --region us-east-1

# Test
./scripts/test-bot.sh

# View logs
./scripts/logs.sh code-hook
./scripts/logs.sh initializer

# Cleanup
./cleanup.sh
```
