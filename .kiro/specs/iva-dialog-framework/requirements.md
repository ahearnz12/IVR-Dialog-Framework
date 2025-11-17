# Requirements Document

## Introduction

The IVA Dialog Framework is a speech-enabled conversational system that provides a standardized, configuration-driven approach to building Interactive Voice Assistant (IVA) experiences on Amazon Connect and Amazon Lex V2. The framework separates speech recognition concerns from conversation navigation, enabling rapid deployment of voice interactions through runtime configuration rather than custom code development.

The system supports multiple intent types for data collection (digits, alphanumeric, yes/no, picklist), global navigation (help, representative, main menu, repeat), and caller convenience features (wait/resume). All dialog behaviors are configured through Dialog Modules stored in DynamoDB, with session state management and prompt delivery handled by the framework.

## Glossary

- **Dialog Framework**: The complete system comprising Dialog Initializer, Caller Response Handler, Intent Handlers, and Utility Components
- **Dialog Module (DM)**: A reusable configuration unit that defines behavior for a single input state in the conversation
- **Amazon Connect**: AWS cloud-based contact center service that orchestrates conversation flow and business logic
- **Amazon Lex V2**: AWS conversational AI service that handles speech recognition, intent detection, and slot collection
- **Dialog Initializer**: AWS Lambda function that prepares Lex session state before each customer input block
- **Caller Response Handler**: Core routing component that processes caller utterances and invokes appropriate intent handlers
- **Intent Handler**: Component that processes a specific intent type and manages its fulfillment logic
- **Dialog State Store**: DynamoDB table storing session state and conversation history indexed by Contact ID
- **Dialog Configuration Store**: DynamoDB table storing Dialog Module configurations indexed by DialogModuleId
- **Prompt Store**: Centralized repository for text-to-speech prompts with variation support
- **Input Context**: Lex mechanism to enable or disable specific intents based on conversation state
- **Session Attribute**: Key-value pair stored in Lex session for state management and data passing
- **NMNI Handler**: No Match No Input Handler - utility component for error recovery
- **Confirmation Utility**: Component that triggers confirmations based on NLU confidence scores
- **Bedrock Inline Agent**: AWS Bedrock service for natural language understanding in picklist selection
- **Contact ID**: Unique identifier for a customer interaction in Amazon Connect
- **Barge-in**: Capability for caller to interrupt system prompts by speaking
- **NLU**: Natural Language Understanding - Lex capability to interpret caller intent
- **Slot**: Lex concept for a piece of information to collect from the caller
- **Fulfillment**: Final state of an intent where collected data is confirmed and stored
- **ElicitIntent**: Lex dialog state where system waits for caller to express an intent
- **ElicitSlot**: Lex dialog state where system prompts for a specific slot value

## Requirements

### Requirement 1: Dialog Module Configuration Management

**User Story:** As a conversation designer, I want to configure dialog behaviors through JSON configuration files, so that I can deploy new voice experiences without writing custom code.

#### Acceptance Criteria

1. WHEN a Dialog Module configuration is stored in the Dialog Configuration Store, THE Dialog Framework SHALL retrieve the configuration using DialogModuleId as the lookup key
2. THE Dialog Module configuration SHALL define active intents, retry limits, timeout values, barge-in settings, prompt references, confirmation settings, and validation rules
3. WHEN a Dialog Module enables an intent, THE Dialog Framework SHALL activate the corresponding input context in the Lex session
4. THE Dialog Module configuration SHALL support validation rules including minimum length, maximum length, and regex pattern matching with patterns up to 200 characters
5. WHEN a Dialog Module specifies retry limits, THE Dialog Framework SHALL enforce separate limits for no-match events and no-input events with values between 0 and 10 retries

### Requirement 2: Dialog Initializer Session Preparation

**User Story:** As a system architect, I want the Dialog Initializer to prepare the Lex session before each customer input, so that the conversation state is correctly configured for the next interaction.

#### Acceptance Criteria

