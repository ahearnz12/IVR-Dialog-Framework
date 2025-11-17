# IVA Dialog Framework - Implementation Guide

> **Complete guide for building the IVA Dialog Framework with Amazon Connect, Lex V2, and Lambda**

## Architecture Overview

The IVA Dialog Framework uses a configuration-driven approach to handle dialog collection in IVR systems. The architecture consists of:

### Three Lambda Functions

1. **dialog-initializer** - Loads dialog config, retrieves prompts, initializes Lex session
2. **dialog-handler** - Manages dialog flow (Dialog Code Hook + Fulfillment Code Hook)
3. **connect-prompts** - Retrieves prompt text/SSML by prompt ID

### Single Lex Bot: iva-dialog-bot

- **Multiple intents** representing data types (not conversational intents)
- **Context-driven activation** - Intents enabled/disabled via active contexts
- **Runtime configuration** - Behavior controlled by session attributes from DynamoDB

### Key Architectural Decisions

✅ **Use ElicitIntent** - Don't pre-set intent, let Lex determine from user input + active contexts
✅ **Enable BOTH code hooks** - Dialog Code Hook (conversation management) + Fulfillment Code Hook (completion)
✅ **Pre-load prompts** - dialog-initializer calls connect-prompts and stores prompt text in session attributes
✅ **Session-based config** - All dialog config passed via Lex session attributes (no DynamoDB queries in dialog-handler)

---

## Implementation Steps

### Step 1: Deploy Lex Bot with Intents

Deploy the `iva-dialog-bot` with the following intents:

#### Data Collection Intents

**Digits Intent:**
```
Intent Name: Digits
Input Contexts: ["digits"]
Slots:
  - Name: DigitsCollection
  - Type: AMAZON.Number
  - Required: Yes
  - Prompts: "." (placeholder - handled by code hook)
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ✅ ENABLED (dialog-handler)
```

**Alphanumeric Intent:**
```
Intent Name: Alphanumeric
Input Contexts: ["alphanumeric"]
Slots:
  - Name: AlphanumericCollection
  - Type: AMAZON.AlphaNumeric
  - Required: Yes
  - Prompts: "." (placeholder - handled by code hook)
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ✅ ENABLED (dialog-handler)
```

**YesNo Intent:**
```
Intent Name: YesNo
Input Contexts: ["yesno"]
Slots:
  - Name: YesNoCollection
  - Type: AMAZON.Confirmation
  - Required: Yes
  - Prompts: "." (placeholder - handled by code hook)
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ✅ ENABLED (dialog-handler)
```

#### Global Navigation Intents

**Agent Intent:**
```
Intent Name: Agent
Input Contexts: ["agent"]
Sample Utterances:
  - "agent"
  - "I need to speak to someone"
  - "representative"
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ✅ ENABLED (dialog-handler)
```

**Help Intent:**
```
Intent Name: Help
Input Contexts: ["help"]
Sample Utterances:
  - "help"
  - "I need help"
  - "assistance"
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ✅ ENABLED (dialog-handler)
```

**MainMenu Intent:**
```
Intent Name: MainMenu
Input Contexts: ["mainmenu"]
Sample Utterances:
  - "main menu"
  - "go back"
  - "start over"
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ✅ ENABLED (dialog-handler)
```

**FallbackIntent:**
```
Intent Name: FallbackIntent
Type: Built-in (AMAZON.FallbackIntent)
Code Hooks:
  - Dialog code hook: ✅ ENABLED (dialog-handler)
  - Fulfillment code hook: ❌ DISABLED
```

---

### Step 2: Create DynamoDB Table

**Table Name:** `dialog-configs`

**Primary Key:** `dialogId` (String)

**Sample Item (GR1000 - Spanish Language Selection):**

```json
{
  "dialogId": "GR1000",
  "Feature": "Greeting",
  "Description": "Spanish Language Offer",
  "BargeIn": true,
  "Intents": {
    "Digit": {
      "Enabled": true,
      "Options": []
    },
    "Alphanumeric": {
      "Enabled": false,
      "Options": []
    },
    "YesNo": {
      "Enabled": false,
      "Options": []
    },
    "Help": {
      "Enabled": false,
      "Options": []
    },
    "MainMenu": {
      "Enabled": true,
      "Options": []
    }
  },
  "Prompts": {
    "Initial": "GR1000ini",
    "NoMatch1": "GR1000nm1",
    "NoInput1": "GR1000ni1"
  },
  "Retries": {
    "NoMatch": 2,
    "NoInput": 2
  },
  "Timeouts": {
    "StartOfSpeech": 6000,
    "EndOfSpeech": 200,
    "MaxDuration": 13000
  },
  "DigitConstraints": {
    "MinDigits": 1,
    "MaxDigits": 1,
    "ValidationRegex": "^[12]$"
  },
  "DTMFMappings": {
    "1": "English",
    "2": "Spanish"
  }
}
```

**Sample Item (DM1000 - PIN Collection):**

```json
{
  "dialogId": "DM1000",
  "Feature": "Authentication",
  "Description": "Get PIN",
  "BargeIn": true,
  "Intents": {
    "Digit": {
      "Enabled": true,
      "Options": []
    },
    "Help": {
      "Enabled": true,
      "Options": []
    },
    "MainMenu": {
      "Enabled": true,
      "Options": []
    }
  },
  "Prompts": {
    "Initial": "DM1000ini",
    "NoMatch1": "DM1000nm1",
    "NoMatch2": "DM1000nm2",
    "NoInput1": "DM1000ni1",
    "NoInput2": "DM1000ni2"
  },
  "Retries": {
    "NoMatch": 2,
    "NoInput": 2
  },
  "Timeouts": {
    "StartOfSpeech": 6000,
    "EndOfSpeech": 200,
    "MaxDuration": 13000
  },
  "DigitConstraints": {
    "MinDigits": 4,
    "MaxDigits": 4,
    "ValidationRegex": "^[0-9]{4}$"
  }
}
```

