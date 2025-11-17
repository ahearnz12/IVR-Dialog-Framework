# IVA - Dialog Framework

| Tech Design Status | Version | Date Approved | Approved By (At least 4 Approvals) |
|-------------------|---------|---------------|-----------------------------------|
| REVIEW | V0 | | |

## Overview

The Lex Framework for IVA introduces a single, configurable bot architecture to consolidate all input collection across IVA experiences. It replaces multiple specialized bots with a universal, runtime-configurable bot, streamlining development, deployment, and maintenance.

### Application Details

| Field | Value |
|-------|-------|
| **Application Name** | Ex: USAA IVR System (Voiceline) |
| **Application Description** | |
| **Responsible Architect** | |
| **Business Contact** | DTPM Name |
| **Tech Lead** | TL Name |
| **Keyword** | Add Some keywords to easily pull this design. (Ex: ADD VEHICLE) |

## Solution Overview

### Summary

The proposed Lex Framework introduces a **single, configurable bot architecture** that consolidates all input collection across IVA experiences. Instead of creating multiple bots for different use cases, this framework leverages runtime configuration to transform one bot into any required input collection state.

> **PCI Compliance Note:** While this framework promotes a single bot architecture for operational efficiency, PCI DSS compliance requirements may necessitate a dedicated, isolated bot for payment card experiences (card numbers, CVV, payment processing). This would ensure proper segregation of code/infrastructure dealing with sensitive cardholder data and maintain compliance with Payment Card Industry security standards.

## Implementation Details

### Core Architecture

#### Single Bot, Multiple Intents Approach

- **One Lex bot** handles all IVR input collection scenarios
- **Runtime configuration** activates specific intents per collection step
- **Context-driven activation** enables/disables intents as needed
- **Lambda handlers** provide post-processing and validation logic

> **Intent Definition Note:** In this framework, "intents" represent **input data types** rather than traditional conversational intents. Each intent is designed to collect a specific type of data (e.g., Member ID, Date of Birth, Account Selection) and is backed by either a built-in slot type (numbers, dates) or custom slot type (picklists, validation rules). Additionally, global navigation intents (Main Menu, Representative, Help) are always available to handle user requests for assistance or routing. This data-centric approach allows the same bot to handle any input collection scenario through configuration.

### Supported Data Types

| Category | Examples | Slot Type |
|----------|----------|-----------|
| **Numbers** | Member ID, SSN, Zip, Card numbers | Built-in |
| **Dates** | DOB, Transaction dates | Built-in |
| **Geographic** | Country, State | Built-in |
| **Picklists** | Accounts, Claims, Bills | LLM (see separate analysis document) |
| **Binary** | Yes/No, Confirm/Cancel | Built-in |
| **Globals** | Help, Main Menu, Agent | Custom |

### Configuration-Driven Design

#### Runtime Parameters

Each input collection step configures:

- **Active Intents** - Which intents to enable
- **Retry Logic** - Maximum attempts before fallback
- **Timeouts** - Response time limits
- **Barge-in** - Interrupt handling
- **Prompt IDs** - Dynamic content references

#### Execution Flow

1. **Contact Flow** delivers initial prompt and invokes bot
2. **Lex Bot** handles conversation until slot fulfillment
3. **Lambda Handler** validates input and determines completion
4. **Control Returns** to Contact Flow for next step

### Key Benefits

#### Infrastructure Efficiency

- **Reduced AWS Resources** - Single bot vs. multiple bot deployments
- **Simplified Management** - One bot to version, deploy, and monitor
- **Lower Costs** - Consolidated resource utilization

#### Development Acceleration

- **Reusable Framework** - Configure don't code for new experiences
- **Consistent Patterns** - Standardized input collection approach
- **Faster Delivery** - Pre-built intents for common data types

#### Operational Excellence

- **Centralized Maintenance** - Updates apply across all experiences
- **Standardized Monitoring** - Unified metrics and logging
- **Predictable Behavior** - Consistent user experience patterns

## Q&A

## Assumptions

### Business & Design Alignment

- **Assumption:** Business and design teams are committed to adopting the reusable framework approach
- **Implication:** All new experience designs will prioritize fitting into the framework patterns over custom solutions
- **Impact:** Design documentation process must account for framework constraints and data-type-focused intent design

## Risks

### Single Point of Failure

- **Risk:** Single bot failure affects ALL input collection across the entire IVA system
- **Impact:** Complete service disruption
- **Mitigation:** Comprehensive regression testing in the pipeline, monitoring, and rollback procedures

### Experience-Level Misconfiguration

- **Risk:** Incorrect runtime configuration at the experience level leads to wrong data collection
- **Impact:** Members prompted for incorrect information, incorrect intents are activated resulting in failure to recognize inputs, incorrect prompts etc.
- **Mitigation:** Configuration validation, approval workflows, and environment-specific testing

### Generative AI Model Performance for Picklists