1. WHEN the Dialog Initializer receives a Contact ID, THE Dialog Initializer SHALL retrieve or create a session record in the Dialog State Store using Contact ID as the primary key
2. WHEN an existing session is found, THE Dialog Initializer SHALL populate session state into Lex Session Attributes
3. WHEN the Dialog Initializer receives a DialogModuleId, THE Dialog Initializer SHALL fetch the Dialog Module configuration from the Dialog Configuration Store
4. THE Dialog Initializer SHALL fetch all required prompts from the Prompt Store in parallel to minimize latency
5. WHEN timeout configurations are specified in the Dialog Module, THE Dialog Initializer SHALL apply start-of-speech timeout, end-of-speech timeout, and max-duration timeout to the Lex session with values in milliseconds
6. WHEN active intents are specified in the Dialog Module, THE Dialog Initializer SHALL activate input contexts for each enabled intent
7. WHEN barge-in is enabled in the Dialog Module, THE Dialog Initializer SHALL configure the Lex session to allow caller interruption of prompts

### Requirement 3: Caller Response Routing

**User Story:** As a system developer, I want the Caller Response Handler to route utterances to the appropriate intent handler, so that caller inputs are processed correctly based on detected intent.

#### Acceptance Criteria

1. WHEN the Caller Response Handler receives a caller utterance from Lex, THE Caller Response Handler SHALL identify the top-ranked intent from Lex NLU results
2. WHEN DigitIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Digit Intent Handler
3. WHEN AlphanumericIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Alphanumeric Intent Handler
4. WHEN YesNoIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the YesNo Intent Handler
5. WHEN PicklistIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Picklist Intent Handler
6. WHEN WaitIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Wait Intent Handler
7. WHEN ResumeIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Resume Intent Handler
8. WHEN HelpIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Help Intent Handler
9. WHEN RepIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Rep Intent Handler
10. WHEN MainMenuIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Main Menu Intent Handler
11. WHEN RepeatIntent is the top-ranked intent, THE Caller Response Handler SHALL invoke the Repeat Intent Handler
12. WHEN FallbackIntent is the top-ranked intent and the utterance is blank, THE Caller Response Handler SHALL invoke the NMNI Handler with event type no-input
13. WHEN FallbackIntent is the top-ranked intent and the utterance is not blank, THE Caller Response Handler SHALL invoke the NMNI Handler with event type no-match
14. WHEN AlphanumericIntent is active and multiple intents have 100 percent confidence, THE Caller Response Handler SHALL select the intent that is not AlphanumericIntent unless PicklistIntent is also active

### Requirement 4: Digit Intent Data Collection

**User Story:** As a conversation designer, I want to collect numeric input from callers with validation, so that I can gather PINs, account numbers, ZIP codes, and other digit-based data.

#### Acceptance Criteria

1. WHEN DigitIntent is invoked, THE Digit Intent Handler SHALL collect numeric input into the DigitData slot using AMAZON.Number slot type
2. WHEN minimum digits validation is configured, THE Digit Intent Handler SHALL reject input with fewer digits than the minimum and invoke the NMNI Handler with event type no-match
3. WHEN maximum digits validation is configured, THE Digit Intent Handler SHALL reject input with more digits than the maximum and invoke the NMNI Handler with event type no-match
4. WHEN regex validation is configured, THE Digit Intent Handler SHALL reject input that does not match the pattern and invoke the NMNI Handler with event type no-match
5. WHEN validation passes and confirmation is enabled, THE Digit Intent Handler SHALL invoke the Confirmation Utility before fulfillment
6. WHEN validation passes and confirmation is not enabled, THE Digit Intent Handler SHALL store the collected value in the DigitData session attribute
7. WHEN the Digit Intent is fulfilled, THE Digit Intent Handler SHALL substitute the collected value into the fulfillment prompt using the placeholder ${value}
8. WHEN the Digit Intent is fulfilled, THE Digit Intent Handler SHALL set the intent state to Complete and return control to Amazon Connect

### Requirement 5: Alphanumeric Intent Data Collection

**User Story:** As a conversation designer, I want to collect alphanumeric input from callers with validation, so that I can gather policy numbers, confirmation codes, and other mixed-character data.

#### Acceptance Criteria

1. WHEN AlphanumericIntent is invoked, THE Alphanumeric Intent Handler SHALL collect alphanumeric input into the AlphanumericData slot using AMAZON.AlphaNumeric slot type
2. WHEN minimum length validation is configured, THE Alphanumeric Intent Handler SHALL reject input with fewer characters than the minimum and invoke the NMNI Handler with event type no-match
3. WHEN maximum length validation is configured, THE Alphanumeric Intent Handler SHALL reject input with more characters than the maximum and invoke the NMNI Handler with event type no-match
4. WHEN regex validation is configured with a pattern up to 200 characters, THE Alphanumeric Intent Handler SHALL reject input that does not match the pattern and invoke the NMNI Handler with event type no-match
5. WHEN validation passes and confirmation is enabled, THE Alphanumeric Intent Handler SHALL invoke the Confirmation Utility before fulfillment
6. WHEN validation passes and confirmation is not enabled, THE Alphanumeric Intent Handler SHALL store the collected value in the AlphanumericData session attribute
7. WHEN the Alphanumeric Intent is fulfilled, THE Alphanumeric Intent Handler SHALL set the intent state to Complete and return control to Amazon Connect