---

### Step 3: Implement dialog-initializer Lambda

**Purpose:** Load dialog config from DynamoDB, retrieve prompts, and initialize Lex session via PutSession API.

**Invoked by:** Amazon Connect Contact Flow

**Language:** Go

#### Lambda Handler

```go
package main

import (
    "context"
    "encoding/json"
    "fmt"
    "log"

    "github.com/aws/aws-lambda-go/lambda"
    "github.com/aws/aws-sdk-go-v2/aws"
    "github.com/aws/aws-sdk-go-v2/config"
    "github.com/aws/aws-sdk-go-v2/feature/dynamodb/attributevalue"
    "github.com/aws/aws-sdk-go-v2/service/dynamodb"
    dtypes "github.com/aws/aws-sdk-go-v2/service/dynamodb/types"
    awslambda "github.com/aws/aws-sdk-go-v2/service/lambda"
    "github.com/aws/aws-sdk-go-v2/service/lexruntimev2"
    ltypes "github.com/aws/aws-sdk-go-v2/service/lexruntimev2/types"
)

// Event received from Amazon Connect
type Event struct {
    DialogId   string `json:"dialogId"`
    BotId      string `json:"botId"`
    BotAliasId string `json:"botAliasId"`
    LocaleId   string `json:"localeId"`
    SessionId  string `json:"sessionId"`
}

// Response returned to Amazon Connect
type Response struct {
    Success            bool     `json:"success"`
    DialogId           string   `json:"dialogId,omitempty"`
    SessionInitialized bool     `json:"sessionInitialized,omitempty"`
    Error              string   `json:"error,omitempty"`
}

// DialogConfig structure (matches DynamoDB schema)
type DialogConfig struct {
    DialogId         string                       `dynamodbav:"dialogId"`
    Feature          string                       `dynamodbav:"Feature"`
    Description      string                       `dynamodbav:"Description"`
    BargeIn          bool                         `dynamodbav:"BargeIn"`
    Intents          map[string]IntentConfig      `dynamodbav:"Intents"`
    Prompts          map[string]string            `dynamodbav:"Prompts"`
    Retries          map[string]int               `dynamodbav:"Retries"`
    Timeouts         map[string]int               `dynamodbav:"Timeouts"`
    DigitConstraints map[string]interface{}       `dynamodbav:"DigitConstraints,omitempty"`
    AlphaConstraints map[string]interface{}       `dynamodbav:"AlphaConstraints,omitempty"`
    DTMFMappings     map[string]string            `dynamodbav:"DTMFMappings,omitempty"`
}

type IntentConfig struct {
    Enabled bool     `json:"Enabled"`
    Options []string `json:"Options"`
}

// Input to connect-prompts Lambda
type PromptsRequest struct {
    PromptIds []string `json:"promptIds"`
    Language  string   `json:"language"`
}

// Output from connect-prompts Lambda
type PromptsResponse struct {
    Prompts map[string]PromptContent `json:"prompts"`
}

type PromptContent struct {
    Text string `json:"text"`
    SSML string `json:"ssml"`
}

func handler(ctx context.Context, event Event) (Response, error) {
    log.Printf("dialog-initializer invoked: dialogId=%s, sessionId=%s", event.DialogId, event.SessionId)

    // Load AWS configuration
    cfg, err := config.LoadDefaultConfig(ctx, config.WithRegion("us-east-1"))
    if err != nil {
        return Response{Success: false, Error: err.Error()}, nil
    }

    // 1. Query DynamoDB for dialog config
    ddbClient := dynamodb.NewFromConfig(cfg)

    getItemInput := &dynamodb.GetItemInput{
        TableName: aws.String("dialog-configs"),
        Key: map[string]dtypes.AttributeValue{
            "dialogId": &dtypes.AttributeValueMemberS{Value: event.DialogId},
        },
    }

    result, err := ddbClient.GetItem(ctx, getItemInput)
    if err != nil {
        return Response{Success: false, Error: fmt.Sprintf("DynamoDB error: %v", err)}, nil
    }

    if result.Item == nil {
        return Response{
            Success: false,
            Error:   fmt.Sprintf("Dialog config not found: %s", event.DialogId),
        }, nil
    }

    var dialogConfig DialogConfig
    err = attributevalue.UnmarshalMap(result.Item, &dialogConfig)
    if err != nil {
        return Response{Success: false, Error: fmt.Sprintf("Unmarshal error: %v", err)}, nil
    }

    log.Printf("Config loaded: Feature=%s, Description=%s", dialogConfig.Feature, dialogConfig.Description)

    // 2. Call connect-prompts Lambda to get prompt text
    promptIds := make([]string, 0, len(dialogConfig.Prompts))
    for _, promptId := range dialogConfig.Prompts {
        promptIds = append(promptIds, promptId)
    }

    promptsRequest := PromptsRequest{
        PromptIds: promptIds,
        Language:  event.LocaleId,
    }

    promptsPayload, _ := json.Marshal(promptsRequest)

    lambdaClient := awslambda.NewFromConfig(cfg)
    invokeOutput, err := lambdaClient.Invoke(ctx, &awslambda.InvokeInput{
        FunctionName: aws.String("connect-prompts"),
        Payload:      promptsPayload,
    })

    if err != nil {
        return Response{Success: false, Error: fmt.Sprintf("connect-prompts Lambda failed: %v", err)}, nil
    }

    var promptsResponse PromptsResponse
    err = json.Unmarshal(invokeOutput.Payload, &promptsResponse)
    if err != nil {
        return Response{Success: false, Error: fmt.Sprintf("Failed to parse prompts response: %v", err)}, nil
    }

    log.Printf("Prompts retrieved: %d prompts", len(promptsResponse.Prompts))

    // 3. Prepare session attributes
    sessionAttributes := map[string]string{
        "dialogId":    dialogConfig.DialogId,
        "Feature":     dialogConfig.Feature,
        "Description": dialogConfig.Description,
        "BargeIn":     fmt.Sprintf("%t", dialogConfig.BargeIn),
    }

    // Marshal complex objects to JSON strings
    if len(dialogConfig.Intents) > 0 {
        intentsJSON, _ := json.Marshal(dialogConfig.Intents)
        sessionAttributes["Intents"] = string(intentsJSON)
    }

    if len(dialogConfig.Prompts) > 0 {
        promptsJSON, _ := json.Marshal(dialogConfig.Prompts)
        sessionAttributes["Prompts"] = string(promptsJSON)
    }

    if len(dialogConfig.Retries) > 0 {
        retriesJSON, _ := json.Marshal(dialogConfig.Retries)
        sessionAttributes["Retries"] = string(retriesJSON)
    }

    if len(dialogConfig.Timeouts) > 0 {
        timeoutsJSON, _ := json.Marshal(dialogConfig.Timeouts)
        sessionAttributes["Timeouts"] = string(timeoutsJSON)
    }

    if len(dialogConfig.DigitConstraints) > 0 {
        constraintsJSON, _ := json.Marshal(dialogConfig.DigitConstraints)
        sessionAttributes["DigitConstraints"] = string(constraintsJSON)
    }

    if len(dialogConfig.AlphaConstraints) > 0 {
        constraintsJSON, _ := json.Marshal(dialogConfig.AlphaConstraints)
        sessionAttributes["AlphaConstraints"] = string(constraintsJSON)
    }

    if len(dialogConfig.DTMFMappings) > 0 {
        mappingsJSON, _ := json.Marshal(dialogConfig.DTMFMappings)
        sessionAttributes["DTMFMappings"] = string(mappingsJSON)
    }

    // Store actual prompt TEXT in session with "prompt_" prefix
    for _, promptId := range dialogConfig.Prompts {
        if promptContent, ok := promptsResponse.Prompts[promptId]; ok {
            sessionAttributes[fmt.Sprintf("prompt_%s", promptId)] = promptContent.Text

            if promptContent.SSML != "" {
                sessionAttributes[fmt.Sprintf("ssml_%s", promptId)] = promptContent.SSML
            }
        }
    }

    log.Printf("Session attributes prepared: %d attributes", len(sessionAttributes))

    // 4. Determine active contexts based on enabled intents
    var activeContexts []ltypes.ActiveContext

    // Data collection intents (short TTL - 1 turn)
    if dialogConfig.Intents["Digit"].Enabled {
        activeContexts = append(activeContexts, ltypes.ActiveContext{
            Name: aws.String("digits"),
            TimeToLive: &ltypes.ActiveContextTimeToLive{
                TurnsToLive:         aws.Int32(1),
                TimeToLiveInSeconds: aws.Int32(300),
            },
            ContextAttributes: map[string]string{},
        })
    }

    if dialogConfig.Intents["Alphanumeric"].Enabled {
        activeContexts = append(activeContexts, ltypes.ActiveContext{
            Name: aws.String("alphanumeric"),
            TimeToLive: &ltypes.ActiveContextTimeToLive{
                TurnsToLive:         aws.Int32(1),
                TimeToLiveInSeconds: aws.Int32(300),
            },
            ContextAttributes: map[string]string{},
        })
    }

    if dialogConfig.Intents["YesNo"].Enabled {
        activeContexts = append(activeContexts, ltypes.ActiveContext{
            Name: aws.String("yesno"),
            TimeToLive: &ltypes.ActiveContextTimeToLive{
                TurnsToLive:         aws.Int32(1),
                TimeToLiveInSeconds: aws.Int32(300),
            },
            ContextAttributes: map[string]string{},
        })
    }

    // Global navigation intents (longer TTL - 100 turns)
    if dialogConfig.Intents["Help"].Enabled {
        activeContexts = append(activeContexts, ltypes.ActiveContext{
            Name: aws.String("help"),
            TimeToLive: &ltypes.ActiveContextTimeToLive{
                TurnsToLive:         aws.Int32(100),
                TimeToLiveInSeconds: aws.Int32(3600),
            },
            ContextAttributes: map[string]string{},
        })
    }

    if dialogConfig.Intents["MainMenu"].Enabled {
        activeContexts = append(activeContexts, ltypes.ActiveContext{
            Name: aws.String("mainmenu"),
            TimeToLive: &ltypes.ActiveContextTimeToLive{
                TurnsToLive:         aws.Int32(100),
                TimeToLiveInSeconds: aws.Int32(3600),
            },
            ContextAttributes: map[string]string{},
        })
    }

    if dialogConfig.Intents["Agent"].Enabled {
        activeContexts = append(activeContexts, ltypes.ActiveContext{
            Name: aws.String("agent"),
            TimeToLive: &ltypes.ActiveContextTimeToLive{
                TurnsToLive:         aws.Int32(100),
                TimeToLiveInSeconds: aws.Int32(3600),
            },
            ContextAttributes: map[string]string{},
        })
    }

    log.Printf("Active contexts: %d contexts", len(activeContexts))

    // 5. Call PutSession to initialize Lex session
    lexClient := lexruntimev2.NewFromConfig(cfg)

    putSessionInput := &lexruntimev2.PutSessionInput{
        BotId:      aws.String(event.BotId),
        BotAliasId: aws.String(event.BotAliasId),
        LocaleId:   aws.String(event.LocaleId),
        SessionId:  aws.String(event.SessionId),
        SessionState: &ltypes.SessionState{
            SessionAttributes: sessionAttributes,
            ActiveContexts:    activeContexts,
            DialogAction: &ltypes.DialogAction{
                Type: ltypes.DialogActionTypeElicitIntent, // ✅ Use ElicitIntent, don't pre-set intent
            },
            // ✅ NO Intent field - Lex determines from user input + active contexts
        },
    }

    putSessionOutput, err := lexClient.PutSession(ctx, putSessionInput)
    if err != nil {
        return Response{Success: false, Error: fmt.Sprintf("PutSession failed: %v", err)}, nil
    }

    log.Printf("PutSession success: SessionId=%s", aws.ToString(putSessionOutput.SessionId))

    // 6. Return success to Contact Flow
    return Response{
        Success:            true,
        DialogId:           dialogConfig.DialogId,
        SessionInitialized: true,
    }, nil
}

func main() {
    lambda.Start(handler)
}
```

