# IVA Dialog Framework Architecture

## Context-Based Intent Activation Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                     Amazon Connect Contact Flow                  │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 1: Invoke Init Lambda                                      │
│  Parameters: DialogModuleId = "DM1001"                          │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Init Lambda (iva-dialog-initializer-pilot)                     │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ 1. Read DM1001 config from DynamoDB                       │  │
│  │    - YesNo: Enabled = true                                │  │
│  │    - Digit: Enabled = false                               │  │
│  │                                                            │  │
│  │ 2. Build activeContexts array:                            │  │
│  │    [{name: "yesno", timeToLive: {turns: 1, seconds: 300}}]│  │
│  │                                                            │  │
│  │ 3. Call Lex PutSession API:                               │  │
│  │    - BotId: NA4X6UXYIB                                    │  │
│  │    - SessionId: ContactId                                 │  │
│  │    - SessionState.activeContexts: ["yesno"]               │  │
│  │    - SessionState.sessionAttributes: {...}                │  │
│  │                                                            │  │
│  │ 4. Return to Connect:                                     │  │
│  │    - DialogModuleId, Prompts, Retries, etc.              │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Amazon Lex V2 Session State (after PutSession)                 │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ Active Contexts: ["yesno"]                                │  │
│  │ Session Attributes: {DialogModuleId: "DM1001", ...}      │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│  Step 2: Connect plays prompt and invokes Lex                   │
│  Prompt: "Is your PIN correct? Say yes or no, or press 1 or 2" │
└─────────────────────────────────────────────────────────────────┘
                              │
                    ┌─────────┴─────────┐
                    │                   │
                    ▼                   ▼
        ┌──────────────────┐  ┌──────────────────┐
        │  Voice Input     │  │  DTMF Input      │
        │  User says "yes" │  │  User presses "1"│
        └──────────────────┘  └──────────────────┘
                    │                   │
                    ▼                   ▼
        ┌──────────────────┐  ┌──────────────────┐
        │  ✅ CORRECT      │  │  ❌ INCORRECT    │
        │  Routes to       │  │  Routes to       │
        │  yesno intent    │  │  digits intent   │
        └──────────────────┘  └──────────────────┘
                    │                   │
                    ▼                   ▼
┌─────────────────────────────────────────────────────────────────┐
│  Code Hook Lambda (iva-dialog-code-hook-pilot)                  │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │ Voice path:                                               │  │
│  │ - Intent: yesno ✅                                        │  │
│  │ - Process confirmation                                    │  │
│  │ - Return success                                          │  │
│  │                                                            │  │
│  │ DTMF path:                                                │  │
│  │ - Intent: digits ❌                                       │  │
│  │ - ERROR: Unexpected intent!                               │  │
│  │ - DialogModuleId says YesNo should be active              │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
                              │
                    ┌─────────┴─────────┐
                    │                   │
                    ▼                   ▼
        ┌──────────────────┐  ┌──────────────────┐
        │  Success         │  │  Error Handler   │
        │  Continue flow   │  │  NoMatchingError │
        └──────────────────┘  └──────────────────┘
```

## The Core Issue

**Expected Behavior:**
- Only "yesno" context is active (set via PutSession)
- BOTH voice and DTMF should route to yesno intent
- digits intent should not be reachable

**Actual Behavior:**
- Voice input correctly respects active contexts
- DTMF input ignores active contexts and routes to digits intent
- This suggests DTMF may bypass context checking

## Key Questions

1. Does Lex honor input contexts for DTMF the same way as voice?
2. Does Connect preprocess DTMF before sending to Lex?
3. How can we ensure DTMF respects the active contexts set via PutSession?