- **Risk:** Gen AI model for picklist interpretation may not perform as expected or produce inconsistent results
- **Impact:** Incorrect selection, user frustration, potential service delivery failures
- **Mitigation:** Prompt tuning and performance monitoring

### Design Pattern Deviation

- **Risk:** Experience designs that deviate significantly from the framework patterns
- **Impact:** Reduced framework reusability, increased custom development, loss of standardization benefits
- **Mitigation:** Framework governance process, design review checkpoints, and clear pattern documentation

## Decisions

| Date | Decision | Notes | Participants/Stakeholders |
|------|----------|-------|---------------------------|
| | | | |

## Context Diagram

### High-Level Architecture Flow

```mermaid
graph TB
    Caller[Caller/User] --> IVR[IVR System]
    IVR --> ContactFlow[Amazon Connect<br/>Contact Flow]

    ContactFlow --> |Invoke Bot|LexBot[Amazon Lex Bot<br/>Universal Input Collection]
    LexBot --> |Fulfillment|Lambda[Lambda Handler<br/>Validation & Processing]

    Lambda --> |Validate|LexBot
    LexBot --> |Return Control|ContactFlow
    ContactFlow --> |Next Step|ContactFlow

    Lambda -.-> APIs[Backend APIs<br/>Account Services, etc.]
    Lambda -.-> Config[Configuration Store<br/>Runtime Parameters]

    subgraph "Lex Bot Intents"
        Intent1[Number Intent<br/>Member ID, SSN, Zip]
        Intent2[Date Intent<br/>DOB, Transaction Dates]
        Intent3[Picklist Intent<br/>Accounts, Claims, Bills]
        Intent4[Binary Intent<br/>Yes/No, Confirm]
        Intent5[Global Intent<br/>Help, Main Menu, Agent]
    end

    LexBot -.-> Intent1
    LexBot -.-> Intent2
    LexBot -.-> Intent3
    LexBot -.-> Intent4
    LexBot -.-> Intent5

    style LexBot fill:#ff9900
    style Lambda fill:#ff9900
    style ContactFlow fill:#00a8e1
```

### Execution Flow Detail

```mermaid
flowchart LR
    A[Contact Flow] -->|1. Deliver Initial Prompt<br/>& Invoke Bot| B[Lex Bot]
    B -->|2. Handle Conversation<br/>Until Slot Fulfillment| C[Lambda Handler]
    C -->|3. Validate Input<br/>& Determine Completion| D{Valid?}
    D -->|Yes| E[Control Returns to<br/>Contact Flow]
    D -->|No| B
    E -->|4. Next Step| A

    style A fill:#00a8e1
    style B fill:#ff9900
    style C fill:#ff9900
    style E fill:#00a8e1
```

## UI Design

### Example Caller Journey: Funds Transfer

| Speaker | Dialogue |
|---------|----------|
| **System** | Welcome to USAA. |
| **System** | Para Español, marque 2. |
| **System** | We monitor and record calls in line with our privacy notice. |
| **System** | What can I help you with today? |
| **Caller** | I need to transfer some money between my accounts |
| **System** | I can help you with that transfer. Let me verify your identity first. |
| **System** | I've pulled up your profile using your phone number. For security, what's your 4-digit online PIN? |
| **Caller** | 8-5-2-1 |
| **System** | Thank you, Sarah. I see you have a checking account, emergency savings account, and a money market account. |
| **System** | Which account would you like to transfer money FROM? |
| **Caller** | From my checking account |
| **System** | Got it, from your checking account ending in 4567 with a current balance of $3,240. |
| **System** | Which account would you like to transfer TO? |
| **Caller** | To my emergency funds |
| **System** | Perfect, to your savings account ending in 8901. |
| **System** | How much would you like to transfer? |
| **Caller** | Five hundred dollars |
| **System** | I'll transfer $500 from your checking account ending in 4567 to your savings account ending in 8901. |
| **System** | Is that correct? |
| **Caller** | Yes, that's right |
| **System** | Great! I've successfully transferred $500. Your new checking account balance is $2,740 and your savings account balance is now $1,850. |
| **System** | The transfer is effective immediately. Is there anything else I can help you with? |
| **Caller** | No, that's all I needed |
| **System** | Perfect! Thank you for banking with USAA, Sarah. Have a great day! |
| **System** | Goodbye! |

## Sequence Diagram

### Funds Transfer - Sequence Flow

