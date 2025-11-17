# Design Document

## Overview

The IVA Dialog Framework is a speech-enabled conversational system built on Amazon Connect and Amazon Lex V2 that provides a standardized, configuration-driven approach to building Interactive Voice Assistant experiences. The framework uses a single universal bot with runtime-configurable Dialog Modules to handle multiple intent types for data collection, global navigation, and caller convenience features.

### Design Goals

1. **Configuration Over Code**: Enable rapid deployment of voice experiences through JSON configuration rather than custom development
2. **Modular Architecture**: Separate concerns between speech recognition (Lex), conversation orchestration (Contact Flow), and business logic (Lambda)
3. **Reusability**: Provide pre-built intent handlers for common data collection patterns
4. **Scalability**: Support multiple concurrent conversations with consistent behavior
5. **Maintainability**: Centralize framework logic to benefit all experiences from updates

### Key Design Principles

- **Separation of Concerns**: Speech recognition in Lex, conversation navigation in Contact Flows, validation in Lambda
- **Runtime Configuration**: Dialog behaviors defined in DynamoDB, not hardcoded
- **Intent as Data Type**: Treat intents as reusable data collection patterns (Digit, Alphanumeric, YesNo, Picklist)
- **Stateless Handlers**: Lambda functions process each turn independently using session state
- **Fail-Safe Design**: Graceful error handling with retry logic and fallback paths

---

## Architecture

### High-Level System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Amazon Connect                               │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │           Contact Flow (Conversation Orchestration)       │  │
│  │  - Business logic and routing                             │  │
│  │  - Invokes Dialog Initializer before each input          │  │
│  │  - Processes Lex responses and routes next steps         │  │
│  └────────────┬─────────────────────────────┬────────────────┘  │
└───────────────┼─────────────────────────────┼───────────────────┘
                │                             │
                ▼                             ▼
┌───────────────────────────┐   ┌────────────────────────────────┐
│  Dialog Initializer       │   │    Amazon Lex V2 Bot           │
│  (AWS Lambda)             │   │  - Speech recognition          │
│  - Fetch DM config        │   │  - Intent detection            │
│  - Load session state     │   │  - Slot collection             │
│  - Fetch prompts          │   │  - Context management          │
│  - Set timeouts           │   │                                │
│  - Activate contexts      │   └────────────┬───────────────────┘
└───────────────────────────┘                │
                                             ▼
                              ┌──────────────────────────────────┐
                              │  Caller Response Handler         │
                              │  (AWS Lambda)                    │
                              │  - Route to intent handlers      │
                              │  - Validate input                │
                              │  - Manage retries                │
                              │  - Store results                 │
                              └────────────┬─────────────────────┘
                                           │
                    ┌──────────────────────┼──────────────────────┐
                    ▼                      ▼                      ▼
        ┌───────────────────┐  ┌──────────────────┐  ┌──────────────────┐
        │ Dialog Config     │  │ Dialog State     │  │ Prompt Store     │
        │ Store (DynamoDB)  │  │ Store (DynamoDB) │  │ (DynamoDB/S3)    │
        │ - DM configs      │  │ - Session state  │  │ - TTS prompts    │
        │ - Validation rules│  │ - Conversation   │  │ - Variations     │
        └───────────────────┘  │   history        │  └──────────────────┘
                               └──────────────────┘
