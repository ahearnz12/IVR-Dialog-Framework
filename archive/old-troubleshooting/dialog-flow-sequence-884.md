# IVA Dialog Framework - Complete Flow Sequence Diagram

**Compatible with Mermaid 8.8.4**

This document shows the complete interaction flow using the GR1000 dialog configuration (Spanish language offer with YesNo intent and zero retries).

## Happy Path Flow

```mermaid
sequenceDiagram
    actor Caller
    participant CF as iva-call-start<br/>Contact Flow
    participant Init as iva-dialog-initializer<br/>Lambda
    participant DDB as DynamoDB<br/>dialog-configs
    participant Lex as Amazon Lex Bot<br/>iva-dialog-bot
    participant Hook as iva-dialog-code-hook<br/>Lambda
    participant Prompts as PromptsModule<br/>(Connect Module)

    Note over CF,Init: 1. Session Initialization
    CF->>Init: Invoke Lambda<br/>{<br/>  dialogId: "GR1000",<br/>  botId: "LUXX6ZDDDO",<br/>  botAliasId: "TSTALIASID",<br/>  localeId: "en_US",<br/>  sessionId: "contact-abc123"<br/>}

    Init->>DDB: GetItem(PK="GR1000")
    DDB-->>Init: Dialog Config:<br/>Feature: "Greeting"<br/>Description: "Spanish Offer"<br/>Intents.YesNo.Enabled: true<br/>Retries.NoMatch: 0<br/>Retries.NoInput: 0<br/>Prompts.Initial: "GR1000ini"

    Init->>Init: Unmarshall & Prepare<br/>const config = unmarshall(item)<br/>sessionAttributes = {<br/>  dialogId: "GR1000",<br/>  Intents: JSON.stringify({<br/>    YesNo: {Enabled: true},<br/>    Help: {Enabled: false},<br/>    ...<br/>  }),<br/>  Prompts: JSON.stringify({<br/>    Initial: "GR1000ini"<br/>  }),<br/>  Retries: JSON.stringify({<br/>    NoMatch: 0, NoInput: 0<br/>  })<br/>}

    Init->>Lex: PutSession API<br/>PUT /bots/{botId}/botAliases/{aliasId}/<br/>botLocales/{localeId}/sessions/{sessionId}<br/><br/>Body: {<br/>  sessionState: {<br/>    sessionAttributes: {...},<br/>    dialogAction: {type: "ElicitIntent"}<br/>  }<br/>}

    Lex-->>Init: 200 OK - Session created
    Init-->>CF: {<br/>  success: true,<br/>  sessionInitialized: true,<br/>  dialogId: "GR1000"<br/>}

    Note over CF,Lex: 2. Initial Bot Invocation
    CF->>Caller: Play welcome message<br/>(optional pre-bot audio)
    CF->>Lex: StartConversation<br/>sessionId: "contact-abc123"<br/>(session pre-loaded with config)

    Lex->>Hook: DialogCodeHook Invocation<br/>{<br/>  invocationSource: "DialogCodeHook",<br/>  inputMode: "Text",<br/>  sessionState: {<br/>    sessionAttributes: {<br/>      dialogId: "GR1000",<br/>      Intents: "{...}",<br/>      Prompts: "{...}",<br/>      Retries: "{...}"<br/>    },<br/>    intent: {<br/>      name: null,<br/>      state: null<br/>    }<br/>  }<br/>}

    Hook->>Hook: Parse Configuration<br/>const config = {<br/>  dialogId: attrs.dialogId,<br/>  Intents: JSON.parse(attrs.Intents),<br/>  Prompts: JSON.parse(attrs.Prompts),<br/>  Retries: JSON.parse(attrs.Retries)<br/>}

    Hook->>Hook: Set Active Contexts<br/>activeContexts = []<br/>if (config.Intents.YesNo.Enabled)<br/>  activeContexts.push({<br/>    name: "yesno",<br/>    timeToLive: {turnsToLive: 1}<br/>  })

    Hook->>Hook: Determine Initial Prompt<br/>retryCount = 0<br/>nextPromptId = config.Prompts.Initial<br/>// "GR1000ini"

    Hook-->>Lex: ElicitIntent Response<br/>{<br/>  sessionState: {<br/>    dialogAction: {type: "ElicitIntent"},<br/>    activeContexts: [{name: "yesno"}],<br/>    sessionAttributes: {<br/>      ...config,<br/>      nextPromptId: "GR1000ini",<br/>      retryCount: "0"<br/>    }<br/>  }<br/>}

    Lex-->>CF: Session updated<br/>nextPromptId: "GR1000ini"

    Note over CF,Prompts: 3. Prompt Retrieval & Playback
    CF->>Prompts: GetPrompt("GR1000ini")
    Prompts-->>CF: Audio/SSML:<br/>"Welcome! Para Español, oprima 1"
    CF->>Caller: Play audio prompt

    Note over Caller,Lex: 4. User Response
    Caller->>CF: DTMF: "1"<br/>(or Speech: "Yes" / "Si")

    CF->>Lex: RecognizeUtterance<br/>inputMode: "DTMF"<br/>input: "1"<br/>sessionId: "contact-abc123"

    Note over Lex: 5. Intent Recognition
    Lex->>Lex: Match against active contexts<br/>✓ "yesno" context is active<br/>✓ YesNo intent has inputContext: "yesno"<br/>→ Match to YesNo intent

    Lex->>Lex: Fill Slot<br/>YesNoCollection.value.interpretedValue = "Confirmed"<br/>(DTMF "1" mapped to "Yes")

    Lex->>Hook: DialogCodeHook (Validation)<br/>{<br/>  invocationSource: "DialogCodeHook",<br/>  inputMode: "DTMF",<br/>  sessionState: {<br/>    intent: {<br/>      name: "YesNo",<br/>      state: "ReadyForFulfillment",<br/>      slots: {<br/>        YesNoCollection: {<br/>          value: {<br/>            interpretedValue: "Confirmed",<br/>            originalValue: "1"<br/>          }<br/>        }<br/>      }<br/>    },<br/>    sessionAttributes: {...config...}<br/>  }<br/>}

    Note over Hook: 6. Validation & Success
    Hook->>Hook: Validate Input<br/>slotValue = "Confirmed"<br/>// YesNo has minimal validation<br/>validationResult = {valid: true}

    Hook->>Hook: Store Result<br/>sessionAttributes["GR1000_value"] = "Confirmed"<br/>sessionAttributes["GR1000_complete"] = "true"<br/>sessionAttributes["GR1000_timestamp"] = ISO8601

    Hook->>Hook: Determine Completion Prompt<br/>// No completion prompt in config<br/>nextPromptId = null

    Hook-->>Lex: Close Dialog (Fulfilled)<br/>{<br/>  sessionState: {<br/>    dialogAction: {type: "Close"},<br/>    intent: {<br/>      name: "YesNo",<br/>      state: "Fulfilled"<br/>    },<br/>    sessionAttributes: {<br/>      dialogId: "GR1000",<br/>      GR1000_value: "Confirmed",<br/>      GR1000_complete: "true",<br/>      GR1000_timestamp: "2025-01-05T10:30:00Z"<br/>    }<br/>  }<br/>}

    Lex-->>CF: Dialog Fulfilled<br/>sessionAttributes available

    Note over CF: 7. Continue Flow
    CF->>CF: Check session attributes<br/>if (GR1000_value === "Confirmed")<br/>  → Route to Spanish flow<br/>else<br/>  → Continue in English

    CF->>Caller: Continue in Spanish experience...
```