### Requirement 6: YesNo Intent Confirmation Collection

**User Story:** As a conversation designer, I want to collect yes/no responses from callers with acknowledgements, so that I can confirm caller decisions and gather binary input.

#### Acceptance Criteria

1. WHEN YesNoIntent is invoked, THE YesNo Intent Handler SHALL collect confirmation input into the YesNoData slot using AMAZON.Confirmation slot type
2. WHEN a yes response is detected, THE YesNo Intent Handler SHALL store the value yes in the YNResult session attribute
3. WHEN a no response is detected, THE YesNo Intent Handler SHALL store the value no in the YNResult session attribute
4. WHEN a yes response is detected, THE YesNo Intent Handler SHALL select a positive acknowledgement phrase from up to 5 variations
5. WHEN a no response is detected, THE YesNo Intent Handler SHALL select a neutral acknowledgement phrase from up to 5 variations
6. WHEN the YesNo Intent is fulfilled, THE YesNo Intent Handler SHALL play the acknowledgement followed by the fulfillment prompt
7. WHEN the YesNo Intent is fulfilled, THE YesNo Intent Handler SHALL set the intent state to Complete and return control to Amazon Connect

### Requirement 7: Picklist Intent AI-Powered Selection

**User Story:** As a conversation designer, I want callers to select from a dynamic list using natural language, so that they can choose accounts, options, or items without rigid menu navigation.

#### Acceptance Criteria

1. WHEN PicklistIntent is invoked for the first time, THE Picklist Intent Handler SHALL set PLCurrentState to new
2. WHEN PLCurrentState is new, THE Picklist Intent Handler SHALL fetch the picklist Dialog Module configuration and store it in PLDMConfig
3. WHEN PLCurrentState is new, THE Picklist Intent Handler SHALL inject PLUserPrompt and PLSelections into the Bedrock Agent configuration
4. WHEN PLCurrentState is new, THE Picklist Intent Handler SHALL invoke Bedrock InvokeInlineAgent synchronously with the caller utterance
5. WHEN Bedrock returns the Ask Question tool, THE Picklist Intent Handler SHALL set PLCurrentState to disambig, play the question from Bedrock, and return in ElicitIntent mode
6. WHEN Bedrock returns the Return Selection tool, THE Picklist Intent Handler SHALL extract the item code and confidence score
7. WHEN the selected item code does not exist in PLSelections, THE Picklist Intent Handler SHALL invoke the NMNI Handler with event type no-match to handle hallucination
8. WHEN the selected item code exists in PLSelections, THE Picklist Intent Handler SHALL invoke the Confirmation Utility
9. WHEN confirmation is complete, THE Picklist Intent Handler SHALL store the item code in PLSelectedItemCode and the item name in PLSelectedItemName
10. WHEN the Picklist Intent is fulfilled, THE Picklist Intent Handler SHALL increment PLCountTurnsToSelection
11. WHEN the Picklist Intent is fulfilled, THE Picklist Intent Handler SHALL substitute the item name into the fulfillment prompt using the placeholder ${value}
12. WHEN the Picklist Intent is fulfilled, THE Picklist Intent Handler SHALL set the intent state to Complete and return control to Amazon Connect

### Requirement 8: Wait Intent Pause Functionality

**User Story:** As a caller, I want to pause the conversation to find information, so that I can retrieve documents or data without losing my place in the conversation.

#### Acceptance Criteria

1. WHEN WaitIntent is invoked, THE Wait Intent Handler SHALL fetch the current dialog state from the Dialog State Store
2. WHEN the current state is fetched, THE Wait Intent Handler SHALL store the state as a ResumeToState object in the Dialog State Store
3. WHEN the state is stored, THE Wait Intent Handler SHALL set WaitStartTimestamp to the current time
4. WHEN WaitStartTimestamp is set, THE Wait Intent Handler SHALL set MaxWaitSeconds to 300
5. WHEN MaxWaitSeconds is set, THE Wait Intent Handler SHALL increase the start-timeout to 30000 milliseconds and max-length to 30000 milliseconds
6. WHEN timeouts are increased, THE Wait Intent Handler SHALL deactivate all input contexts except resume
7. WHEN contexts are updated, THE Wait Intent Handler SHALL set the Waiting session attribute to true
8. WHEN Waiting is set to true, THE Wait Intent Handler SHALL play the waiting prompt and return in ElicitIntent mode