```

### Component Responsibilities

| Component | Responsibility | Technology |
|-----------|---------------|------------|
| **Contact Flow** | Orchestrate conversation, handle business logic, route to next steps | Amazon Connect |
| **Dialog Initializer** | Prepare Lex session with configuration, state, and prompts | AWS Lambda (Node.js/Python) |
| **Lex Bot** | Recognize speech, detect intents, collect slot values | Amazon Lex V2 |
| **Caller Response Handler** | Route intents, validate input, manage retries, store results | AWS Lambda (Node.js/Python) |
| **Dialog Config Store** | Store Dialog Module configurations | DynamoDB |
| **Dialog State Store** | Persist session state and conversation history | DynamoDB |
| **Prompt Store** | Manage TTS prompts with variations | DynamoDB or S3 |

---

## Components and Interfaces

### 1. Dialog Module Configuration

**Purpose**: Define behavior for a single input collection state

**Storage**: DynamoDB table with DialogModuleId as partition key

**Schema**:
```json
{
  "DialogModuleId": "string (PK)",
  "Feature": "string",
  "Description": "string",
  "Intents": {
    "Digit": { "Enabled": boolean },
    "Alphanumeric": { "Enabled": boolean },
    "YesNo": { "Enabled": boolean },
    "Picklist": { "Enabled": boolean },
    "Wait": { "Enabled": boolean },
    "Help": { "Enabled": boolean },
    "Rep": { "Enabled": boolean },
    "MainMenu": { "Enabled": boolean }
  },
  "Retries": {
    "NoMatch": integer,
    "NoInput": integer
  },
  "Timeouts": {
    "StartOfSpeech": integer (ms),
    "EndOfSpeech": integer (ms),
    "MaxDuration": integer (ms)
  },
  "BargeIn": boolean,
  "Confirmation": {
    "Enabled": boolean,
    "Strategy": "always-on | confidence-based"
  },
  "DigitConstraints": {
    "MinDigits": integer,
    "MaxDigits": integer,
    "ValidationRegex": "string"
  },
  "AlphaConstraints": {
    "MinLength": integer,
    "MaxLength": integer,
    "ValidationRegex": "string"
  },
  "Prompts": {
    "Initial": "string (prompt ID)",
    "NoMatch1": "string",
    "NoMatch2": "string",
    "NoInput1": "string",
    "NoInput2": "string",
    "Confirmation": "string",
    "FulfilmentComplete": "string",
    "Help": "string"
  },
  "PLDMConfig": {
    "BedrockModel": "string",
    "Instructions": "string"
  }
}
```

### 2. Dialog Initializer Lambda

**Purpose**: Prepare Lex session before each Get Customer Input block

**Trigger**: Invoked by Contact Flow via Lambda Invoke block

**Input**:
```json
{
  "ContactId": "string",
  "DialogModuleId": "string",
  "CustomerId": "string (optional)"
}
```

**Process**:
1. Fetch or create session record from Dialog State Store using ContactId
2. Fetch Dialog Module configuration from Dialog Config Store
3. Fetch all required prompts from Prompt Store (parallel)
4. Build Lex session attributes with configuration and state
5. Set active contexts based on enabled intents
6. Configure timeouts and barge-in settings

**Output**:
```json
{
  "SessionAttributes": {
    "DialogModuleId": "string",
    "Intents": "JSON string",
    "Prompts": "JSON string",
    "Retries": "JSON string",
    "Timeouts": "JSON string",
    "DigitConstraints": "JSON string",
    "AlphaConstraints": "JSON string",
    "BargeIn": "string (true/false)",
    "Confirmation": "JSON string",
    "retryCount": "0",
    "...existing session state..."
  },
  "ActiveContexts": [
    { "name": "digit", "timeToLive": { "turnsToLive": 1 } },
    { "name": "help", "timeToLive": { "turnsToLive": 100 } }
  ]
}
```

### 3. Amazon Lex V2 Bot

**Purpose**: Handle speech recognition, intent detection, and slot collection

**Configuration**:
- **Bot Name**: iva-dialog-framework-bot
- **Locale**: en_US (extensible to other locales)
- **Intents**: DigitIntent, AlphanumericIntent, YesNoIntent, PicklistIntent, WaitIntent, ResumeIntent, HelpIntent, RepIntent, MainMenuIntent, RepeatIntent, FallbackIntent
- **Slot Types**: AMAZON.Number, AMAZON.AlphaNumeric, AMAZON.Confirmation, Custom picklist types
- **Code Hook**: Caller Response Handler Lambda (fulfillment)

**Intent Structure** (example: DigitIntent):
```
Intent: DigitIntent
Slot: DigitData (AMAZON.Number)
Input Context: digit (required)
Sample Utterances:
  - {DigitData}
  - my number is {DigitData}
  - it's {DigitData}