#### IAM Permissions Required

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:GetItem"
      ],
      "Resource": "arn:aws:dynamodb:us-east-1:ACCOUNT_ID:table/dialog-configs"
    },
    {
      "Effect": "Allow",
      "Action": [
        "lambda:InvokeFunction"
      ],
      "Resource": "arn:aws:lambda:us-east-1:ACCOUNT_ID:function:connect-prompts"
    },
    {
      "Effect": "Allow",
      "Action": [
        "lex:PutSession"
      ],
      "Resource": "arn:aws:lex:us-east-1:ACCOUNT_ID:bot-alias/LUXX6ZDDDO/TSTALIASID"
    }
  ]
}
```

---

### Step 4: Implement dialog-handler Lambda

**Purpose:** Handle Dialog Code Hook (conversation management) and Fulfillment Code Hook (completion).

**Invoked by:** Amazon Lex Bot

**Language:** Go

#### Lambda Handler

```go
package main

import (
    "context"
    "encoding/json"
    "fmt"
    "log"
    "regexp"
    "strconv"

    "github.com/aws/aws-lambda-go/lambda"
)

// Lex V2 Event structure
type LexEvent struct {
    MessageVersion    string        `json:"messageVersion"`
    InvocationSource  string        `json:"invocationSource"` // "DialogCodeHook" or "FulfillmentCodeHook"
    InputMode         string        `json:"inputMode"`
    SessionId         string        `json:"sessionId"`
    SessionState      SessionState  `json:"sessionState"`
    Interpretations   []interface{} `json:"interpretations"`
}

