# IVA Dialog Framework - Testing Guide

## Test Suite Overview

We have a comprehensive test suite that validates all aspects of the IVA Dialog Framework.

## Available Tests

### 1. Complete Test Suite
```bash
./scripts/test-all.sh
```

Runs all tests in sequence and provides a summary report.

**Tests included:**
- Context-based flow control
- PIN collection flow (DM1000)
- Yes/No flow (DM1001)
- Navigation intents

### 2. Context-Based Flow Control
```bash
./scripts/test-contexts.sh
```

**What it tests:**
- Intent matching without context → FallbackIntent
- Intent matching with correct context → Correct intent
- Intent matching with wrong context → FallbackIntent
- Multiple contexts → Correct intent based on input
- Navigation intent precedence

**Expected results:**
- ✅ Without context → FallbackIntent
- ✅ With 'digit' context → 'digits' intent
- ✅ With 'yesno' context → 'yesno' intent
- ✅ Wrong context → FallbackIntent
- ✅ Multiple contexts → Correct intent

### 3. Full Dialog Flow (PIN Collection)
```bash
./scripts/test-full-flow.sh
```

**What it tests:**
- Dialog initializer Lambda
- Context initialization
- Lex intent matching
- Slot capture
- Lambda fulfillment
- Session state management

**Flow:**
1. Initialize dialog with DM1000
2. Initializer sets 'digit' and 'help' contexts
3. User inputs "1234"
4. Lex matches 'digits' intent
5. Lambda processes and stores value
6. Dialog marked as complete

### 4. Yes/No Flow
```bash
./scripts/test-yesno-flow.sh
```

**What it tests:**
- Yes/No dialog module (DM1001)
- Both "yes" and "no" responses
- YesNo intent matching
- Result storage

**Flow:**
1. Initialize dialog with DM1001
2. Test "yes" input → YNResult: yes
3. Test "no" input → YNResult: no
4. Both mark dialog as complete

### 5. Navigation Intents
```bash
./scripts/test-navigation.sh
```

**What it tests:**
- Help intent
- Agent intent
- Main menu intent
- Navigation action recording

**Expected results:**
- ✅ All navigation intents match correctly
- ✅ Lambda records navigation actions
- ✅ Contexts remain active (long TTL)

### 6. Basic Bot Test
```bash
./scripts/test-bot.sh
```

**What it tests:**
- Basic Lex bot connectivity
- Intent recognition (without contexts)
- Shows expected FallbackIntent behavior

**Note:** This test shows that without contexts, all inputs match FallbackIntent, which is the expected behavior demonstrating context-based flow control.

## Test Results Interpretation

### Successful Test Output

```
✅ Context-Based Flow Control PASSED
✅ PIN Collection Flow (DM1000) PASSED
✅ Yes/No Flow (DM1001) PASSED
✅ Navigation Intents PASSED

📊 Test Suite Summary
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Total Tests: 4
✅ Passed: 4
❌ Failed: 0

🎉 All tests passed!
```

### What Each Test Validates

#### Context Tests
- **Purpose**: Prove context-based flow control works
- **Key validation**: Intents only match when correct context is active
- **Why it matters**: This is the core feature enabling controlled conversation flow

#### PIN Collection Test
- **Purpose**: Validate end-to-end dialog flow
- **Key validation**: Full flow from initialization to fulfillment
- **Why it matters**: Demonstrates real-world dialog module usage

#### Yes/No Test
- **Purpose**: Validate confirmation dialogs
- **Key validation**: Both affirmative and negative responses work
- **Why it matters**: Common pattern in IVA applications

#### Navigation Test
- **Purpose**: Validate always-available intents
- **Key validation**: Help, agent, mainmenu work throughout dialog
- **Why it matters**: Users need escape hatches at any point

## Understanding Test Behavior

### Why "ReadyForFulfillment" Instead of "Fulfilled"

When using the `recognize-text` API for testing, intents show as "ReadyForFulfillment" rather than "Fulfilled". This is expected behavior:

- **In testing**: `recognize-text` returns intent state but doesn't auto-invoke fulfillment
- **In production**: Amazon Connect automatically invokes fulfillment

Our tests handle this by manually invoking the Lambda when needed, simulating production behavior.

### Context Lifecycle

Contexts have different TTLs based on their purpose:

| Context Type | TTL (Turns) | TTL (Seconds) | Purpose |
|--------------|-------------|---------------|---------|
| Dialog (digit, yesno) | 1 | 300 | Single-turn input collection |
| Navigation (help, agent, mainmenu) | 20 | 3600 | Always available |

## Running Individual Components

### Test Dialog Initializer Only
```bash
aws lambda invoke \
  --function-name iva-dialog-initializer-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload '{"ContactId":"test-123","DialogModuleId":"DM1000"}' \
  --region us-east-1 \
  response.json

cat response.json | jq '.'
```