### Requirement 9: Resume Intent Continuation

**User Story:** As a caller, I want to resume the conversation after waiting, so that I can continue from where I paused without repeating information.

#### Acceptance Criteria

1. WHEN ResumeIntent is invoked, THE Resume Intent Handler SHALL fetch the ResumeToState object from the Dialog State Store
2. WHEN ResumeToState is fetched, THE Resume Intent Handler SHALL restore active intents, slot values, timeout configurations, and barge-in settings to the Lex session
3. WHEN session state is restored, THE Resume Intent Handler SHALL apply the original Dialog Module configuration
4. WHEN configuration is applied, THE Resume Intent Handler SHALL set the Waiting session attribute to false
5. WHEN Waiting is set to false, THE Resume Intent Handler SHALL clear the WaitStartTimestamp session attribute
6. WHEN timestamps are cleared, THE Resume Intent Handler SHALL load the resume acknowledgement prompt
7. WHEN the acknowledgement is loaded, THE Resume Intent Handler SHALL fetch the last relevant prompt from before waiting
8. WHEN both prompts are loaded, THE Resume Intent Handler SHALL combine the acknowledgement and last prompt
9. WHEN prompts are combined, THE Resume Intent Handler SHALL play the combined prompt and return in ElicitIntent or ElicitSlot mode based on the restored state

### Requirement 10: Keep Waiting Extended Pause Handling

**User Story:** As a system operator, I want the framework to handle extended waiting periods gracefully, so that callers are not disconnected during long pauses.

#### Acceptance Criteria

1. WHEN a no-input event occurs and Waiting is true, THE Keep Waiting Handler SHALL calculate elapsed time as current time minus WaitStartTimestamp
2. WHEN elapsed time is less than 300 seconds, THE Keep Waiting Handler SHALL load the Still Waiting prompt, play it, and return in ElicitIntent mode
3. WHEN elapsed time is greater than or equal to 300 seconds, THE Keep Waiting Handler SHALL load the Wait Time Expired prompt
4. WHEN the expired prompt is loaded, THE Keep Waiting Handler SHALL invoke the Resume Intent Handler to restore the conversation state

### Requirement 11: Help Intent Assistance

**User Story:** As a caller, I want to request help when confused, so that I can understand what information is needed or how to proceed.

#### Acceptance Criteria

1. WHEN HelpIntent is invoked, THE Help Intent Handler SHALL increment the HelpInvocationIdx session attribute
2. WHEN the Dialog Module help mode is Play Message, THE Help Intent Handler SHALL play the help prompt from the Dialog Module configuration
3. WHEN the help prompt is played, THE Help Intent Handler SHALL play the initial prompt again to re-elicit input
4. WHEN prompts are played, THE Help Intent Handler SHALL return in ElicitIntent mode
5. WHEN the Dialog Module help mode is Delegate to Flow, THE Help Intent Handler SHALL play a generic acknowledgement
6. WHEN the acknowledgement is played, THE Help Intent Handler SHALL set the Help Intent state to Fulfilled and return control to Amazon Connect

### Requirement 12: Rep Intent Agent Transfer

**User Story:** As a caller, I want to request a live agent, so that I can speak with a representative when self-service is not meeting my needs.

#### Acceptance Criteria

1. WHEN RepIntent is invoked during authentication and the strategy is Authentication, THE Rep Intent Handler SHALL load RepAuthModuleIdx from the Dialog State Store
2. WHEN RepAuthModuleIdx is greater than or equal to 2, THE Rep Intent Handler SHALL play an acknowledgement, set the Rep Intent state to Complete, and return control to Amazon Connect
3. WHEN RepAuthModuleIdx is less than 2, THE Rep Intent Handler SHALL increment RepAuthDMIdx and RepAuthModuleIdx
4. WHEN counters are incremented and HelpInvocationIdx is greater than 0, THE Rep Intent Handler SHALL set the Rep Intent state to Complete and return control to Amazon Connect
5. WHEN counters are incremented and HelpInvocationIdx is 0, THE Rep Intent Handler SHALL play the rep recovery prompt
6. WHEN the recovery prompt is played, THE Rep Intent Handler SHALL play the last prompt again to re-elicit input
7. WHEN prompts are played, THE Rep Intent Handler SHALL save RepAuthModuleIdx to the Dialog State Store and return in ElicitIntent mode
8. WHEN RepIntent is invoked and the strategy is Delegate to Flow, THE Rep Intent Handler SHALL set the Rep Intent state to Complete and return control to Amazon Connect