Fulfillment: Lambda code hook
```

### 4. Caller Response Handler Lambda

**Purpose**: Core routing and validation logic for all intents

**Trigger**: Invoked by Lex on fulfillment

**Input**: Lex V2 event
```json
{
  "sessionId": "string",
  "inputMode": "Speech | Text | DTMF",
  "inputTranscript": "string",
  "interpretations": [...],
  "sessionState": {
    "intent": {
      "name": "string",
      "state": "ReadyForFulfillment | InProgress",
      "slots": {...}
    },
    "activeContexts": [...],
    "sessionAttributes": {...}
  }
}
```

**Architecture**:
```
handlers/
├── index.js                 # Intent router
├── digitHandler.js          # Digit intent validation and fulfillment
├── alphanumericHandler.js   # Alphanumeric intent validation
├── yesnoHandler.js          # YesNo intent fulfillment
├── picklistHandler.js       # Picklist with Bedrock integration
├── waitHandler.js           # Wait intent state management
├── resumeHandler.js         # Resume intent state restoration
├── helpHandler.js           # Help intent (message or delegate)
├── repHandler.js            # Rep intent with authentication strategy
├── mainmenuHandler.js       # Main menu with confirmation
├── repeatHandler.js         # Repeat last message
└── nmniHandler.js           # No Match No Input utility

services/
├── validationService.js     # Input validation logic
├── retryService.js          # Retry count management
├── promptService.js         # Prompt selection logic
├── sessionService.js        # Session state management
├── confirmationService.js   # Confidence-based confirmation
└── bedrockService.js        # Bedrock Inline Agent integration

utils/
├── lexResponseBuilder.js    # Build Lex V2 responses
├── configParser.js          # Parse session attributes to config
└── logger.js                # Structured logging
```

**Output**: Lex V2 response
```json
{
  "sessionState": {
    "dialogAction": {
      "type": "Close | ElicitIntent | ConfirmIntent"
    },
    "intent": {
      "name": "string",
      "state": "Fulfilled | Failed | InProgress"
    },
    "activeContexts": [...],
    "sessionAttributes": {
      "DM1000_value": "1234",
      "DM1000_complete": "true",
      "DM1000_timestamp": "2025-01-15T10:30:00Z",
      "retryCount": "0",
      "LastBotResponse": "Please enter your PIN"
    }
  }
}
```

### 5. Dialog State Store

**Purpose**: Persist session state across conversation turns

**Storage**: DynamoDB table with ContactId as partition key

**Schema**:
```json
{
  "ContactId": "string (PK)",
  "SessionId": "string",
  "CustomerId": "string",
  "CurrentDialogModuleId": "string",
  "SessionAttributes": {
    "key": "value"
  },
  "ConversationHistory": [
    {
      "timestamp": "ISO 8601",
      "dialogModuleId": "string",
      "intent": "string",
      "input": "string",
      "output": "string"
    }
  ],
  "ResumeToState": {
    "activeContexts": [...],
    "slots": {...},
    "timeouts": {...}
  },
  "RepAuthModuleIdx": integer,
  "CreatedAt": "ISO 8601",
  "UpdatedAt": "ISO 8601",
  "TTL": integer (epoch seconds)
}
```

**Access Patterns**:
- Get session by ContactId (Dialog Initializer, Caller Response Handler)
- Update session state after each turn (Caller Response Handler)
- Store ResumeToState on Wait intent (Wait Handler)
- Retrieve ResumeToState on Resume intent (Resume Handler)

### 6. Prompt Store

**Purpose**: Centralized management of TTS prompts with variations

**Storage**: DynamoDB table with PromptId as partition key

**Schema**:
```json
{
  "PromptId": "string (PK)",
  "PromptType": "Initial | NoMatch1 | NoMatch2 | NoInput1 | NoInput2 | Confirmation | FulfilmentComplete | Help",
  "Variations": [
    {
      "text": "string",
      "ssml": "string (optional)",
      "weight": integer
    }
  ],
  "Locale": "string",
  "Feature": "string",
  "CreatedAt": "ISO 8601",
  "UpdatedAt": "ISO 8601"
}
```

**Prompt Selection Logic**:
- Random selection from variations (weighted if specified)
- Fallback to default if prompt not found
- Support for SSML for advanced TTS control

---

## Data Models

### Session Attribute Data Model

Session attributes are stored as key-value pairs in Lex session state and persisted to DynamoDB.

**Global Attributes**:
```
DialogModuleId: string
LastBotResponse: string
ConfidenceRank: "high" | "medium" | "low"
Waiting: "true" | "false"
retryCount: string (integer as string)
```

**Intent-Specific Attributes**:
```
# Digit Intent
DigitData: string

# Alphanumeric Intent
AlphanumericData: string

# YesNo Intent
YNResult: "yes" | "no"

# Picklist Intent
PLUserPrompt: string
PLSelections: JSON string
PLCurrentState: "new" | "disambig" | "confirmation" | "complete"
PLDMConfig: JSON string
PLBedrockSessionId: UUID string
PLBedrockTranscript: JSON string
PLCountTurnsToSelection: string (integer)
PLSelectedItemCode: string
PLSelectedItemName: string