```mermaid
sequenceDiagram
    actor Caller
    participant IVR as IVR System
    participant CF as Contact Flow
    participant Lex as Lex Bot
    participant Lambda as Lambda Handler
    participant API as Account API

    Caller->>IVR: Initiates call
    IVR->>Caller: Welcome to USAA
    IVR->>Caller: Para Español, marque 2
    IVR->>Caller: Privacy notice

    CF->>Caller: What can I help you with today?
    Caller->>CF: I need to transfer money

    Note over CF,Lex: Authentication Flow
    CF->>Lex: Invoke Bot (Auth Intent)
    Lex->>Caller: What's your 4-digit PIN?
    Caller->>Lex: 8-5-2-1
    Lex->>Lambda: Validate PIN
    Lambda->>API: Authenticate user
    API-->>Lambda: User validated (Sarah)
    Lambda-->>Lex: Authentication successful
    Lex-->>CF: Return control

    Note over CF,API: Account Retrieval
    CF->>Lambda: Get user accounts
    Lambda->>API: Fetch accounts
    API-->>Lambda: Checking, Savings, Money Market
    Lambda-->>CF: Account list

    Note over CF,Lex: FROM Account Selection
    CF->>Lex: Invoke Bot (Picklist Intent)
    Lex->>Caller: Which account to transfer FROM?
    Caller->>Lex: From my checking account
    Lex->>Lambda: Validate account selection
    Lambda->>API: Get account details (4567)
    API-->>Lambda: Balance: $3,240
    Lambda-->>Lex: Account confirmed
    Lex->>Caller: Checking ending in 4567, balance $3,240
    Lex-->>CF: Return control

    Note over CF,Lex: TO Account Selection
    CF->>Lex: Invoke Bot (Picklist Intent)
    Lex->>Caller: Which account to transfer TO?
    Caller->>Lex: To my emergency funds
    Lex->>Lambda: Validate account selection
    Lambda-->>Lex: Account confirmed (8901)
    Lex->>Caller: Savings ending in 8901
    Lex-->>CF: Return control

    Note over CF,Lex: Amount Collection
    CF->>Lex: Invoke Bot (Number Intent)
    Lex->>Caller: How much to transfer?
    Caller->>Lex: Five hundred dollars
    Lex->>Lambda: Validate amount
    Lambda-->>Lex: Amount valid ($500)
    Lex-->>CF: Return control

    Note over CF,Lex: Confirmation
    CF->>Lex: Invoke Bot (Binary Intent)
    Lex->>Caller: Transfer $500 from 4567 to 8901. Correct?
    Caller->>Lex: Yes, that's right
    Lex->>Lambda: Process confirmation
    Lambda-->>Lex: Confirmed
    Lex-->>CF: Return control

    Note over CF,API: Execute Transfer
    CF->>Lambda: Execute transfer
    Lambda->>API: Transfer $500 (4567 → 8901)
    API-->>Lambda: Transfer successful
    Lambda-->>CF: New balances

    CF->>Caller: Transfer complete!
    CF->>Caller: Checking: $2,740, Savings: $1,850
    CF->>Caller: Anything else?
    Caller->>CF: No, that's all
    CF->>Caller: Thank you, goodbye!
```

**Reference:** [Sequence diagram standards](https://creately.com/guides/sequence-diagram-tutorial/#:~:text=In%20simpler%20words%2C%20a%20sequence,design%20and%20understand%20complex%20systems)

## API Web Services

### Service Details

| Field | Value |
|-------|-------|
| **Service Name** | |
| **Service Wiki** | |
| **API Portal** | |
| **Service POC** | |
| **Authentication Type** | |
| **Client Request Methods (as a client or AD Group)** | Name for Test and Prod along with Request Numbers |

### Data Models

## Dialog Config

```json
{
  "Dialog ID": "DM1004",
  "Feature": "",
  "Description": "",
  "Digit": "Off",
  "Alphanumeric": "Off",
  "YesNo": "Off",
  "Picklist": "Off",
  "Help": "Off",
  "Wait & Continue": "Off",
  "Rep": "On",
  "Main Menu": "On",
  "Confirmation Mode": "Off",
  "Fulfilment Msg": "Off",
  "Barge-in": "Off",
  "No Match Retries": 2,
  "No Input Retries": 2,
  "Initial Prompt": "",
  "No Match 1": "",
  "No Match 2": "",
  "No Input 1": "",
  "No Input 2": "",
  "Confirmation Prompt": "",
  "Fulfilment Complete": "",
  "Start of Speech": 6000,
  "End of Speech": 200,
  "Max Duration": 13000
}
```

## Prompts

```json
{
  "Dialog": "DM1000",
  "Prompt": "ini",
  "Prompt ID": "DM1000#ini",
  "Feature": "Authentication",
  "Description": "Get PIN - Initial Prompt",
  "Language": "en-US",
  "Variation 1 (Primary)": "What's your log on PIN?",
  "Variation 2": "",
  "Variation 3": "",
  "Variation 4": "",
  "Variation 5": ""
}
```

**Reference:** [Lex Dialog Workbook.xlsx](Lex Dialog Workbook.xlsx)

## External Dependencies

This section is to provide all Non-API dependencies like Auth related access requests (IDCOMM/MIAM/Configurations).

## QA Considerations

This section is to provide all validation considerations (Ex: Validate API Access from DAs, Validate communication between various entities like Write to CCTADB, Error handling process).

### Steps to validate like (MSR Transfer/Self-Service/Backend validation)

## Link Related Capabilities

This section is to provide link between related designs of other similar capability (This will avoid redundant work if we know that Similar Capability exists). Ex: Checking Account Balance & Savings Account Balance.