### Requirement 13: Main Menu Intent Navigation

**User Story:** As a caller, I want to return to the main menu, so that I can abandon the current task and start a different interaction.

#### Acceptance Criteria

1. WHEN MainMenuIntent is invoked, THE Main Menu Intent Handler SHALL invoke the Confirmation Utility with always-on confirmation strategy
2. WHEN confirmation is needed, THE Main Menu Intent Handler SHALL trigger Lex confirmation with a prompt asking if the caller wants to abandon the current task
3. WHEN confirmation is needed, THE Main Menu Intent Handler SHALL return in confirmation mode to await yes or no response
4. WHEN confirmation is received, THE Main Menu Intent Handler SHALL fetch a neutral acknowledgement
5. WHEN acknowledgement is fetched, THE Main Menu Intent Handler SHALL set the Main Menu Intent state to Complete and return control to Amazon Connect

### Requirement 14: Repeat Intent Message Replay

**User Story:** As a caller, I want to hear the last message again, so that I can understand what was asked if I missed or did not comprehend it.

#### Acceptance Criteria

1. WHEN RepeatIntent is invoked, THE Repeat Intent Handler SHALL increment the RepeatInvocationIdx session attribute
2. WHEN LastBotResponse session attribute exists, THE Repeat Intent Handler SHALL play the value of LastBotResponse and return in ElicitIntent mode
3. WHEN LastBotResponse session attribute does not exist, THE Repeat Intent Handler SHALL play the Initial Prompt from the Dialog Module configuration and return in ElicitIntent mode

### Requirement 15: No Match No Input Error Recovery

**User Story:** As a conversation designer, I want the framework to handle recognition failures gracefully, so that callers receive helpful re-prompts and the conversation can recover from errors.

#### Acceptance Criteria

1. WHEN the NMNI Handler is invoked with event type no-match, THE NMNI Handler SHALL increment the NMRepromptIdx session attribute
2. WHEN the NMNI Handler is invoked with event type no-input, THE NMNI Handler SHALL increment the NIRepromptIdx session attribute
3. WHEN NMRepromptIdx is less than or equal to NMRepromptLimit, THE NMNI Handler SHALL load the NoMatch1 prompt for the first retry or NoMatch2 prompt for subsequent retries
4. WHEN NIRepromptIdx is less than or equal to NIRepromptLimit, THE NMNI Handler SHALL load the NoInput1 prompt for the first retry or NoInput2 prompt for subsequent retries
5. WHEN the re-prompt contains the placeholder ${PLUserPrompt}, THE NMNI Handler SHALL substitute the PLUserPrompt session attribute value
6. WHEN a re-prompt is loaded, THE NMNI Handler SHALL play the re-prompt and return in ElicitIntent mode
7. WHEN NMRepromptIdx exceeds NMRepromptLimit, THE NMNI Handler SHALL set the intent state to Failed and return control to Amazon Connect
8. WHEN NIRepromptIdx exceeds NIRepromptLimit, THE NMNI Handler SHALL set the intent state to Failed and return control to Amazon Connect

### Requirement 16: Confirmation Utility Confidence-Based Verification

**User Story:** As a system architect, I want confirmations triggered based on NLU confidence, so that high-confidence inputs proceed quickly while low-confidence inputs are verified.

#### Acceptance Criteria

