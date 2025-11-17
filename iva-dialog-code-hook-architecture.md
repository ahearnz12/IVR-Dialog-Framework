# IVA Dialog Code Hook Lambda - Architecture & Design

This document provides the recommended architecture and implementation structure for the `iva-dialog-code-hook` Lambda function.

## Table of Contents

1. [Overview](#overview)
2. [Recommended Structure](#recommended-structure)
3. [Architecture Rationale](#architecture-rationale)
4. [Module Responsibilities](#module-responsibilities)
5. [Sample Implementations](#sample-implementations)
6. [Testing Strategy](#testing-strategy)
7. [Alternative Approaches](#alternative-approaches)

---

## Overview

The `iva-dialog-code-hook` Lambda function is invoked by Amazon Lex during dialog interactions to:
- Parse dialog configuration from session attributes
- Set active contexts based on enabled intents
- Validate user input against constraints
- Manage retry logic for failed inputs
- Determine appropriate prompts to play
- Store validated results in session attributes
- Handle global navigation (Agent, Help, MainMenu)

**Key Design Principle:** Use a **modular, handler-based architecture** with shared utilities to minimize code duplication while maintaining flexibility.

---

## Recommended Structure

```
iva-dialog-code-hook/
├── index.js                          # Main Lambda handler entry point
├── package.json
├── config/
│   └── parser.js                     # Parse session attributes to config object
├── handlers/
│   ├── index.js                      # Intent router
│   ├── dataCollection.js             # Unified handler for Digits, Alphanumeric, YesNo
│   ├── navigation.js                 # Handler for Agent, Help, MainMenu
│   └── fallback.js                   # Handler for FallbackIntent
├── validators/
│   ├── index.js                      # Validator factory
│   ├── digitValidator.js             # Digit-specific validation
│   ├── alphanumericValidator.js      # Alphanumeric validation
│   └── yesnoValidator.js             # YesNo validation (minimal)
├── services/
│   ├── contextManager.js             # Set active contexts based on config
│   ├── retryManager.js               # Retry count tracking and limit checking
│   ├── promptSelector.js             # Determine which promptId to return
│   └── sessionStore.js               # Store validated data in session attributes
└── utils/
    ├── lexResponse.js                # Build Lex V2 response objects
    └── logger.js                     # Structured logging
```

---

## Architecture Rationale

### 1. Unified Data Collection Handler

**Pattern Recognition:**
All three data collection intents (Digits, Alphanumeric, YesNo) follow the **identical pattern**:
1. Parse config from session
2. Validate slot value
3. Check retry limits
4. Store result or retry with appropriate prompt
5. Return response to Lex

**Implementation:**
- Single `dataCollection.js` handler for all three intents
- Validation logic delegated to intent-specific validators
- Common retry and prompt logic shared

**Benefits:**
- Eliminates code duplication (3 handlers → 1 handler + 3 validators)
- Enforces consistent behavior across data collection intents
- Easy to add new data collection intents (just add validator)
- Single place to update retry/error handling logic

### 2. Intent-Specific Validators

Each data collection intent has **unique validation rules**:

| Intent | Validation Rules |
|--------|-----------------|
| **Digits** | MinDigits, MaxDigits, ValidationRegex from `DigitConstraints` |
| **Alphanumeric** | MinLength, MaxLength, ValidationRegex from `AlphaConstraints` |
| **YesNo** | Minimal validation (confirmation value only) |

**Implementation:**
- Separate validator class per intent
- Validator factory creates appropriate validator based on intent name
- Validators are stateless and easily unit testable

**Benefits:**
- Single Responsibility Principle
- Easy to extend with business rules (e.g., Luhn algorithm for card numbers)
- Independent unit testing of validation logic
- Can add custom validators without touching handlers

### 3. Shared Navigation Handler

Agent, Help, MainMenu intents have **identical behavior**:
1. No slots to validate
2. No retry logic needed
3. Immediately close dialog with Fulfilled state
4. Store navigation intent in session for Contact Flow routing

**Implementation:**
- Single `navigation.js` handler for all navigation intents
- Simple logic: store intent name and close dialog

**Benefits:**
- Zero duplication for three identical intents
- Consistent navigation behavior
- Easy to add new navigation intents (RepStrategy, WaitAndContinue)

### 4. Shared Services Layer

Common operations used across all handlers:

| Service | Purpose |
|---------|---------|
| **contextManager** | Sets active contexts based on `config.Intents.*.Enabled` flags |
| **retryManager** | Tracks retry counts, checks against `config.Retries.*` limits |
| **promptSelector** | Determines Initial/NoMatch1/NoMatch2/NoInput1/NoInput2 prompts |
| **sessionStore** | Stores `{dialogId}_value`, `{dialogId}_complete`, `{dialogId}_timestamp` |

**Benefits:**
- Single source of truth for common operations
- Easily testable in isolation
- Configuration-driven behavior
- Consistent session attribute naming

---

## Module Responsibilities

### index.js (Main Entry Point)

**Purpose:** Lambda entry point and top-level error handling

**Responsibilities:**
- Parse dialog config from session attributes
- Route event to appropriate handler
- Catch and handle unhandled errors
- Log events and responses

```javascript
const { parseConfig } = require('./config/parser');
const intentRouter = require('./handlers');
const { logEvent } = require('./utils/logger');

exports.handler = async (event) => {
  try {
    logEvent('LexEvent', event);

    // Parse dialog config from session attributes
    const config = parseConfig(event.sessionState.sessionAttributes);

    // Route to appropriate handler
    const response = await intentRouter(event, config);

    logEvent('LexResponse', response);
    return response;

  } catch (error) {
    console.error('Lambda error:', error);

    // Return error response to close conversation
    return {
      sessionState: {
        dialogAction: { type: 'Close' },
        intent: {
          name: event.sessionState?.intent?.name || 'FallbackIntent',
          state: 'Failed'
        }
      }
    };
  }
};
```

---

### config/parser.js

**Purpose:** Parse session attributes into structured config object

**Responsibilities:**
- Extract session attributes from Lex event
- Parse JSON-encoded strings (Intents, Prompts, Retries, etc.)
- Convert boolean strings to actual booleans
- Provide default values for missing fields

```javascript
exports.parseConfig = (sessionAttributes) => {
  if (!sessionAttributes) {
    throw new Error('No session attributes provided');
  }

  return {
    dialogId: sessionAttributes.dialogId,
    BargeIn: sessionAttributes.BargeIn === 'true',
    Feature: sessionAttributes.Feature,
    Description: sessionAttributes.Description,
    Intents: JSON.parse(sessionAttributes.Intents || '{}'),
    Prompts: JSON.parse(sessionAttributes.Prompts || '{}'),
    Retries: JSON.parse(sessionAttributes.Retries || '{"NoMatch":0,"NoInput":0}'),
    Timeouts: JSON.parse(sessionAttributes.Timeouts || '{}'),
    DigitConstraints: sessionAttributes.DigitConstraints
      ? JSON.parse(sessionAttributes.DigitConstraints)
      : null,
    AlphaConstraints: sessionAttributes.AlphaConstraints
      ? JSON.parse(sessionAttributes.AlphaConstraints)
      : null,
    DTMFMappings: sessionAttributes.DTMFMappings
      ? JSON.parse(sessionAttributes.DTMFMappings)
      : null,
    Logging: sessionAttributes.Logging
      ? JSON.parse(sessionAttributes.Logging)
      : null,
    Confirmation: sessionAttributes.Confirmation
      ? JSON.parse(sessionAttributes.Confirmation)
      : null
  };
};
```

---

### handlers/index.js (Intent Router)

**Purpose:** Route Lex events to appropriate handler based on intent and invocation source

**Responsibilities:**
- Handle initial invocation (no intent selected yet)
- Set active contexts on initial invocation
- Route to data collection handler for Digits/Alphanumeric/YesNo
- Route to navigation handler for Agent/Help/MainMenu
- Route to fallback handler for unrecognized input

```javascript
const dataCollectionHandler = require('./dataCollection');
const navigationHandler = require('./navigation');
const fallbackHandler = require('./fallback');
const { setActiveContexts } = require('../services/contextManager');

module.exports = async (event, config) => {
  const { invocationSource, sessionState } = event;
  const intentName = sessionState.intent?.name;

  // Initial invocation - set contexts and prompt for input
  if (!intentName || sessionState.intent.state === null) {
    const activeContexts = setActiveContexts(config);
    const { getInitialPrompt } = require('../services/promptSelector');

    return {
      sessionState: {
        dialogAction: { type: 'ElicitIntent' },
        activeContexts,
        sessionAttributes: {
          ...sessionState.sessionAttributes,
          nextPromptId: getInitialPrompt(config),
          retryCount: '0'
        }
      }
    };
  }

  // Route based on intent type
  switch (intentName) {
    case 'Digits':
    case 'Alphanumeric':
    case 'YesNo':
      return dataCollectionHandler(event, config);

    case 'Agent':
    case 'Help':
    case 'MainMenu':
      return navigationHandler(event, config);

    case 'FallbackIntent':
    default:
      return fallbackHandler(event, config);
  }
};
```

---

### handlers/dataCollection.js

**Purpose:** Handle all data collection intents (Digits, Alphanumeric, YesNo)

**Responsibilities:**
- Extract slot value from Lex event
- Validate slot value using appropriate validator
- Handle NoInput scenario (no slot value provided)
- Handle NoMatch scenario (validation failed)
- Check retry limits
- Store validated result on success
- Return appropriate Lex response

```javascript
const { getValidator } = require('../validators');
const { checkRetryLimit, incrementRetry } = require('../services/retryManager');
const { selectPrompt } = require('../services/promptSelector');
const { storeDialogResult } = require('../services/sessionStore');
const { buildCloseResponse, buildElicitIntentResponse } = require('../utils/lexResponse');

module.exports = async (event, config) => {
  const { sessionState } = event;
  const intentName = sessionState.intent.name;
  const slots = sessionState.intent.slots;

  // Get slot value based on intent (slot name is {IntentName}Collection)
  const slotName = `${intentName}Collection`;
  const slotValue = slots[slotName]?.value?.interpretedValue;

  if (!slotValue) {
    // No input received - handle NoInput retry
    return handleNoInput(event, config);
  }

  // Validate slot value using intent-specific validator
  const validator = getValidator(intentName, config);
  const validationResult = validator.validate(slotValue);

  if (!validationResult.valid) {
    // Validation failed - handle NoMatch retry
    return handleNoMatch(event, config, validationResult.message);
  }

  // Validation succeeded - store result and close dialog
  const updatedAttributes = storeDialogResult(
    sessionState.sessionAttributes,
    config.dialogId,
    slotValue
  );

  return buildCloseResponse({
    intentName,
    state: 'Fulfilled',
    sessionAttributes: updatedAttributes
  });
};

function handleNoMatch(event, config, errorMessage) {
  const { sessionState } = event;
  const retryCount = parseInt(sessionState.sessionAttributes.retryCount || '0');

  if (checkRetryLimit(retryCount, config.Retries.NoMatch)) {
    // Max retries exceeded - close with failed state
    return buildCloseResponse({
      intentName: sessionState.intent.name,
      state: 'Failed',
      sessionAttributes: {
        ...sessionState.sessionAttributes,
        errorReason: 'MaxRetriesExceeded',
        errorType: 'NoMatch'
      }
    });
  }

  // Retry - return appropriate NoMatch prompt
  const nextPromptId = selectPrompt(config, 'NoMatch', retryCount + 1);
  const updatedAttributes = incrementRetry(sessionState.sessionAttributes);

  return buildElicitIntentResponse({
    activeContexts: sessionState.activeContexts,
    sessionAttributes: {
      ...updatedAttributes,
      nextPromptId,
      lastError: errorMessage
    }
  });
}

function handleNoInput(event, config) {
  const { sessionState } = event;
  const retryCount = parseInt(sessionState.sessionAttributes.retryCount || '0');

  if (checkRetryLimit(retryCount, config.Retries.NoInput)) {
    // Max retries exceeded - close with failed state
    return buildCloseResponse({
      intentName: sessionState.intent.name,
      state: 'Failed',
      sessionAttributes: {
        ...sessionState.sessionAttributes,
        errorReason: 'MaxRetriesExceeded',
        errorType: 'NoInput'
      }
    });
  }

  // Retry - return appropriate NoInput prompt
  const nextPromptId = selectPrompt(config, 'NoInput', retryCount + 1);
  const updatedAttributes = incrementRetry(sessionState.sessionAttributes);

  return buildElicitIntentResponse({
    activeContexts: sessionState.activeContexts,
    sessionAttributes: {
      ...updatedAttributes,
      nextPromptId
    }
  });
}
```

---

### handlers/navigation.js

**Purpose:** Handle all global navigation intents (Agent, Help, MainMenu)

**Responsibilities:**
- Store navigation intent in session for Contact Flow routing
- Add timestamp for audit trail
- Close dialog immediately with Fulfilled state

```javascript
const { buildCloseResponse } = require('../utils/lexResponse');

module.exports = async (event, config) => {
  const { sessionState } = event;
  const intentName = sessionState.intent.name;

  // Store navigation intent in session for Contact Flow routing
  const updatedAttributes = {
    ...sessionState.sessionAttributes,
    navigationIntent: intentName,
    navigationTimestamp: new Date().toISOString()
  };

  // Close dialog and return to Contact Flow
  return buildCloseResponse({
    intentName,
    state: 'Fulfilled',
    sessionAttributes: updatedAttributes
  });
};
```

---

### handlers/fallback.js

**Purpose:** Handle FallbackIntent (unrecognized input)

**Responsibilities:**
- Log unrecognized input for analysis
- Close dialog with Failed state
- Store fallback information for Contact Flow

```javascript
const { buildCloseResponse } = require('../utils/lexResponse');

module.exports = async (event, config) => {
  const { sessionState, inputTranscript } = event;

  console.log('FallbackIntent triggered', {
    dialogId: config.dialogId,
    inputTranscript,
    sessionId: sessionState.sessionId
  });

  // Store fallback information in session
  const updatedAttributes = {
    ...sessionState.sessionAttributes,
    fallbackReason: 'UnrecognizedInput',
    fallbackInput: inputTranscript,
    fallbackTimestamp: new Date().toISOString()
  };

  // Close dialog with Failed state
  return buildCloseResponse({
    intentName: 'FallbackIntent',
    state: 'Failed',
    sessionAttributes: updatedAttributes
  });
};
```

---

### validators/index.js (Validator Factory)

**Purpose:** Create appropriate validator based on intent name

```javascript
const DigitValidator = require('./digitValidator');
const AlphanumericValidator = require('./alphanumericValidator');
const YesNoValidator = require('./yesnoValidator');

exports.getValidator = (intentName, config) => {
  switch (intentName) {
    case 'Digits':
      return new DigitValidator(config.DigitConstraints);
    case 'Alphanumeric':
      return new AlphanumericValidator(config.AlphaConstraints);
    case 'YesNo':
      return new YesNoValidator();
    default:
      throw new Error(`No validator available for intent: ${intentName}`);
  }
};
```

---

### validators/digitValidator.js

**Purpose:** Validate digit input against constraints

**Validation Rules:**
- MinDigits constraint
- MaxDigits constraint
- ValidationRegex (if provided)

```javascript
module.exports = class DigitValidator {
  constructor(constraints) {
    this.minDigits = constraints?.MinDigits || 0;
    this.maxDigits = constraints?.MaxDigits || 99;
    this.validationRegex = constraints?.ValidationRegex
      ? new RegExp(constraints.ValidationRegex)
      : null;
  }

  validate(value) {
    const digits = value.toString();

    // Check minimum length
    if (digits.length < this.minDigits) {
      return {
        valid: false,
        message: `Input too short. Minimum ${this.minDigits} digits required.`
      };
    }

    // Check maximum length
    if (digits.length > this.maxDigits) {
      return {
        valid: false,
        message: `Input too long. Maximum ${this.maxDigits} digits allowed.`
      };
    }

    // Check regex pattern if provided
    if (this.validationRegex && !this.validationRegex.test(digits)) {
      return {
        valid: false,
        message: 'Input format is invalid.'
      };
    }

    return { valid: true };
  }
};
```

---

### validators/alphanumericValidator.js

**Purpose:** Validate alphanumeric input against constraints

**Validation Rules:**
- MinLength constraint
- MaxLength constraint
- ValidationRegex (if provided)

```javascript
module.exports = class AlphanumericValidator {
  constructor(constraints) {
    this.minLength = constraints?.MinLength || 0;
    this.maxLength = constraints?.MaxLength || 100;
    this.validationRegex = constraints?.ValidationRegex
      ? new RegExp(constraints.ValidationRegex)
      : null;
  }

  validate(value) {
    const input = value.toString();

    // Check minimum length
    if (input.length < this.minLength) {
      return {
        valid: false,
        message: `Input too short. Minimum ${this.minLength} characters required.`
      };
    }

    // Check maximum length
    if (input.length > this.maxLength) {
      return {
        valid: false,
        message: `Input too long. Maximum ${this.maxLength} characters allowed.`
      };
    }

    // Check regex pattern if provided
    if (this.validationRegex && !this.validationRegex.test(input)) {
      return {
        valid: false,
        message: 'Input format is invalid.'
      };
    }

    return { valid: true };
  }
};
```

---

### validators/yesnoValidator.js

**Purpose:** Validate yes/no confirmation (minimal validation)

**Validation Rules:**
- Accept standard AMAZON.Confirmation values

```javascript
module.exports = class YesNoValidator {
  validate(value) {
    // AMAZON.Confirmation slot type already provides interpreted values
    // Valid values: "Confirmed", "Denied"
    const validValues = ['Confirmed', 'Denied'];

    if (!validValues.includes(value)) {
      return {
        valid: false,
        message: 'Invalid confirmation value.'
      };
    }

    return { valid: true };
  }
};
```

---

### services/contextManager.js

**Purpose:** Set active contexts based on enabled intents in config

**Responsibilities:**
- Create context objects for enabled data collection intents
- Create context objects for enabled global navigation intents
- Set appropriate timeToLive (turnsToLive: 1)

```javascript
exports.setActiveContexts = (config) => {
  const activeContexts = [];

  // Add data collection intent contexts
  if (config.Intents.Digit?.Enabled) {
    activeContexts.push({
      name: 'digits',
      timeToLive: { turnsToLive: 1 }
    });
  }

  if (config.Intents.Alphanumeric?.Enabled) {
    activeContexts.push({
      name: 'alphanumeric',
      timeToLive: { turnsToLive: 1 }
    });
  }

  if (config.Intents.YesNo?.Enabled) {
    activeContexts.push({
      name: 'yesno',
      timeToLive: { turnsToLive: 1 }
    });
  }

  // Add global navigation contexts
  if (config.Intents.Help?.Enabled) {
    activeContexts.push({
      name: 'help',
      timeToLive: { turnsToLive: 1 }
    });
  }

  if (config.Intents.MainMenu?.Enabled) {
    activeContexts.push({
      name: 'mainmenu',
      timeToLive: { turnsToLive: 1 }
    });
  }

  if (config.Intents.Agent?.Enabled) {
    activeContexts.push({
      name: 'agent',
      timeToLive: { turnsToLive: 1 }
    });
  }

  return activeContexts;
};
```

---

### services/retryManager.js

**Purpose:** Manage retry counting and limit checking

**Responsibilities:**
- Check if retry limit has been reached
- Increment retry count in session attributes

```javascript
exports.checkRetryLimit = (currentRetryCount, maxRetries) => {
  // Returns true if limit reached, false if more retries available
  return currentRetryCount >= maxRetries;
};

exports.incrementRetry = (sessionAttributes) => {
  const currentCount = parseInt(sessionAttributes.retryCount || '0');

  return {
    ...sessionAttributes,
    retryCount: (currentCount + 1).toString()
  };
};

exports.resetRetryCount = (sessionAttributes) => {
  return {
    ...sessionAttributes,
    retryCount: '0'
  };
};
```

---

### services/promptSelector.js

**Purpose:** Determine which promptId to return based on scenario

**Responsibilities:**
- Return initial prompt on first interaction
- Select appropriate NoMatch/NoInput prompt based on retry number
- Handle missing prompt configurations gracefully

```javascript
exports.getInitialPrompt = (config) => {
  return config.Prompts.Initial;
};

exports.selectPrompt = (config, errorType, retryNumber) => {
  // errorType: 'NoMatch' or 'NoInput'
  // retryNumber: 1, 2, 3, etc.

  const promptKey = `${errorType}${retryNumber}`;

  // Return specific retry prompt if available, otherwise fallback to Initial
  return config.Prompts[promptKey] || config.Prompts.Initial;
};

exports.getConfirmationPrompt = (config) => {
  return config.Prompts.Confirmation || null;
};

exports.getHelpPrompt = (config) => {
  return config.Prompts.Help || null;
};
```

---

### services/sessionStore.js

**Purpose:** Store validated dialog results in session attributes

**Responsibilities:**
- Store collected value with `{dialogId}_value` pattern
- Mark dialog as complete with `{dialogId}_complete` flag
- Add timestamp for audit trail

```javascript
exports.storeDialogResult = (sessionAttributes, dialogId, value) => {
  return {
    ...sessionAttributes,
    [`${dialogId}_value`]: value,
    [`${dialogId}_complete`]: 'true',
    [`${dialogId}_timestamp`]: new Date().toISOString()
  };
};

exports.getDialogResult = (sessionAttributes, dialogId) => {
  return {
    value: sessionAttributes[`${dialogId}_value`],
    complete: sessionAttributes[`${dialogId}_complete`] === 'true',
    timestamp: sessionAttributes[`${dialogId}_timestamp`]
  };
};
```

---

### utils/lexResponse.js

**Purpose:** Build standardized Lex V2 response objects

**Responsibilities:**
- Build Close dialog response
- Build ElicitIntent response
- Ensure consistent response format

```javascript
exports.buildCloseResponse = ({ intentName, state, sessionAttributes }) => {
  return {
    sessionState: {
      dialogAction: {
        type: 'Close'
      },
      intent: {
        name: intentName,
        state: state // 'Fulfilled' or 'Failed'
      },
      sessionAttributes: sessionAttributes || {}
    }
  };
};

exports.buildElicitIntentResponse = ({ activeContexts, sessionAttributes }) => {
  return {
    sessionState: {
      dialogAction: {
        type: 'ElicitIntent'
      },
      activeContexts: activeContexts || [],
      sessionAttributes: sessionAttributes || {}
    }
  };
};
```

---

### utils/logger.js

**Purpose:** Structured logging for debugging and monitoring

**Responsibilities:**
- Log Lex events with context
- Log validation failures
- Log retry attempts
- Sanitize sensitive data (PINs, SSNs, etc.)

```javascript
const SENSITIVE_PATTERNS = ['pin', 'ssn', 'password', 'cardnumber'];

function sanitize(obj, depth = 0) {
  if (depth > 5) return '[Max Depth]';
  if (obj === null || obj === undefined) return obj;
  if (typeof obj !== 'object') return obj;

  const sanitized = Array.isArray(obj) ? [] : {};

  for (const [key, value] of Object.entries(obj)) {
    const lowerKey = key.toLowerCase();

    // Check if key contains sensitive pattern
    if (SENSITIVE_PATTERNS.some(pattern => lowerKey.includes(pattern))) {
      sanitized[key] = '[REDACTED]';
    } else if (typeof value === 'object') {
      sanitized[key] = sanitize(value, depth + 1);
    } else {
      sanitized[key] = value;
    }
  }

  return sanitized;
}

exports.logEvent = (eventType, data) => {
  console.log(JSON.stringify({
    timestamp: new Date().toISOString(),
    eventType,
    data: sanitize(data)
  }));
};

exports.logValidationFailure = (intentName, errorMessage, retryCount) => {
  console.log(JSON.stringify({
    timestamp: new Date().toISOString(),
    eventType: 'ValidationFailure',
    intentName,
    errorMessage,
    retryCount
  }));
};
```

---

## Sample Implementations

### Complete Flow Example: PIN Collection

**Scenario:** User enters 4-digit PIN via DTMF

**Dialog Config (DM1000):**
```json
{
  "dialogId": "DM1000",
  "Intents": {
    "Digit": { "Enabled": true }
  },
  "DigitConstraints": {
    "MinDigits": 4,
    "MaxDigits": 4,
    "ValidationRegex": "^[0-9]{4}$"
  },
  "Retries": {
    "NoMatch": 2,
    "NoInput": 2
  },
  "Prompts": {
    "Initial": "DM1000ini",
    "NoMatch1": "DM1000nm1",
    "NoMatch2": "DM1000nm2",
    "NoInput1": "DM1000ni1",
    "NoInput2": "DM1000ni2"
  }
}
```

**Flow:**

1. **Initial Invocation (No Intent)**
   - Router detects no intent selected
   - Sets active contexts: `[{name: 'digits', turnsToLive: 1}]`
   - Returns `ElicitIntent` with `nextPromptId: "DM1000ini"`
   - iva-call-start contact flow plays prompt: "Please enter your 4-digit PIN"

2. **User Input: "1234" (DTMF)**
   - Lex recognizes Digits intent (digits context active)
   - Fills slot: `DigitsCollection.value = "1234"`
   - Invokes code hook with `ReadyForFulfillment`
   - dataCollection handler validates: ✓ 4 digits, matches regex
   - Stores result: `DM1000_value = "1234"`, `DM1000_complete = "true"`
   - Returns `Close` with `Fulfilled` state
   - iva-call-start contact flow continues with PIN validated

3. **Alternative: User Input "12" (Invalid)**
   - Validation fails: "Input too short. Minimum 4 digits required."
   - retryCount = 0, maxRetries = 2 → retry available
   - Returns `ElicitIntent` with `nextPromptId: "DM1000nm1"`, `retryCount: "1"`
   - iva-call-start contact flow plays: "I didn't get that. Please enter your 4-digit PIN."

---

## Testing Strategy

### Unit Tests

**Validators:**
```javascript
describe('DigitValidator', () => {
  test('validates correct PIN', () => {
    const validator = new DigitValidator({ MinDigits: 4, MaxDigits: 4 });
    expect(validator.validate('1234')).toEqual({ valid: true });
  });

  test('rejects short PIN', () => {
    const validator = new DigitValidator({ MinDigits: 4, MaxDigits: 4 });
    const result = validator.validate('12');
    expect(result.valid).toBe(false);
    expect(result.message).toContain('too short');
  });
});
```

**Services:**
```javascript
describe('retryManager', () => {
  test('detects retry limit reached', () => {
    expect(retryManager.checkRetryLimit(2, 2)).toBe(true);
  });

  test('allows retry when under limit', () => {
    expect(retryManager.checkRetryLimit(1, 2)).toBe(false);
  });
});
```

### Integration Tests

**Handler Tests:**
```javascript
describe('dataCollection handler', () => {
  test('handles successful digit collection', async () => {
    const event = {
      sessionState: {
        intent: { name: 'Digits', slots: { DigitsCollection: { value: { interpretedValue: '1234' } } } },
        sessionAttributes: { dialogId: 'DM1000', retryCount: '0', /* ... */ }
      }
    };

    const config = {
      dialogId: 'DM1000',
      DigitConstraints: { MinDigits: 4, MaxDigits: 4 },
      Retries: { NoMatch: 2, NoInput: 2 }
    };

    const response = await dataCollectionHandler(event, config);

    expect(response.sessionState.dialogAction.type).toBe('Close');
    expect(response.sessionState.intent.state).toBe('Fulfilled');
    expect(response.sessionState.sessionAttributes.DM1000_value).toBe('1234');
    expect(response.sessionState.sessionAttributes.DM1000_complete).toBe('true');
  });
});
```

### End-to-End Tests

Use AWS SDK to simulate full Lex conversation:

```javascript
const { LexRuntimeV2Client, RecognizeTextCommand } = require('@aws-sdk/client-lex-runtime-v2');

describe('E2E: PIN Collection', () => {
  test('collects valid PIN', async () => {
    const lexClient = new LexRuntimeV2Client({ region: 'us-east-1' });

    // Send PIN input
    const response = await lexClient.send(new RecognizeTextCommand({
      botId: 'LUXX6ZDDDO',
      botAliasId: 'TSTALIASID',
      localeId: 'en_US',
      sessionId: 'test-session-123',
      text: '1234'
    }));

    expect(response.sessionState.intent.state).toBe('Fulfilled');
    expect(response.sessionState.sessionAttributes.DM1000_value).toBe('1234');
  });
});
```

---

## Alternative Approaches

### Alternative 1: Individual Intent Handlers

**Structure:**
```
handlers/
├── index.js              # Intent router
├── digitsHandler.js
├── alphanumericHandler.js
├── yesnoHandler.js
├── agentHandler.js
├── helpHandler.js
├── mainmenuHandler.js
└── fallbackHandler.js
```

**Pros:**
- Very explicit - easy to see what each intent does
- Can customize per-intent behavior without affecting others
- Good if intents have significantly different logic

**Cons:**
- Code duplication across similar handlers (Digits, Alphanumeric, YesNo)
- More files to maintain (8 handlers vs. 3)
- Harder to enforce consistent behavior
- Higher risk of drift between similar intents

**When to Use:**
- If each intent has unique business logic beyond validation
- If you need different retry strategies per intent
- If team prefers very explicit structure

---

### Alternative 2: Single Monolithic Handler

**Structure:**
```
handlers/
└── index.js              # Single handler with large switch statement
```

**Pros:**
- Single file - easy to find all logic
- No need to navigate between files

**Cons:**
- Large file becomes hard to maintain (500+ lines)
- Difficult to unit test specific behaviors
- Violates Single Responsibility Principle
- Hard to onboard new developers

**When to Use:**
- Only for very simple use cases (< 3 intents)
- Prototyping or proof of concept

---

## Key Benefits of Recommended Structure

### 1. Maintainability
- Clear separation of concerns
- Each module has a single, well-defined responsibility
- Easy to locate and modify specific behavior
- Self-documenting code organization

### 2. Testability
- Validators can be unit tested independently
- Handlers can be tested with mock configs
- Services can be tested in isolation
- Easy to mock dependencies

### 3. Extensibility
- Adding new data collection intent: Just add validator, no handler changes
- Adding new navigation intent: Add to navigation handler, no routing changes
- Adding new validation rules: Update specific validator only
- Framework supports future intents (Picklist, Date, etc.)

### 4. Code Reuse
- Common retry logic in retryManager (single implementation)
- Common prompt selection logic (consistent behavior)
- Shared response builders (standardized format)
- Single context management implementation

### 5. Configuration-Driven
- All behavior controlled by DynamoDB config
- No code changes for new dialog configurations
- Easy A/B testing via config changes
- Reduces deployment frequency

### 6. Error Handling
- Centralized error handling in index.js
- Consistent error responses
- Structured logging with sanitization
- Easy to add monitoring/alerting

---

## Deployment Considerations

### Package.json

```json
{
  "name": "iva-dialog-code-hook",
  "version": "1.0.0",
  "description": "Lex V2 dialog code hook for IVA framework",
  "main": "index.js",
  "scripts": {
    "test": "jest",
    "test:unit": "jest --testPathPattern=__tests__/unit",
    "test:integration": "jest --testPathPattern=__tests__/integration",
    "lint": "eslint .",
    "package": "zip -r lambda.zip . -x '*.git*' -x '*node_modules/.cache*' -x '__tests__/*'"
  },
  "dependencies": {},
  "devDependencies": {
    "@aws-sdk/client-lex-runtime-v2": "^3.0.0",
    "eslint": "^8.0.0",
    "jest": "^29.0.0"
  }
}
```

### Lambda Configuration

- **Runtime:** Node.js 18.x or later
- **Memory:** 256 MB (sufficient for validation logic)
- **Timeout:** 10 seconds (Lex has 8-second timeout)
- **Environment Variables:**
  - `LOG_LEVEL`: "INFO" or "DEBUG"
  - `ENABLE_SENSITIVE_LOGGING`: "false" (production)

### IAM Permissions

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
      "Resource": "arn:aws:logs:*:*:*"
    }
  ]
}
```

**Note:** No DynamoDB permissions needed - config comes from session attributes.

---

## Related Documentation

- [Dialog Flow Sequence Diagram](./dialog-flow-sequence.md) - Visual flow documentation
- [CLAUDE.md](./CLAUDE.md) - Complete architecture documentation
- [dialog_configs.json](./dialog_configs.json) - DynamoDB schema
- [IVA-Dialog-Framework.md](./IVA-Dialog-Framework.md) - Design specification