type SessionState struct {
    SessionAttributes map[string]string     `json:"sessionAttributes"`
    Intent            Intent                `json:"intent"`
    ActiveContexts    []ActiveContext       `json:"activeContexts"`
}

type Intent struct {
    Name               string           `json:"name"`
    State              string           `json:"state"` // "InProgress", "ReadyForFulfillment", "Fulfilled", "Failed"
    Slots              map[string]Slot  `json:"slots"`
}

type Slot struct {
    Value       *SlotValue `json:"value"`
    Shape       string     `json:"shape,omitempty"`
}

type SlotValue struct {
    OriginalValue     string   `json:"originalValue"`
    InterpretedValue  string   `json:"interpretedValue"`
    ResolvedValues    []string `json:"resolvedValues,omitempty"`
}

type ActiveContext struct {
    Name              string            `json:"name"`
    TimeToLive        TimeToLive        `json:"timeToLive"`
    ContextAttributes map[string]string `json:"contextAttributes"`
}

type TimeToLive struct {
    TurnsToLive         int32 `json:"turnsToLive"`
    TimeToLiveInSeconds int32 `json:"timeToLiveInSeconds"`
}

// Lex V2 Response structure
type LexResponse struct {
    SessionState SessionStateResponse `json:"sessionState"`
    Messages     []Message            `json:"messages,omitempty"`
}

type SessionStateResponse struct {
    SessionAttributes map[string]string `json:"sessionAttributes"`
    DialogAction      DialogAction      `json:"dialogAction"`
    Intent            Intent            `json:"intent"`
}

type DialogAction struct {
    Type         string `json:"type"` // "ElicitIntent", "ElicitSlot", "Delegate", "Close"
    SlotToElicit string `json:"slotToElicit,omitempty"`
}

type Message struct {
    ContentType string `json:"contentType"` // "PlainText", "SSML"
    Content     string `json:"content"`
}

// Parsed config structures
type IntentsConfig map[string]struct {
    Enabled bool `json:"Enabled"`
}

type PromptsConfig map[string]string

type RetriesConfig struct {
    NoMatch int `json:"NoMatch"`
    NoInput int `json:"NoInput"`
}

type DigitConstraints struct {
    MinDigits       int    `json:"MinDigits"`
    MaxDigits       int    `json:"MaxDigits"`
    ValidationRegex string `json:"ValidationRegex"`
}

func handler(ctx context.Context, event LexEvent) (LexResponse, error) {
    log.Printf("dialog-handler invoked: source=%s, intent=%s, state=%s",
        event.InvocationSource,
        event.SessionState.Intent.Name,
        event.SessionState.Intent.State)

    // Route based on invocation source
    switch event.InvocationSource {
    case "DialogCodeHook":
        return handleDialogCodeHook(ctx, event)
    case "FulfillmentCodeHook":
        return handleFulfillmentCodeHook(ctx, event)
    default:
        return LexResponse{}, fmt.Errorf("unknown invocation source: %s", event.InvocationSource)
    }
}