1. WHEN the Confirmation Utility is invoked for YesNoIntent, THE Confirmation Utility SHALL return without triggering confirmation
2. WHEN the Confirmation Utility is invoked for MainMenuIntent, THE Confirmation Utility SHALL trigger confirmation regardless of confidence
3. WHEN the Confirmation Utility is invoked for DigitIntent or AlphanumericIntent or PicklistIntent and confirmation is not enabled in the Dialog Module, THE Confirmation Utility SHALL return without triggering confirmation
4. WHEN the Confirmation Utility is invoked and the strategy is Always On, THE Confirmation Utility SHALL trigger confirmation
5. WHEN the Confirmation Utility is invoked and the strategy is Confidence Based and multiple transcriptions exist, THE Confirmation Utility SHALL calculate the confidence difference between the top two transcriptions
6. WHEN the confidence difference is greater than 5 percent, THE Confirmation Utility SHALL return without triggering confirmation
7. WHEN the confidence difference is less than or equal to 5 percent, THE Confirmation Utility SHALL trigger confirmation
8. WHEN the Confirmation Utility is invoked and the strategy is Confidence Based and only one transcription exists and confidence is greater than 80 percent, THE Confirmation Utility SHALL return without triggering confirmation
9. WHEN the Confirmation Utility is invoked and the strategy is Confidence Based and only one transcription exists and confidence is less than or equal to 80 percent, THE Confirmation Utility SHALL trigger confirmation

### Requirement 17: Confirmation Response Processing

**User Story:** As a system developer, I want confirmation responses processed correctly, so that confirmed inputs are fulfilled and rejected inputs trigger re-prompts.

#### Acceptance Criteria

1. WHEN a confirmation response is Not Confirmed, THE Confirmation Response Handler SHALL invoke the NMNI Handler with event type no-match
2. WHEN a confirmation response is Confirmed for DigitIntent, THE Confirmation Response Handler SHALL store the value in DigitData, play the fulfillment prompt, and set the intent state to Complete
3. WHEN a confirmation response is Confirmed for AlphanumericIntent, THE Confirmation Response Handler SHALL store the value in AlphanumericData, play the fulfillment prompt, and set the intent state to Complete
4. WHEN a confirmation response is Confirmed for PicklistIntent, THE Confirmation Response Handler SHALL store the code in PLSelectedItemCode, store the name in PLSelectedItemName, play the fulfillment prompt with the item name, and set the intent state to Complete
5. WHEN a confirmation response is Confirmed for MainMenuIntent, THE Confirmation Response Handler SHALL fetch a neutral acknowledgement, set the Main Menu Intent state to Complete, and return control to Amazon Connect

### Requirement 18: Session State Persistence

**User Story:** As a system architect, I want session state persisted to DynamoDB, so that conversation context is maintained across multiple turns and can be restored after waiting.

#### Acceptance Criteria

1. WHEN the Caller Response Handler processes a response, THE Dialog Framework SHALL update the session state in the Dialog State Store using Contact ID as the primary key
2. WHEN a bot response is generated, THE Dialog Framework SHALL store the response text in the LastBotResponse session attribute
3. WHEN a bot response is generated, THE Dialog Framework SHALL append the response to the response history array
4. WHEN WaitIntent is invoked, THE Dialog Framework SHALL store the complete session state as ResumeToState in the Dialog State Store
5. WHEN ResumeIntent is invoked, THE Dialog Framework SHALL retrieve ResumeToState from the Dialog State Store and restore it to the Lex session

### Requirement 19: Intent Compatibility Enforcement

**User Story:** As a conversation designer, I want the framework to enforce intent compatibility rules, so that incompatible intents are not activated simultaneously.

#### Acceptance Criteria

1. WHEN DigitIntent is active, THE Dialog Framework SHALL prevent AlphanumericIntent and PicklistIntent from being activated
2. WHEN AlphanumericIntent is active, THE Dialog Framework SHALL prevent DigitIntent and PicklistIntent from being activated
3. WHEN PicklistIntent is active, THE Dialog Framework SHALL prevent DigitIntent, AlphanumericIntent, YesNoIntent, WaitIntent, and HelpIntent from being activated
4. THE Dialog Framework SHALL allow a maximum of 5 intents to be active simultaneously excluding always-on global intents
5. THE Dialog Framework SHALL allow RepIntent, MainMenuIntent, and RepeatIntent to be active with any other intent combination as always-on global intents

### Requirement 20: Logging and Observability

**User Story:** As a system operator, I want conversation events logged to CloudWatch, so that I can monitor system behavior, troubleshoot issues, and analyze conversation patterns.

#### Acceptance Criteria

1. WHEN the Caller Response Handler processes a response and logging is enabled, THE Dialog Framework SHALL write event data to CloudWatch Logs
2. WHEN log suppression is active, THE Dialog Framework SHALL not write event data to CloudWatch Logs
3. THE Dialog Framework SHALL log the detected intent, confidence score, slot values, session attributes, and dialog state for each turn
4. WHEN an intent handler invokes the NMNI Handler, THE Dialog Framework SHALL log the event type, retry count, and retry limit
5. WHEN the Confirmation Utility is invoked, THE Dialog Framework SHALL log the confidence score, strategy, and confirmation decision