### Test Code Hook Only
```bash
# Create test event
cat > event.json <<EOF
{
  "sessionId": "test-123",
  "inputMode": "Text",
  "inputTranscript": "1234",
  "sessionState": {
    "intent": {
      "name": "digits",
      "state": "ReadyForFulfillment",
      "slots": {
        "DigitData": {
          "value": {
            "interpretedValue": "1234"
          }
        }
      }
    },
    "sessionAttributes": {
      "DialogModuleId": "DM1000"
    }
  },
  "invocationSource": "FulfillmentCodeHook"
}
EOF

aws lambda invoke \
  --function-name iva-dialog-code-hook-pilot \
  --cli-binary-format raw-in-base64-out \
  --payload file://event.json \
  --region us-east-1 \
  response.json

cat response.json | jq '.'
```

### Test Lex Bot Only
```bash
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)

aws lexv2-runtime recognize-text \
  --bot-id $BOT_ID \
  --bot-alias-id $ALIAS_ID \
  --locale-id en_US \
  --session-id test-$(date +%s) \
  --text "1234" \
  --session-state '{"activeContexts":[{"name":"digit","contextAttributes":{},"timeToLive":{"turnsToLive":1,"timeToLiveInSeconds":300}}]}' \
  --region us-east-1 | jq '.'
```

## Troubleshooting Tests

### Test Fails: "Bot not found"
**Solution**: Run `./lex/create-bot.sh` to create the bot first

### Test Fails: "Lambda not found"
**Solution**: Run `./deploy-all.sh` to deploy all components

### Test Fails: "No data in DynamoDB"
**Solution**: Run `cd data && bash load-data.sh` to load sample data

### Test Shows FallbackIntent
**Expected**: If no context is set, this is correct behavior
**Unexpected**: If context is set, check:
1. Context name matches intent's input context
2. Context TTL hasn't expired
3. Bot version is up to date

### Lambda Not Invoked
**Check**:
1. Bot alias has code hook specification
2. Lambda ARN is correct
3. Intent has fulfillment code hook enabled
4. Using correct bot version (not DRAFT)

## Continuous Testing

### Before Deployment
```bash
./scripts/test-all.sh
```

### After Code Changes
```bash
# Rebuild and redeploy Lambda
cd lambda/code-hook
GOOS=linux GOARCH=amd64 go build -o bootstrap main.go
zip function.zip bootstrap
aws lambda update-function-code \
  --function-name iva-dialog-code-hook-pilot \
  --zip-file fileb://function.zip \
  --region us-east-1

# Run tests
cd ../..
./scripts/test-all.sh
```

### After Bot Changes
```bash
# Rebuild bot
aws lexv2-models build-bot-locale \
  --bot-id $(jq -r '.botId' lex/bot-info.json) \
  --bot-version DRAFT \
  --locale-id en_US \
  --region us-east-1

# Wait for build
aws lexv2-models wait bot-locale-built \
  --bot-id $(jq -r '.botId' lex/bot-info.json) \
  --bot-version DRAFT \
  --locale-id en_US \
  --region us-east-1

# Create new version and update alias
# (See DEPLOYMENT-GUIDE.md for details)

# Run tests
./scripts/test-all.sh
```

## Test Coverage

Our test suite covers:

- ✅ Context-based flow control (core feature)
- ✅ Dialog initialization
- ✅ Intent matching
- ✅ Slot capture
- ✅ Lambda fulfillment
- ✅ Session state management
- ✅ Navigation intents
- ✅ Multiple dialog modules
- ✅ Yes/No responses
- ✅ Digit collection

## Adding New Tests

To add a new test:

1. Create test script in `scripts/test-*.sh`
2. Follow existing test patterns
3. Add to `test-all.sh`
4. Document in this file

Example test structure:
```bash
#!/bin/bash
echo "🧪 Testing [Feature Name]"
echo "=========================="

# Setup
BOT_ID=$(jq -r '.botId' lex/bot-info.json)
ALIAS_ID=$(jq -r '.botAliasId' lex/bot-info.json)

# Test steps
echo "Step 1: [Description]"
# ... test code ...

# Validation
if [ condition ]; then
  echo "✅ Test passed"
else
  echo "❌ Test failed"
  exit 1
fi
```

## Performance Testing

For load testing and performance validation, consider:

1. **Concurrent sessions**: Test multiple simultaneous dialogs
2. **Lambda cold starts**: Measure initialization time
3. **DynamoDB throughput**: Monitor read/write capacity
4. **Lex response time**: Track end-to-end latency

## Integration Testing

For Amazon Connect integration:

1. Create test contact flow
2. Invoke dialog-initializer from contact flow
3. Use Lex bot in contact flow
4. Validate end-to-end flow
5. Test error handling and timeouts

## Monitoring Test Results

View Lambda logs during tests:
```bash
./scripts/logs.sh code-hook
./scripts/logs.sh initializer
```

Check CloudWatch metrics:
- Lambda invocations
- Lambda errors
- Lambda duration
- DynamoDB read/write units
- Lex request count

## Success Criteria

All tests should:
- ✅ Complete without errors
- ✅ Match expected intents
- ✅ Capture correct slot values
- ✅ Store session state properly
- ✅ Set appropriate contexts
- ✅ Complete within reasonable time (<5s per test)

## Next Steps

After all tests pass:
1. Review test coverage
2. Add edge case tests as needed
3. Integrate with CI/CD pipeline
4. Set up automated testing schedule
5. Monitor production metrics