func handleDialogCodeHook(ctx context.Context, event LexEvent) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    log.Printf("Dialog Code Hook: intent=%s", intent.Name)

    // Parse prompts config
    var prompts PromptsConfig
    if promptsJSON, ok := sessionAttrs["Prompts"]; ok {
        json.Unmarshal([]byte(promptsJSON), &prompts)
    }

    // Route by intent
    switch intent.Name {
    case "Digits":
        return handleDataCollectionIntent(event, "DigitsCollection", prompts)
    case "Alphanumeric":
        return handleDataCollectionIntent(event, "AlphanumericCollection", prompts)
    case "YesNo":
        return handleDataCollectionIntent(event, "YesNoCollection", prompts)
    case "Agent":
        return handleAgentIntent(event)
    case "Help":
        return handleHelpIntent(event)
    case "MainMenu":
        return handleMainMenuIntent(event)
    case "FallbackIntent":
        return handleFallbackIntent(event, prompts)
    default:
        return LexResponse{}, fmt.Errorf("unknown intent: %s", intent.Name)
    }
}

func handleDataCollectionIntent(event LexEvent, slotName string, prompts PromptsConfig) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    // Get slot value
    var slotValue *SlotValue
    if slot, ok := intent.Slots[slotName]; ok && slot.Value != nil {
        slotValue = slot.Value
    }

    // CASE 1: No slot value yet - Return initial prompt
    if slotValue == nil {
        log.Printf("No slot value - returning initial prompt")

        initialPromptId := prompts["Initial"]
        promptKey := fmt.Sprintf("prompt_%s", initialPromptId)
        promptText := sessionAttrs[promptKey]

        if promptText == "" {
            promptText = "Please provide your input."
        }

        log.Printf("Initial prompt: %s", promptText)

        return LexResponse{
            Messages: []Message{
                {
                    ContentType: "PlainText",
                    Content:     promptText,
                },
            },
            SessionState: SessionStateResponse{
                SessionAttributes: sessionAttrs,
                DialogAction: DialogAction{
                    Type:         "ElicitSlot",
                    SlotToElicit: slotName,
                },
                Intent: intent,
            },
        }, nil
    }

    // CASE 2: Slot has value - Validate it
    log.Printf("Validating slot value: %s", slotValue.InterpretedValue)

    isValid, errMsg := validateSlotValue(intent.Name, slotValue.InterpretedValue, sessionAttrs)

    if isValid {
        log.Printf("Validation passed")

        // Update session attributes
        sessionAttrs["validationResult"] = "valid"
        sessionAttrs[fmt.Sprintf("%sValue", slotName)] = slotValue.InterpretedValue

        // Mark intent as ready for fulfillment
        intent.State = "ReadyForFulfillment"

        return LexResponse{
            SessionState: SessionStateResponse{
                SessionAttributes: sessionAttrs,
                DialogAction: DialogAction{
                    Type: "Delegate", // Triggers fulfillment code hook
                },
                Intent: intent,
            },
        }, nil
    }

    // CASE 3: Validation failed - Return retry prompt
    log.Printf("Validation failed: %s", errMsg)

    // Parse retries config
    var retries RetriesConfig
    if retriesJSON, ok := sessionAttrs["Retries"]; ok {
        json.Unmarshal([]byte(retriesJSON), &retries)
    }

    // Increment retry counter
    retryCount := 0
    if count, ok := sessionAttrs["retryCount"]; ok {
        retryCount, _ = strconv.Atoi(count)
    }
    retryCount++
    sessionAttrs["retryCount"] = strconv.Itoa(retryCount)

    // Check if max retries exceeded
    if retryCount > retries.NoMatch {
        log.Printf("Max retries exceeded")

        intent.State = "Failed"
        sessionAttrs["validationResult"] = "max_retries_exceeded"

        return LexResponse{
            SessionState: SessionStateResponse{
                SessionAttributes: sessionAttrs,
                DialogAction: DialogAction{
                    Type: "Close",
                },
                Intent: intent,
            },
        }, nil
    }

    // Get retry prompt
    retryPromptId := prompts[fmt.Sprintf("NoMatch%d", retryCount)]
    if retryPromptId == "" {
        retryPromptId = prompts["NoMatch1"]
    }

    promptKey := fmt.Sprintf("prompt_%s", retryPromptId)
    promptText := sessionAttrs[promptKey]

    if promptText == "" {
        promptText = fmt.Sprintf("Invalid input: %s. Please try again.", errMsg)
    }

    log.Printf("Retry prompt (attempt %d): %s", retryCount, promptText)

    return LexResponse{
        Messages: []Message{
            {
                ContentType: "PlainText",
                Content:     promptText,
            },
        },
        SessionState: SessionStateResponse{
            SessionAttributes: sessionAttrs,
            DialogAction: DialogAction{
                Type:         "ElicitSlot",
                SlotToElicit: slotName,
            },
            Intent: intent,
        },
    }, nil
}

func handleAgentIntent(event LexEvent) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    log.Printf("Agent intent - marking for transfer")

    sessionAttrs["transferReason"] = "customer_requested_agent"
    intent.State = "Fulfilled"

    return LexResponse{
        SessionState: SessionStateResponse{
            SessionAttributes: sessionAttrs,
            DialogAction: DialogAction{
                Type: "Close",
            },
            Intent: intent,
        },
    }, nil
}

