# Architecture Overview

## System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Amazon Connect (Future)                      │
│                    Contact Flow Orchestration                    │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             │ Invoke Lambda
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│              Dialog Initializer Lambda (Go)                      │
│  • Fetch Dialog Module config from DynamoDB                      │
│  • Build session attributes                                      │
│  • Activate Lex contexts                                         │
│  • Return configuration                                          │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             │ Session Attributes + Contexts
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Amazon Lex V2 Bot                             │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ Intents:                                                  │  │
│  │  • DigitIntent (collect numbers)                         │  │
│  │  • YesNoIntent (yes/no questions)                        │  │
│  │  • HelpIntent (help requests)                            │  │
│  │  • RepIntent (agent transfer)                            │  │
│  │  • MainMenuIntent (main menu)                            │  │
│  │  • RepeatIntent (repeat message)                         │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             │ Fulfillment Hook
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                Code Hook Lambda (Go)                             │
│  • Route intent to handler                                       │
│  • Validate input                                                │
│  • Store results in session                                      │
│  • Return Close/ElicitIntent                                     │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             │ Read/Write
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                      DynamoDB Tables                             │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ iva-dialog-config-pilot                                   │  │
│  │  • Dialog Module configurations                           │  │
│  │  • Intents, prompts, retries, validation rules           │  │
│  └──────────────────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ iva-dialog-state-pilot                                    │  │
│  │  • Session state (future)                                 │  │
│  │  • Conversation history                                   │  │
│  └──────────────────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ iva-prompts-pilot                                         │  │
│  │  • TTS prompts (future)                                   │  │
│  │  • Prompt variations                                      │  │
│  └──────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

---

## Data Flow

### 1. Initialization Flow

```
Contact Flow
    │
    ├─ ContactId: "abc-123"
    ├─ DialogModuleId: "DM1000"
    │
    ▼
Dialog Initializer Lambda
    │
    ├─ Fetch config from DynamoDB
    │  SELECT * FROM iva-dialog-config WHERE DialogModuleId = "DM1000"
    │
    ├─ Build session attributes
    │  {
    │    "DialogModuleId": "DM1000",
    │    "Intents": "{\"Digit\":{\"Enabled\":true}}",
    │    "Prompts": "{\"Initial\":\"Enter PIN\"}",
    │    "retryCount": "0"
    │  }
    │
    ├─ Build active contexts
    │  [
    │    {"name": "digit", "timeToLive": {"turnsToLive": 1}}
    │  ]
    │
    ▼
Return to Contact Flow
```

### 2. Intent Processing Flow

```
User Input: "1234"
    │
    ▼
Lex Bot
    │
    ├─ NLU detects: DigitIntent
    ├─ Fills slot: DigitData = "1234"
    ├─ State: ReadyForFulfillment
    │
    ▼
Code Hook Lambda
    │
    ├─ Route to handleDigitIntent()
    │
    ├─ Validate input (TODO: add validation)
    │
    ├─ Store result
    │  sessionAttributes["DigitData"] = "1234"
    │  sessionAttributes["DM1000_value"] = "1234"
    │  sessionAttributes["DM1000_complete"] = "true"
    │
    ├─ Build response
    │  {
    │    "sessionState": {
    │      "dialogAction": {"type": "Close"},
    │      "intent": {"name": "DigitIntent", "state": "Fulfilled"},
    │      "sessionAttributes": {...}
    │    }
    │  }
    │
    ▼
Return to Lex → Return to Contact Flow
```

---

## Component Responsibilities

### Dialog Initializer Lambda
**Purpose**: Prepare Lex session before each input collection

**Responsibilities**:
- Fetch Dialog Module configuration
- Load session state (future)
- Build session attributes
- Activate input contexts
- Configure timeouts (future)

**Input**:
```json
{
  "ContactId": "abc-123",
  "DialogModuleId": "DM1000"
}
```

**Output**:
```json
{
  "sessionAttributes": {
    "DialogModuleId": "DM1000",
    "Intents": "{...}",
    "Prompts": "{...}"
  },
  "activeContexts": [
    {"name": "digit", "timeToLive": {"turnsToLive": 1}}
  ]
}
```

---

### Code Hook Lambda
**Purpose**: Process intents and validate input

**Responsibilities**:
- Route intents to handlers
- Validate input (basic)
- Store results
- Return Lex responses

**Input** (Lex V2 Event):
```json
{
  "sessionId": "session-123",
  "sessionState": {
    "intent": {
      "name": "DigitIntent",
      "state": "ReadyForFulfillment",
      "slots": {
        "DigitData": {
          "value": {"interpretedValue": "1234"}
        }
      }
    },
    "sessionAttributes": {...}
  }
}
```

**Output** (Lex V2 Response):
```json
{
  "sessionState": {
    "dialogAction": {"type": "Close"},
    "intent": {
      "name": "DigitIntent",
      "state": "Fulfilled"
    },
    "sessionAttributes": {
      "DigitData": "1234",
      "DM1000_value": "1234",
      "DM1000_complete": "true"
    }
  }
}
```