# Wait Intent
MaxWaitSeconds: string (integer)
WaitStartTimestamp: ISO 8601 string

# Help Intent
HelpInvocationIdx: string (integer)

# Rep Intent
RepAuthDMIdx: string (integer)
RepAuthModuleIdx: string (integer)

# Repeat Intent
RepeatInvocationIdx: string (integer)

# NMNI Handler
NMNIEventType: "no-input" | "no-match"
NIRepromptIdx: string (integer)
NMRepromptIdx: string (integer)
```

**Dialog Result Pattern**:
```
{dialogId}_value: string
{dialogId}_complete: "true" | "false"
{dialogId}_timestamp: ISO 8601 string
```

### Intent Compatibility Matrix

```
           Digit  Alpha  YesNo  Picklist  Wait  Help  Rep  MainMenu
Digit       -      ❌     ✅      ❌       ✅    ✅    ✅     ✅
Alpha       ❌     -      ✅      ❌       ✅    ✅    ✅     ✅
YesNo       ✅     ✅     -       ❌       ✅    ✅    ✅     ✅
Picklist    ❌     ❌     ❌      -        ❌    ❌    ✅     ✅
Wait        ✅     ✅     ✅      ❌       -     ✅    ✅     ✅
Help        ✅     ✅     ✅      ❌       ✅    -     ✅     ✅
Rep         ✅     ✅     ✅      ✅       ✅    ✅    -      ✅
MainMenu    ✅     ✅     ✅      ✅       ✅    ✅    ✅     -
```

**Rules**:
- Maximum 5 intents active simultaneously (excluding always-on globals)
- Rep, MainMenu, Repeat are always-on globals (no context required)
- Digit and Alphanumeric are mutually exclusive
- Picklist is typically used alone due to complexity

---

## Error Handling

### Retry Logic

**No Match Scenario** (validation failed or unrecognized input):
1. Increment NMRepromptIdx
2. Check if NMRepromptIdx <= NMRepromptLimit
3. If under limit: Play NoMatch1 or NoMatch2 prompt, return ElicitIntent
4. If limit exceeded: Set intent state to Failed, return Close

**No Input Scenario** (caller didn't respond):
1. Increment NIRepromptIdx
2. Check if NIRepromptIdx <= NIRepromptLimit
3. If under limit: Play NoInput1 or NoInput2 prompt, return ElicitIntent
4. If limit exceeded: Set intent state to Failed, return Close

**Prompt Selection**:
- First retry: NoMatch1 or NoInput1
- Subsequent retries: NoMatch2 or NoInput2 (reused if limit > 2)

### Validation Error Handling

**Digit Intent**:
- Input too short: Invoke NMNI Handler with no-match
- Input too long: Invoke NMNI Handler with no-match
- Regex mismatch: Invoke NMNI Handler with no-match

**Alphanumeric Intent**:
- Input too short: Invoke NMNI Handler with no-match
- Input too long: Invoke NMNI Handler with no-match
- Regex mismatch: Invoke NMNI Handler with no-match

**Picklist Intent**:
- Bedrock hallucination (invalid item code): Invoke NMNI Handler with no-match
- Bedrock timeout: Invoke NMNI Handler with no-match
- Disambiguation loop (>5 turns): Invoke NMNI Handler with no-match

### Confirmation Error Handling

**Not Confirmed Response**:
- Invoke NMNI Handler with no-match
- Increment retry count
- Re-elicit input

**Confirmation Timeout**:
- Treat as no-input
- Invoke NMNI Handler with no-input

### Fallback Handling

**FallbackIntent Triggered**:
- Log unrecognized input for analysis
- Check if input is blank (no-input) or non-blank (no-match)
- Invoke NMNI Handler with appropriate event type
- Store fallback information in session for Contact Flow

### Lambda Error Handling

**Unhandled Exception**:
- Log error with full context
- Return Close response with Failed state
- Set errorReason in session attributes
- Contact Flow handles failure path

**Timeout**:
- Lambda timeout set to 30 seconds
- Lex timeout set to 25 seconds to allow graceful handling
- If Lambda times out, Lex returns error to Contact Flow

---

## Testing Strategy

### Unit Testing

**Validators**:
- Test digit validation with min/max/regex constraints
- Test alphanumeric validation with length/regex constraints
- Test YesNo validation with valid/invalid values
- Test edge cases (empty, null, special characters)

**Services**:
- Test retry limit checking with various counts
- Test prompt selection with different retry numbers
- Test session store operations (store, retrieve, update)
- Test confirmation logic with different confidence scores

**Handlers**:
- Test intent routing with various intent names
- Test validation success and failure paths
- Test retry logic with different retry counts
- Test session attribute updates

### Integration Testing

**Lambda Handler Tests**:
- Mock Lex events with various intent states
- Test full handler flow from input to output
- Verify session attribute updates
- Verify Lex response format

**DynamoDB Integration**:
- Test Dialog Config Store read operations
- Test Dialog State Store CRUD operations
- Test Prompt Store read operations with variations
- Test TTL expiration

**Bedrock Integration** (Picklist):
- Mock Bedrock InvokeInlineAgent responses
- Test Ask Question tool handling
- Test Return Selection tool handling
- Test error scenarios (timeout, invalid response)

### End-to-End Testing

**Lex Test Workbench**:
- Create test sets with conversation flows
- Test each intent type with valid inputs
- Test error scenarios (no match, no input)
- Test retry logic and limits
- Test confirmation flows
- Test global navigation (Help, Rep, MainMenu)

**Contact Flow Testing**:
- Test full conversation flows in Amazon Connect
- Test Dialog Initializer invocation
- Test Lex bot invocation with session attributes
- Test response handling and routing
- Test error paths and fallbacks

### Performance Testing

**Load Testing**:
- Simulate concurrent conversations (100, 500, 1000)
- Measure Lambda execution time
- Measure DynamoDB read/write latency
- Measure Lex response time
- Identify bottlenecks and optimize

**Stress Testing**:
- Test with maximum retry scenarios
- Test with long conversation histories
- Test with large picklist selections
- Test with rapid context switching

---

## Deployment Architecture

### AWS Infrastructure

**Amazon Connect**:
- Contact Flow: iva-call-start
- Instance: Connect instance with Lex integration enabled
- Phone Number: Assigned to contact flow

**Amazon Lex V2**:
- Bot: iva-dialog-framework-bot
- Alias: ProdAlias (points to latest or specific version)
- Locale: en_US
- Code Hook: Caller Response Handler Lambda

**AWS Lambda**:
- Dialog Initializer: iva-dialog-initializer-lambda
- Caller Response Handler: iva-dialog-code-hook-lambda
- Runtime: Node.js 18.x or Python 3.11
- Memory: 512 MB
- Timeout: 30 seconds
- VPC: Optional (for DynamoDB VPC endpoints)

**Amazon DynamoDB**:
- Dialog Config Store: iva-dialog-config
- Dialog State Store: iva-dialog-state
- Prompt Store: iva-prompts
- Capacity: On-demand or provisioned based on load
- Encryption: AWS managed keys or customer managed keys

**Amazon S3** (optional):
- Lex audio logs: iva-lex-audio-logs-{env}
- Prompt audio files: iva-prompts-audio-{env}
- Lifecycle: 90 days retention

**AWS IAM**:
- Lambda execution role with DynamoDB, Lex, CloudWatch permissions
- Lex service role with Lambda invoke permissions
- Connect service role with Lex invoke permissions

### Deployment Pipeline

**CI/CD Flow**:
1. Code commit to Git repository
2. GitLab CI/CD pipeline triggered
3. Run unit tests and linting
4. Build Lambda deployment packages
5. Deploy infrastructure via Terraform
6. Update Lex bot configuration via Go CLI tools
7. Run integration tests
8. Deploy to dev environment
9. Run smoke tests
10. Promote to test environment (manual approval)
11. Run full test suite
12. Promote to prod environment (manual approval)

**Terraform Modules**:
- lexv2-bot: Lex bot, alias, locale
- lambda: Dialog Initializer and Caller Response Handler
- dynamodb: Config, State, and Prompt tables
- iam: Roles and policies
- s3: Audio logs bucket
- test-workbench: Automated testing infrastructure

**Configuration Management**:
- Dialog Module configs stored in DynamoDB
- Environment-specific configs (dev, test, prod)
- Configuration versioning and audit trail
- Rollback capability for bad configurations

---

## Security Considerations

### Data Protection

**PII Handling**:
- Redact sensitive data in CloudWatch logs (PIN, SSN, card numbers)
- Use AWS KMS for DynamoDB encryption at rest
- Use TLS for data in transit
- Set TTL on session state (24 hours)

**Input Sanitization**:
- Validate all inputs against expected patterns
- Reject inputs with special characters or SQL injection attempts
- Limit input length to prevent buffer overflow
- Escape outputs to prevent XSS

### Authentication and Authorization

**IAM Roles**:
- Least privilege principle for Lambda execution roles
- Separate roles for Dialog Initializer and Caller Response Handler
- Resource-based policies for cross-service access

**API Security**:
- Bedrock API calls use IAM authentication
- DynamoDB access via IAM roles
- No hardcoded credentials in code

### Compliance

**PCI DSS** (if handling payment data):
- Separate bot for payment card collection
- No logging of card numbers
- Tokenization of sensitive data
- Compliance validation with QSA

**GDPR** (if handling EU data):
- Data retention policies (TTL on session state)
- Right to erasure (delete session data on request)
- Data minimization (only collect necessary data)

---

## Monitoring and Observability

### Metrics

**Lex Metrics** (CloudWatch):
- MissedUtterance: Count of unrecognized inputs
- RuntimeRequestCount: Total requests to bot
- RuntimeLatency: Response time
- RuntimeThrottledEvents: Throttling events

**Lambda Metrics** (CloudWatch):
- Invocations: Total invocations
- Duration: Execution time
- Errors: Error count
- Throttles: Throttling events
- ConcurrentExecutions: Concurrent invocations

**DynamoDB Metrics** (CloudWatch):
- ConsumedReadCapacityUnits: Read capacity usage
- ConsumedWriteCapacityUnits: Write capacity usage
- UserErrors: Client-side errors
- SystemErrors: Server-side errors

**Custom Metrics**:
- Intent activation rate per Dialog Module
- Validation failure rate per intent type
- Retry rate (no-match, no-input)
- Confirmation trigger rate
- Rep-out rate per Dialog Module
- Average turns to completion per Dialog Module

### Logging

**Structured Logging**:
```json
{
  "timestamp": "ISO 8601",
  "level": "INFO | WARN | ERROR",
  "component": "DialogInitializer | CallerResponseHandler",
  "event": "IntentFulfilled | ValidationFailed | RetryLimitExceeded",
  "contactId": "string",
  "sessionId": "string",
  "dialogModuleId": "string",
  "intent": "string",
  "details": {...}
}
```

**Log Retention**:
- CloudWatch Logs: 30 days
- S3 archive: 1 year
- Sensitive data redacted

### Alerting

**Critical Alerts**:
- Lambda error rate > 5%
- Lambda timeout rate > 1%
- DynamoDB throttling events
- Lex bot unavailable
- Bedrock API errors > 10%

**Warning Alerts**:
- Retry rate > 30%
- Rep-out rate > 20%
- Average turns to completion > 5
- Confirmation trigger rate > 50%

**Dashboard**:
- Real-time conversation metrics
- Intent activation heatmap
- Error rate trends
- Performance metrics (latency, throughput)

---

## Performance Requirements

### Latency

- Dialog Initializer: < 500ms (p95)
- Caller Response Handler: < 1000ms (p95)
- Lex response time: < 2000ms (p95)
- End-to-end turn latency: < 3000ms (p95)

### Throughput

- Concurrent conversations: 1000+
- Requests per second: 500+
- DynamoDB read capacity: 100 RCU per table
- DynamoDB write capacity: 50 WCU per table

### Availability

- Lex bot: 99.9% uptime
- Lambda: 99.95% uptime
- DynamoDB: 99.99% uptime
- Overall system: 99.5% uptime

---

## Future Enhancements

### DTMF Support

- Add DTMF key mappings to Dialog Module config
- Support DTMF-only mode for certain experiences
- Hybrid voice + DTMF input

### Multi-Language Support

- Add locale-specific configurations
- Support for Spanish, French, etc.
- Locale-specific prompts and validation

### Advanced Analytics

- Conversation flow visualization
- Intent confusion matrix
- Caller sentiment analysis
- Predictive rep-out detection

### Configuration UI

- Web-based Dialog Module editor
- Visual intent compatibility checker
- Prompt management interface
- Configuration diff and rollback

### Testing Automation

- Chat-based testing (simulate voice without calls)
- Automated regression test suite
- Performance benchmarking
- Chaos engineering for resilience testing