### Requirement 21: Prompt Management and Variation

**User Story:** As a conversation designer, I want prompts stored centrally with variation support, so that I can manage voice content efficiently and provide natural-sounding variety.

#### Acceptance Criteria

1. WHEN the Dialog Initializer fetches prompts, THE Dialog Framework SHALL retrieve prompts from the Prompt Store using prompt references from the Dialog Module configuration
2. THE Dialog Framework SHALL support prompt types including Initial, NoMatch1, NoMatch2, NoInput1, NoInput2, Confirmation, FulfilmentComplete, and Help
3. WHEN YesNoIntent generates acknowledgements, THE Dialog Framework SHALL randomly select from up to 5 variations for yes responses and up to 5 variations for no responses
4. WHEN a prompt contains the placeholder ${value}, THE Dialog Framework SHALL substitute the collected slot value before playing the prompt
5. WHEN a prompt contains the placeholder ${PLUserPrompt}, THE Dialog Framework SHALL substitute the PLUserPrompt session attribute value before playing the prompt

### Requirement 22: Timeout Configuration

**User Story:** As a conversation designer, I want to configure speech timeouts per Dialog Module, so that I can optimize the user experience based on the complexity of each input request.

#### Acceptance Criteria

1. WHEN the Dialog Initializer applies timeout configurations, THE Dialog Framework SHALL set the start-of-speech timeout in milliseconds as specified in the Dialog Module
2. WHEN the Dialog Initializer applies timeout configurations, THE Dialog Framework SHALL set the end-of-speech timeout in milliseconds as specified in the Dialog Module
3. WHEN the Dialog Initializer applies timeout configurations, THE Dialog Framework SHALL set the max-duration timeout in milliseconds as specified in the Dialog Module
4. WHEN WaitIntent is invoked, THE Dialog Framework SHALL override the start-of-speech timeout to 30000 milliseconds and max-duration timeout to 30000 milliseconds

### Requirement 23: Barge-In Control

**User Story:** As a conversation designer, I want to control whether callers can interrupt prompts, so that I can balance efficiency with ensuring important information is heard.

#### Acceptance Criteria

1. WHEN barge-in is enabled in the Dialog Module, THE Dialog Initializer SHALL configure the Lex session to allow caller interruption of prompts
2. WHEN barge-in is disabled in the Dialog Module, THE Dialog Initializer SHALL configure the Lex session to prevent caller interruption of prompts

### Requirement 24: Context Activation and Deactivation

**User Story:** As a system developer, I want input contexts managed dynamically, so that only relevant intents are active for each conversation state.

#### Acceptance Criteria

1. WHEN the Dialog Initializer activates intents, THE Dialog Framework SHALL set input contexts for digit, alphanumeric, yesno, picklist, wait, help, and mainmenu based on the Dialog Module configuration
2. WHEN WaitIntent is invoked, THE Dialog Framework SHALL deactivate all input contexts except resume
3. WHEN ResumeIntent is invoked, THE Dialog Framework SHALL restore the original input contexts from the ResumeToState object
4. THE Dialog Framework SHALL maintain RepIntent, MainMenuIntent, and RepeatIntent as always-on global intents without input context requirements

### Requirement 25: Bedrock Integration for Picklist

**User Story:** As a conversation designer, I want natural language understanding for picklist selection, so that callers can use flexible language to choose from lists.

#### Acceptance Criteria

1. WHEN PicklistIntent is invoked, THE Picklist Intent Handler SHALL initialize a Bedrock Inline Agent with the model specified in PLDMConfig
2. WHEN Bedrock is initialized, THE Picklist Intent Handler SHALL inject PLUserPrompt and PLSelections into the agent instructions
3. WHEN Bedrock is invoked, THE Picklist Intent Handler SHALL pass the caller utterance and await a synchronous response
4. WHEN Bedrock returns a tool invocation, THE Picklist Intent Handler SHALL process Ask Question tool or Return Selection tool based on the tool name
5. WHEN Bedrock conversation continues across multiple turns, THE Picklist Intent Handler SHALL maintain PLBedrockSessionId and PLBedrockTranscript for conversation continuity