func handleHelpIntent(event LexEvent) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    log.Printf("Help intent - providing help")

    // Get help prompt from session if available
    var prompts PromptsConfig
    if promptsJSON, ok := sessionAttrs["Prompts"]; ok {
        json.Unmarshal([]byte(promptsJSON), &prompts)
    }

    helpText := "Please provide the requested information, or say 'agent' to speak with someone."
    if helpPromptId, ok := prompts["Help"]; ok {
        if text, exists := sessionAttrs[fmt.Sprintf("prompt_%s", helpPromptId)]; exists {
            helpText = text
        }
    }

    intent.State = "Fulfilled"

    return LexResponse{
        Messages: []Message{
            {
                ContentType: "PlainText",
                Content:     helpText,
            },
        },
        SessionState: SessionStateResponse{
            SessionAttributes: sessionAttrs,
            DialogAction: DialogAction{
                Type: "Close",
            },
            Intent: intent,
        },
    }, nil
}

func handleMainMenuIntent(event LexEvent) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    log.Printf("MainMenu intent - returning to main menu")

    sessionAttrs["returnToMainMenu"] = "true"
    intent.State = "Fulfilled"

    return LexResponse{
        SessionState: SessionStateResponse{
            SessionAttributes: sessionAttrs,
            DialogAction: DialogAction{
                Type: "Close",
            },
            Intent: intent,
        },
    }, nil
}

func handleFallbackIntent(event LexEvent, prompts PromptsConfig) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    log.Printf("Fallback intent - unrecognized input")

    // Parse retries config
    var retries RetriesConfig
    if retriesJSON, ok := sessionAttrs["Retries"]; ok {
        json.Unmarshal([]byte(retriesJSON), &retries)
    }

    // Increment retry counter
    retryCount := 0
    if count, ok := sessionAttrs["fallbackRetryCount"]; ok {
        retryCount, _ = strconv.Atoi(count)
    }
    retryCount++
    sessionAttrs["fallbackRetryCount"] = strconv.Itoa(retryCount)

    // Check if max retries exceeded
    if retryCount > retries.NoMatch {
        log.Printf("Max fallback retries exceeded - escalating")

        sessionAttrs["transferReason"] = "max_fallback_retries_exceeded"
        intent.State = "Failed"

        return LexResponse{
            SessionState: SessionStateResponse{
                SessionAttributes: sessionAttrs,
                DialogAction: DialogAction{
                    Type: "Close",
                },
                Intent: intent,
            },
        }, nil
    }

    // Return retry prompt
    retryText := "I didn't understand that. Please try again or say 'agent' for help."

    return LexResponse{
        Messages: []Message{
            {
                ContentType: "PlainText",
                Content:     retryText,
            },
        },
        SessionState: SessionStateResponse{
            SessionAttributes: sessionAttrs,
            DialogAction: DialogAction{
                Type: "ElicitIntent",
            },
            Intent: intent,
        },
    }, nil
}

func handleFulfillmentCodeHook(ctx context.Context, event LexEvent) (LexResponse, error) {
    sessionAttrs := event.SessionState.SessionAttributes
    intent := event.SessionState.Intent

    log.Printf("Fulfillment Code Hook: intent=%s", intent.Name)

    // Mark dialog as complete
    sessionAttrs["dialogComplete"] = "true"

    // Store final collected data
    for slotName, slot := range intent.Slots {
        if slot.Value != nil {
            sessionAttrs[fmt.Sprintf("collected_%s", slotName)] = slot.Value.InterpretedValue
            log.Printf("Stored %s: %s", slotName, slot.Value.InterpretedValue)
        }
    }

    // Mark intent as fulfilled
    intent.State = "Fulfilled"

    return LexResponse{
        SessionState: SessionStateResponse{
            SessionAttributes: sessionAttrs,
            DialogAction: DialogAction{
                Type: "Close",
            },
            Intent: intent,
        },
    }, nil
}

func validateSlotValue(intentName, value string, sessionAttrs map[string]string) (bool, string) {
    switch intentName {
    case "Digits":
        return validateDigits(value, sessionAttrs)
    case "Alphanumeric":
        return validateAlphanumeric(value, sessionAttrs)
    case "YesNo":
        return validateYesNo(value, sessionAttrs)
    default:
        return true, ""
    }
}

func validateDigits(value string, sessionAttrs map[string]string) (bool, string) {
    // Parse constraints
    var constraints DigitConstraints
    if constraintsJSON, ok := sessionAttrs["DigitConstraints"]; ok {
        json.Unmarshal([]byte(constraintsJSON), &constraints)
    }

    // Length validation
    if len(value) < constraints.MinDigits {
        return false, fmt.Sprintf("too short (min %d digits)", constraints.MinDigits)
    }
    if len(value) > constraints.MaxDigits {
        return false, fmt.Sprintf("too long (max %d digits)", constraints.MaxDigits)
    }

    // Regex validation
    if constraints.ValidationRegex != "" {
        matched, _ := regexp.MatchString(constraints.ValidationRegex, value)
        if !matched {
            return false, "invalid format"
        }
    }

    // DTMF mapping validation (if exists)
    if mappingsJSON, ok := sessionAttrs["DTMFMappings"]; ok {
        var mappings map[string]string
        json.Unmarshal([]byte(mappingsJSON), &mappings)

        if _, exists := mappings[value]; !exists {
            return false, "invalid selection"
        }
    }

    return true, ""
}

func validateAlphanumeric(value string, sessionAttrs map[string]string) (bool, string) {
    // Add alphanumeric validation logic
    return true, ""
}

func validateYesNo(value string, sessionAttrs map[string]string) (bool, string) {
    // Yes/No validation (Lex handles this with AMAZON.Confirmation)
    return true, ""
}