## Flow Breakdown (7 Phases)

### Phase 1: Session Initialization
- iva-call-start contact flow invokes `iva-dialog-initializer` Lambda with dialogId and session details
- Initializer queries DynamoDB: `GetItem(dialogId="GR1000")`
- Receives config with zero retries: `{NoMatch: 0, NoInput: 0}`
- Unmarshalls DynamoDB JSON and prepares session attributes
- Calls Lex V2 `PutSession` API to pre-load session with all config data
- Returns success to iva-call-start contact flow

### Phase 2: Initial Bot Invocation
- iva-call-start contact flow invokes Lex bot with sessionId
- Lex session already contains full dialog configuration
- No config data needs to be passed from contact flow
- Lex immediately triggers code hook for initial response

### Phase 3: Prompt Retrieval & Playback
- Code hook parses config from session attributes
- Sets active contexts: `["yesno"]` (only YesNo intent enabled)
- Determines initial prompt: `nextPromptId = "GR1000ini"`
- Returns `ElicitIntent` response to Lex
- iva-call-start contact flow retrieves prompt from PromptsModule (Connect module that takes promptId and returns audio/SSML)
- Plays audio: "Welcome! Para Español, oprima 1"

### Phase 4: User Response
- Caller provides input via DTMF ("1") or Speech ("Yes"/"Si")
- iva-call-start contact flow sends input to Lex via `RecognizeUtterance`
- Input mode captured: DTMF or Speech

### Phase 5: Intent Recognition
- Lex matches input against active contexts
- Only YesNo intent available (yesno context active)
- Slot filled: `YesNoCollection.value = "Confirmed"`
- Intent state: `ReadyForFulfillment`
- Lex triggers code hook for validation

### Phase 6: Validation & Success
- Code hook validates slot value (minimal for YesNo)
- Stores result in session: `GR1000_value = "Confirmed"`
- Marks dialog complete: `GR1000_complete = "true"`
- Adds timestamp for audit trail
- Returns `Close` dialog action with `Fulfilled` state

### Phase 7: Continue Flow
- iva-call-start contact flow receives fulfilled dialog with session attributes
- Checks `GR1000_value` to determine routing
- Routes caller to Spanish experience if Confirmed
- Continues normal IVR flow with collected data

## Key Implementation Details

### Zero Retries Configuration (GR1000)
- `Retries.NoMatch = 0` - No retry on validation failure
- `Retries.NoInput = 0` - No retry on timeout
- Simple yes/no decision - failure would route to fallback immediately

### Session Attribute Management
- Config loaded once via `PutSession` (iva-dialog-initializer)
- Config persists throughout conversation (no re-query)
- Validated data stored with `{dialogId}_value` pattern
- Completion tracked with `{dialogId}_complete` flag

### Context-Driven Intent Activation
- Only intents with matching active contexts can be recognized
- Code hook sets contexts based on `Intents.{IntentName}.Enabled`
- Prevents unintended intent recognition
- Enables dynamic intent activation per dialog step

### Benefits of Two-Lambda Architecture
- ✅ **Separation of Concerns**: Config loading vs. dialog processing
- ✅ **Single DDB Query**: One query per dialog via initializer
- ✅ **No DDB in Code Hook**: Cleaner, faster conversation processing
- ✅ **Session Persistence**: Config lives in Lex session
- ✅ **Error Isolation**: Init failures don't affect active conversations
- ✅ **Performance**: Code hook executes faster without DDB latency

## Related Documentation
- [CLAUDE.md](./CLAUDE.md) - Complete architecture documentation
- [IVA Dialog Code Hook Architecture](./iva-dialog-code-hook-architecture.md) - Lambda implementation structure
- [IVA-Dialog-Framework.md](./IVA-Dialog-Framework.md) - Design specification
- [dialog_configs.json](./dialog_configs.json) - DynamoDB schema
- [results (2).csv](./results%20(2).csv) - Sample GR1000 data