---

### Lex Bot
**Purpose**: Speech recognition and intent detection

**Responsibilities**:
- Recognize speech/text input
- Detect intent from utterances
- Fill slots with values
- Invoke code hook for fulfillment
- Manage contexts

**Intents**:
- DigitIntent (context: digit)
- YesNoIntent (context: yesno)
- HelpIntent (context: help)
- RepIntent (no context - always active)
- MainMenuIntent (context: mainmenu)
- RepeatIntent (no context - always active)

---

### DynamoDB Tables

#### iva-dialog-config-pilot
**Purpose**: Store Dialog Module configurations

**Schema**:
```
DialogModuleId (PK) | Feature | Intents | Prompts | Retries | ...
DM1000             | Auth    | {...}   | {...}   | {...}   | ...
DM1001             | Auth    | {...}   | {...}   | {...}   | ...
```

#### iva-dialog-state-pilot
**Purpose**: Store session state (future)

**Schema**:
```
ContactId (PK) | SessionId | CurrentDM | SessionAttrs | History | TTL
abc-123       | sess-456  | DM1000    | {...}        | [...]   | 1234567890
```

#### iva-prompts-pilot
**Purpose**: Store TTS prompts (future)

**Schema**:
```
PromptId (PK) | PromptType | Variations | Locale
DM1000#ini   | Initial    | [...]      | en_US
DM1000#nm1   | NoMatch1   | [...]      | en_US
```

---

## Deployment Architecture

```
Developer Machine
    │
    ├─ Run: ./deploy.sh
    │
    ▼
CloudFormation
    │
    ├─ Create DynamoDB tables
    ├─ Create Lambda functions (placeholder)
    ├─ Create IAM roles
    ├─ Create CloudWatch log groups
    │
    ▼
Lambda Deployment
    │
    ├─ Build Go binaries (GOOS=linux)
    ├─ Zip functions
    ├─ Update Lambda code
    │
    ▼
Lex Bot Creation
    │
    ├─ Create bot
    ├─ Create locale (en_US)
    ├─ Create intents
    ├─ Create slots
    ├─ Build bot
    ├─ Create alias
    │
    ▼
Data Loading
    │
    ├─ Load DM1000 config
    ├─ Load DM1001 config
    │
    ▼
Ready for Testing!
```

---

## Security Architecture

### IAM Roles

**Lambda Execution Role**:
```
Permissions:
  • logs:CreateLogGroup
  • logs:CreateLogStream
  • logs:PutLogEvents
  • dynamodb:GetItem
  • dynamodb:PutItem
  • dynamodb:UpdateItem
  • dynamodb:Query
```

**Lex Service Role**:
```
Permissions:
  • lambda:InvokeFunction (for code hook)
```

### Data Protection

- **Encryption at Rest**: DynamoDB uses AWS managed keys
- **Encryption in Transit**: TLS for all AWS API calls
- **Log Retention**: 7 days (configurable)
- **Session TTL**: 24 hours (configurable)

---

## Scalability

### Current Limits

- **Lambda Concurrency**: 1000 (default account limit)
- **DynamoDB**: On-demand (auto-scales)
- **Lex**: 10,000 requests/month (free tier)

### Performance Targets

- **Dialog Initializer**: < 500ms (p95)
- **Code Hook**: < 1000ms (p95)
- **End-to-End**: < 3000ms (p95)

---

## Monitoring

### CloudWatch Metrics

**Lambda**:
- Invocations
- Duration
- Errors
- Throttles

**DynamoDB**:
- ConsumedReadCapacityUnits
- ConsumedWriteCapacityUnits
- UserErrors

**Lex**:
- MissedUtterance
- RuntimeRequestCount
- RuntimeLatency

### Logs

**Lambda Logs**:
- `/aws/lambda/iva-dialog-initializer-pilot`
- `/aws/lambda/iva-dialog-code-hook-pilot`

**Retention**: 7 days

---

## Future Enhancements

### Phase 2
- Add input validation
- Implement retry/NMNI logic
- Add confirmation utility
- Implement AlphanumericIntent
- Add session state persistence

### Phase 3
- Implement PicklistIntent with Bedrock
- Add Wait/Resume intents
- Implement prompt variations
- Add metrics dashboard

### Phase 4
- Connect to Amazon Connect
- Voice testing
- Multi-language support
- DTMF support

---

## Technology Stack

- **Infrastructure**: AWS CloudFormation
- **Compute**: AWS Lambda (Go 1.21)
- **Database**: Amazon DynamoDB
- **AI/ML**: Amazon Lex V2
- **Logging**: Amazon CloudWatch
- **IAM**: AWS IAM
- **CLI**: AWS CLI, Bash

---

**Last Updated**: $(date)
**Version**: 1.0.0 (Pilot)