func main() {
    lambda.Start(handler)
}
```

#### IAM Permissions Required

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:us-east-1:ACCOUNT_ID:log-group:/aws/lambda/dialog-handler:*"
    }
  ]
}
```

---

### Step 5: Create Amazon Connect Contact Flow

**Contact Flow Name:** `iva-call-start`

#### Contact Flow Blocks

1. **Set Contact Attributes**
   - Set `dialogId` = "GR1000" (or dynamic from routing)
   - Set `botId` = "LUXX6ZDDDO"
   - Set `botAliasId` = "TSTALIASID"
   - Set `localeId` = "en_US"
   - Set `sessionId` = `$.ContactId`

2. **Invoke AWS Lambda Function: dialog-initializer**
   - Function: `dialog-initializer`
   - Timeout: 8 seconds
   - Input parameters:
     ```json
     {
       "dialogId": "$.Attributes.dialogId",
       "botId": "$.Attributes.botId",
       "botAliasId": "$.Attributes.botAliasId",
       "localeId": "$.Attributes.localeId",
       "sessionId": "$.Attributes.sessionId"
     }
     ```

3. **Check Contact Attributes**
   - Check: `$.External.success` equals `true`
   - **Success** → Continue to Lex
   - **Failure** → Go to error handler

4. **Get Customer Input (Lex Bot)**
   - Bot: `iva-dialog-bot`
   - Alias: `TSTALIASID`
   - Session attributes: Pass through

5. **Check Contact Attributes (After Lex)**
   - Check: `$.Lex.SessionAttributes.dialogComplete`
   - **true** → Success path (continue to next dialog or end)
   - **Other checks:**
     - `$.Lex.SessionAttributes.transferReason` → Transfer to agent
     - `$.Lex.SessionAttributes.returnToMainMenu` → Transfer to main menu

6. **Disconnect / Hang Up** or continue flow

#### Simplified Contact Flow JSON

See `iva-call-start-complete.json` in the repository for a complete, importable contact flow.

---

## Complete Flow Example: Spanish Language Selection

### Scenario: GR1000 - User Selects Spanish

```
┌─────────────────────────────────────────────────────┐
│           Amazon Connect Contact Flow               │
├─────────────────────────────────────────────────────┤
│                                                     │
│  1. Set Attributes (dialogId="GR1000")              │
│     ↓                                               │
│  2. Invoke dialog-initializer Lambda                │
│     → Query DynamoDB: Get GR1000 config             │
│     → Invoke connect-prompts: Get prompt texts      │
│     → PutSession:                                   │
│         sessionAttributes: {                        │
│           "dialogId": "GR1000",                     │
│           "Intents": "{\"Digit\":{\"Enabled\":true}}",│
│           "prompt_GR1000ini": "Press 1 for...",    │
│           "DTMFMappings": "{\"1\":\"English\",...}" │
│         }                                           │
│         activeContexts: ["digits", "mainmenu"]      │
│         dialogAction: ElicitIntent                  │
│     ← Returns: success=true                         │
│     ↓                                               │
│  3. Get Customer Input (Invoke Lex Bot)             │
│     ↓                                               │
└─────────────────────────────────────────────────────┘
                      ↓
┌─────────────────────────────────────────────────────┐
│                 Amazon Lex Bot                      │
├─────────────────────────────────────────────────────┤
│                                                     │
│  4. Dialog Code Hook Invocation #1 (Initial)        │
│     → dialog-handler receives:                      │
│         invocationSource: "DialogCodeHook"          │
│         intent.name: "Digits" (determined)          │
│         slot: null                                  │
│     → dialog-handler returns:                       │
│         message: "Press 1 for English. Marque..."   │
│         dialogAction: ElicitSlot                    │
│     ↓                                               │
│  5. Lex plays prompt to user                        │
│     "Press 1 for English. Marque dos para español"  │
│     ↓                                               │
│  6. User inputs: "2"                                │
│     ↓                                               │
│  7. Lex fills slot: DigitsCollection = "2"          │
│     Context "digits" active → Digits intent matched │
│     ↓                                               │
│  8. Dialog Code Hook Invocation #2 (Validation)     │
│     → dialog-handler receives:                      │
│         invocationSource: "DialogCodeHook"          │
│         intent.name: "Digits"                       │
│         slot: "2"                                   │
│     → dialog-handler validates:                     │
│         Check "2" against DTMFMappings              │
│         "2" = "Spanish" ✓ Valid                     │
│     → dialog-handler returns:                       │
│         dialogAction: Delegate                      │
│         intent.state: "ReadyForFulfillment"         │
│     ↓                                               │
│  9. Fulfillment Code Hook Invocation                │
│     → dialog-handler receives:                      │
│         invocationSource: "FulfillmentCodeHook"     │
│         intent.state: "ReadyForFulfillment"         │
│     → dialog-handler marks complete:                │
│         sessionAttributes["dialogComplete"] = "true"│
│         sessionAttributes["collected_..."] = "2"    │
│     → dialog-handler returns:                       │
│         dialogAction: Close                         │
│         intent.state: "Fulfilled"                   │
│     ↓                                               │
└─────────────────────────────────────────────────────┘
                      ↓
┌─────────────────────────────────────────────────────┐
│           Amazon Connect Contact Flow               │
├─────────────────────────────────────────────────────┤
│                                                     │
│  10. Check $.Lex.SessionAttributes.dialogComplete   │
│      → "true" → Continue to next step               │
│                                                     │
│  11. Process selection (Spanish selected)           │
│      → Continue with Spanish language prompts       │
│                                                     │
└─────────────────────────────────────────────────────┘
```

---

## Key Architecture Points

### 1. ElicitIntent Pattern

**✅ DO:** Use `ElicitIntent` in PutSession (dialog-initializer)
```go
DialogAction: &ltypes.DialogAction{
    Type: ltypes.DialogActionTypeElicitIntent,
}
// NO Intent field set
```

**❌ DON'T:** Pre-set the Intent in PutSession
```go
Intent: &ltypes.Intent{
    Name: aws.String("Digits"), // ❌ Don't hardcode
}
```

**Why:** ElicitIntent + active contexts allows user flexibility to choose different intents (data collection OR navigation).

### 2. Dialog Code Hook vs Fulfillment Code Hook

**Dialog Code Hook:**
- Invoked: Multiple times during slot collection
- Purpose: Return prompts, validate input, manage retries
- Actions: ElicitSlot, Delegate

**Fulfillment Code Hook:**
- Invoked: Once when all slots filled and validated
- Purpose: Mark dialog complete, store final data
- Actions: Close

**Both are required** for full control over conversation flow and completion.

### 3. Session Attributes Structure

```go
sessionAttributes := map[string]string{
    // Metadata
    "dialogId": "GR1000",
    "Feature": "Greeting",

    // Config (JSON strings)
    "Intents": "{\"Digit\":{\"Enabled\":true},...}",
    "Prompts": "{\"Initial\":\"GR1000ini\",...}",
    "Retries": "{\"NoMatch\":2,...}",

    // Prompt text (pre-loaded)
    "prompt_GR1000ini": "Press 1 for English. Marque dos...",
    "prompt_GR1000nm1": "Sorry, invalid selection...",

    // Runtime state
    "retryCount": "0",
    "validationResult": "valid",
    "dialogComplete": "true",
}
```

### 4. Active Contexts Control Intent Availability

```go
// Data collection intents - short TTL (1 turn)
{Name: "digits", TimeToLive: {TurnsToLive: 1}}

// Global navigation - long TTL (100 turns)
{Name: "help", TimeToLive: {TurnsToLive: 100}}
{Name: "mainmenu", TimeToLive: {TurnsToLive: 100}}
```

Only intents with active contexts can be matched. This enables/disables intents dynamically based on dialog config.

---

## Testing

### Test Case 1: Successful Dialog (GR1000)

**Steps:**
1. Call phone number
2. Wait for prompt: "Press 1 for English. Marque dos para español"
3. Press "2"
4. Verify Spanish language selected
5. Continue with Spanish prompts

**Expected:**
- dialog-initializer loads GR1000 config
- Lex recognizes Digits intent (context active)
- dialog-handler validates "2" as valid
- Session attribute `collected_DigitsCollection` = "2"
- Session attribute `dialogComplete` = "true"

### Test Case 2: Validation Failure with Retry

**Steps:**
1. Call phone number
2. Wait for prompt
3. Press "5" (invalid)
4. Hear retry prompt: "Sorry, invalid selection..."
5. Press "1" (valid)
6. Continue

**Expected:**
- First validation fails
- Retry counter increments
- Retry prompt played
- Second attempt validates successfully

### Test Case 3: Agent Transfer

**Steps:**
1. Call phone number
2. Wait for prompt
3. Say "agent"
4. Verify transfer to agent queue

**Expected:**
- Lex recognizes Agent intent (context active)
- dialog-handler sets `transferReason` = "customer_requested_agent"
- Contact Flow checks attribute and transfers to queue

### Test Case 4: Help Request

**Steps:**
1. Call phone number
2. Wait for prompt
3. Say "help"
4. Hear help message
5. Dialog closes, return to contact flow

**Expected:**
- Lex recognizes Help intent
- dialog-handler returns help prompt
- Dialog completes

---

## Common Issues and Solutions

### Issue: "Lambda function returned error"

**Cause:** dialog-initializer failed to load config or initialize session

**Solution:**
1. Check CloudWatch logs for dialog-initializer
2. Verify DynamoDB table has the dialog config
3. Verify Lambda IAM permissions
4. Check connect-prompts Lambda is deployed

### Issue: "Lex bot not responding"

**Cause:** Bot not properly configured or permissions issue

**Solution:**
1. Verify bot is in AVAILABLE state (not BUILDING)
2. Check bot alias exists
3. Verify Connect has permission to invoke Lex
4. Check dialog-handler Lambda is associated with intents

### Issue: "All inputs go to FallbackIntent"

**Cause:** Active contexts not properly set

**Solution:**
1. Check dialog-initializer successfully called PutSession
2. Verify contexts are being set based on enabled intents
3. Check intent input contexts match context names exactly

### Issue: "Prompts not playing"

**Cause:** Prompts not loaded in session attributes

**Solution:**
1. Verify connect-prompts Lambda is returning prompt text
2. Check session attributes contain `prompt_*` keys
3. Verify dialog-handler is reading correct prompt key

---

## Summary

This implementation guide covers the complete IVA Dialog Framework architecture:

✅ **Three Lambda Functions:**
- dialog-initializer (DynamoDB → connect-prompts → PutSession)
- dialog-handler (Dialog Code Hook + Fulfillment Code Hook)
- connect-prompts (Prompt retrieval)

✅ **Single Lex Bot with Multiple Intents:**
- Context-driven activation
- Both code hooks enabled on each intent
- ElicitIntent pattern (no pre-set intent)

✅ **Configuration-Driven:**
- DynamoDB stores dialog configs
- Runtime behavior controlled by config
- Prompts pre-loaded in session

✅ **Contact Flow Integration:**
- Initialize session via dialog-initializer
- Invoke Lex bot
- Check completion and route accordingly

This architecture provides full flexibility for IVR dialog collection while maintaining clean separation of concerns and configuration-driven design.
