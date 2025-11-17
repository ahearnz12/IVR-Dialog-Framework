# Implementation Plan

This implementation plan breaks down the IVA Dialog Framework into discrete, actionable tasks. Each task builds incrementally on previous work and references specific requirements from the requirements document.

---

## Task List

- [ ] 1. Set up DynamoDB tables and data access layer
  - Create DynamoDB table schemas for Dialog Config Store, Dialog State Store, and Prompt Store
  - Implement data access layer with CRUD operations for each table
  - Add error handling and retry logic for DynamoDB operations
  - _Requirements: 1.1, 2.1, 18.1, 18.4_

- [ ] 2. Implement configuration parser and validation
  - Create configuration parser to extract and parse session attributes
  - Implement JSON schema validation for Dialog Module configurations
  - Add validation for intent compatibility rules
  - Handle missing or malformed configuration gracefully
  - _Requirements: 1.1, 1.2, 1.3, 19.1, 19.2, 19.3_

- [ ] 3. Build Dialog Initializer Lambda function
  - [ ] 3.1 Create Lambda handler entry point and error handling
    - Set up Lambda function structure with proper error handling
    - Implement logging with structured format
    - _Requirements: 2.1, 20.1, 20.3_

  - [ ] 3.2 Implement session management logic
    - Fetch or create session record from Dialog State Store
    - Populate session state into Lex Session Attributes
    - _Requirements: 2.1, 2.2, 18.1_

  - [ ] 3.3 Implement configuration loading
    - Fetch Dialog Module configuration from Dialog Config Store
    - Parse and validate configuration
    - _Requirements: 2.3_

  - [ ] 3.4 Implement prompt fetching
    - Fetch all required prompts from Prompt Store in parallel
    - Handle missing prompts with fallbacks
    - _Requirements: 2.4, 21.1, 21.2_

  - [ ] 3.5 Implement timeout and barge-in configuration
    - Apply timeout configurations to Lex session
    - Configure barge-in settings
    - _Requirements: 2.5, 2.7, 22.1, 22.2, 22.3, 23.1, 23.2_

  - [ ] 3.6 Implement context activation
    - Activate input contexts for enabled intents
    - Set appropriate time-to-live for contexts
    - _Requirements: 2.6, 24.1_

- [ ] 4. Build Caller Response Handler Lambda foundation
  - [ ] 4.1 Create Lambda handler entry point and intent router
    - Set up Lambda function structure
    - Implement intent routing logic
    - Add error handling and logging
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10, 3.11, 20.1, 20.3_

  - [ ] 4.2 Implement Lex response builder utilities
    - Create functions to build Close responses
    - Create functions to build ElicitIntent responses
    - Create functions to build ConfirmIntent responses
    - _Requirements: 4.8, 5.7, 6.7_

  - [ ] 4.3 Implement session state persistence
    - Update session state in Dialog State Store after each turn
    - Store LastBotResponse for Repeat intent
    - Append to response history array
    - _Requirements: 18.1, 18.2, 18.3_

- [ ] 5. Implement validation services
  - [ ] 5.1 Create digit validator
    - Implement min/max digits validation
    - Implement regex pattern validation
    - Return validation result with error messages
    - _Requirements: 4.2, 4.3, 4.4_

  - [ ] 5.2 Create alphanumeric validator
    - Implement min/max length validation
    - Implement regex pattern validation (max 200 chars)
    - Return validation result with error messages
    - _Requirements: 5.2, 5.3, 5.4_

  - [ ] 5.3 Create YesNo validator
    - Validate AMAZON.Confirmation slot values
    - Handle Confirmed/Denied values
    - _Requirements: 6.1, 6.2, 6.3_

- [ ] 6. Implement NMNI (No Match No Input) Handler
  - [ ] 6.1 Create retry management service
    - Implement retry count increment logic
    - Implement retry limit checking
    - _Requirements: 15.1, 15.2_

  - [ ] 6.2 Create prompt selection service
    - Select NoMatch1/NoMatch2 prompts based on retry count
    - Select NoInput1/NoInput2 prompts based on retry count
    - Handle placeholder substitution for picklist prompts
    - _Requirements: 15.3, 15.4, 15.5_

  - [ ] 6.3 Implement NMNI handler logic
    - Handle no-match events with retry logic
    - Handle no-input events with retry logic
    - Return ElicitIntent or Close based on retry limits
    - Log validation failures
    - _Requirements: 15.6, 15.7, 15.8, 20.4_

- [ ] 7. Implement Digit Intent Handler
  - Extract slot value from Lex event
  - Validate using digit validator
  - Handle validation failures via NMNI Handler
  - Invoke Confirmation Utility if enabled
  - Store validated result in session attributes
  - Build and return fulfillment response
  - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8_

- [ ] 8. Implement Alphanumeric Intent Handler
  - Extract slot value from Lex event
  - Validate using alphanumeric validator
  - Handle validation failures via NMNI Handler
  - Invoke Confirmation Utility if enabled
  - Store validated result in session attributes
  - Build and return fulfillment response
  - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7_

- [ ] 9. Implement YesNo Intent Handler
  - Extract slot value from Lex event
  - Store yes/no value in YNResult session attribute
  - Select random acknowledgement phrase from variations
  - Build and return fulfillment response with acknowledgement
  - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 21.3_

- [ ] 10. Implement Confirmation Utility
  - [ ] 10.1 Create confidence evaluation logic
    - Check if confirmation is supported for intent
    - Evaluate NLU confidence scores
    - Calculate confidence difference for multiple transcriptions
    - _Requirements: 16.1, 16.5, 16.6, 16.7, 16.8, 16.9_

  - [ ] 10.2 Implement confirmation triggering
    - Trigger confirmation for MainMenuIntent (always)
    - Trigger confirmation based on strategy (always-on or confidence-based)
    - Return without confirmation for high-confidence inputs
    - Log confirmation decisions
    - _Requirements: 16.2, 16.3, 16.4, 20.5_

  - [ ] 10.3 Implement confirmation response handler
    - Handle Confirmed responses for each intent type
    - Handle Not Confirmed responses via NMNI Handler
    - Store validated results and build fulfillment responses
    - _Requirements: 17.1, 17.2, 17.3, 17.4, 17.5_

- [ ] 11. Implement Picklist Intent Handler with Bedrock integration
  - [ ] 11.1 Create Bedrock service integration
    - Initialize Bedrock Inline Agent with model configuration
    - Inject PLUserPrompt and PLSelections into agent instructions
    - Invoke Bedrock synchronously with caller utterance
    - Handle Bedrock timeout and error scenarios
    - _Requirements: 25.1, 25.2, 25.3_

  - [ ] 11.2 Implement picklist state machine
    - Set PLCurrentState to new on first invocation
    - Handle Ask Question tool from Bedrock (set state to disambig)
    - Handle Return Selection tool from Bedrock
    - Validate selected item code exists in PLSelections
    - _Requirements: 7.1, 7.2, 7.5, 7.6, 7.7_

  - [ ] 11.3 Implement picklist fulfillment
    - Invoke Confirmation Utility for selected item
    - Store item code in PLSelectedItemCode
    - Store item name in PLSelectedItemName
    - Increment PLCountTurnsToSelection
    - Build and return fulfillment response
    - _Requirements: 7.8, 7.9, 7.10, 7.11, 7.12_

  - [ ] 11.4 Maintain Bedrock conversation continuity
    - Maintain PLBedrockSessionId across turns
    - Maintain PLBedrockTranscript for conversation history
    - _Requirements: 25.5_

- [ ] 12. Implement Wait Intent Handler
  - Fetch current dialog state from Dialog State Store
  - Store state as ResumeToState object in Dialog State Store
  - Set WaitStartTimestamp to current time
  - Set MaxWaitSeconds to 300
  - Override timeouts to 30000ms
  - Deactivate all input contexts except resume
  - Set Waiting session attribute to true
  - Build and return ElicitIntent response with waiting prompt
  - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 22.4, 24.2_

- [ ] 13. Implement Resume Intent Handler
  - Fetch ResumeToState object from Dialog State Store
  - Restore active intents, slot values, timeout configurations, and barge-in settings
  - Apply original Dialog Module configuration
  - Set Waiting session attribute to false
  - Clear WaitStartTimestamp
  - Load resume acknowledgement prompt
  - Fetch last relevant prompt from before waiting
  - Combine acknowledgement and last prompt
  - Build and return response in ElicitIntent or ElicitSlot mode
  - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 18.5, 24.3_

- [ ] 14. Implement Keep Waiting Handler
  - Calculate elapsed time from WaitStartTimestamp
  - If elapsed time < 300 seconds, load Still Waiting prompt and return ElicitIntent
  - If elapsed time >= 300 seconds, load Wait Time Expired prompt and invoke Resume Handler
  - _Requirements: 10.1, 10.2, 10.3, 10.4_

- [ ] 15. Implement Help Intent Handler
  - [ ] 15.1 Implement Play Message mode
    - Increment HelpInvocationIdx session attribute
    - Play help prompt from Dialog Module configuration
    - Play initial prompt again to re-elicit input
    - Return in ElicitIntent mode
    - _Requirements: 11.1, 11.2, 11.3, 11.4_

  - [ ] 15.2 Implement Delegate to Flow mode
    - Play generic acknowledgement
    - Set Help Intent state to Fulfilled
    - Return control to Amazon Connect
    - _Requirements: 11.5, 11.6_

- [ ] 16. Implement Rep Intent Handler
  - [ ] 16.1 Implement Authentication strategy
    - Load RepAuthModuleIdx from Dialog State Store
    - Check if RepAuthModuleIdx >= 2 (transfer to agent)
    - Increment RepAuthDMIdx and RepAuthModuleIdx
    - Check HelpInvocationIdx to determine recovery or transfer
    - Play rep recovery prompt if recovering
    - Save RepAuthModuleIdx to Dialog State Store
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6, 12.7_

  - [ ] 16.2 Implement Delegate to Flow strategy
    - Set Rep Intent state to Complete
    - Return control to Amazon Connect
    - _Requirements: 12.8_

- [ ] 17. Implement Main Menu Intent Handler
  - Invoke Confirmation Utility with always-on strategy
  - Trigger Lex confirmation with abandon task prompt
  - Return in confirmation mode to await yes/no response
  - Fetch neutral acknowledgement on confirmation
  - Set Main Menu Intent state to Complete
  - Return control to Amazon Connect
  - _Requirements: 13.1, 13.2, 13.3, 13.4, 13.5_

- [ ] 18. Implement Repeat Intent Handler
  - Increment RepeatInvocationIdx session attribute
  - Check if LastBotResponse session attribute exists
  - If exists, play LastBotResponse and return in ElicitIntent mode
  - If not exists, play Initial Prompt from Dialog Module configuration
  - _Requirements: 14.1, 14.2, 14.3_

- [ ] 19. Implement FallbackIntent Handler
  - Check if input transcript is blank (no-input) or non-blank (no-match)
  - Invoke NMNI Handler with appropriate event type
  - Log unrecognized input for analysis
  - Store fallback information in session attributes
  - _Requirements: 3.12, 3.13_

- [ ] 20. Implement Alphanumeric Intent disambiguation logic
  - Check if multiple intents have 100% confidence
  - Check if AlphanumericIntent is one of the matches
  - Check if PicklistIntent is also active
  - Select intent that is not AlphanumericIntent unless PicklistIntent is active
  - _Requirements: 3.14_

- [ ] 21. Implement intent compatibility enforcement
  - Validate that DigitIntent and AlphanumericIntent are not both active
  - Validate that PicklistIntent restrictions are enforced
  - Validate maximum 5 intents active simultaneously (excluding globals)
  - Allow RepIntent, MainMenuIntent, RepeatIntent as always-on globals
  - _Requirements: 19.1, 19.2, 19.3, 19.4, 19.5_

- [ ] 22. Implement logging and observability
  - [ ] 22.1 Implement structured logging
    - Log detected intent, confidence score, slot values, session attributes, and dialog state
    - Log event type, retry count, and retry limit for NMNI Handler
    - Log confidence score, strategy, and confirmation decision for Confirmation Utility
    - Sanitize sensitive data (PINs, SSNs, card numbers)
    - _Requirements: 20.1, 20.3, 20.4, 20.5_

  - [ ] 22.2 Implement log suppression
    - Check if logging is enabled in Dialog Module configuration
    - Suppress logging when log suppression is active
    - _Requirements: 20.2_

- [ ] 23. Implement prompt management
  - Fetch prompts from Prompt Store using prompt references
  - Support prompt types: Initial, NoMatch1, NoMatch2, NoInput1, NoInput2, Confirmation, FulfilmentComplete, Help
  - Randomly select from up to 5 variations for YesNo acknowledgements
  - Substitute ${value} placeholder with collected slot value
  - Substitute ${PLUserPrompt} placeholder with PLUserPrompt session attribute
  - _Requirements: 21.1, 21.2, 21.3, 21.4, 21.5_

- [ ] 24. Implement context activation and deactivation
  - Set input contexts for digit, alphanumeric, yesno, picklist, wait, help, mainmenu based on Dialog Module configuration
  - Deactivate all input contexts except resume when WaitIntent is invoked
  - Restore original input contexts when ResumeIntent is invoked
  - Maintain RepIntent, MainMenuIntent, RepeatIntent as always-on global intents
  - _Requirements: 24.1, 24.2, 24.3, 24.4_

- [ ] 25. Deploy infrastructure with Terraform
  - Create Terraform modules for DynamoDB tables
  - Create Terraform modules for Lambda functions
  - Create Terraform modules for IAM roles and policies
  - Create Terraform modules for S3 buckets (audio logs)
  - Configure Lex bot integration with Lambda code hooks
  - Set up CloudWatch log groups and retention policies
  - _Requirements: All infrastructure-related requirements_

- [ ] 26. Create Amazon Lex V2 bot configuration
  - Define bot with locale en_US
  - Create DigitIntent with DigitData slot (AMAZON.Number)
  - Create AlphanumericIntent with AlphanumericData slot (AMAZON.AlphaNumeric)
  - Create YesNoIntent with YesNoData slot (AMAZON.Confirmation)
  - Create PicklistIntent with PicklistData slot (custom slot type)
  - Create WaitIntent (no slots)
  - Create ResumeIntent (no slots)
  - Create HelpIntent (no slots)
  - Create RepIntent (no slots)
  - Create MainMenuIntent (no slots)
  - Create RepeatIntent (no slots)
  - Configure FallbackIntent
  - Set input contexts for each intent
  - Configure code hooks for fulfillment
  - _Requirements: All intent-related requirements_

- [ ] 27. Create Amazon Connect Contact Flow
  - Create iva-call-start contact flow
  - Add Lambda Invoke block for Dialog Initializer
  - Add Get Customer Input block with Lex bot integration
  - Add Check Contact Attributes blocks for intent state
  - Add routing logic for Fulfilled, Failed, and InProgress states
  - Add error handling and fallback paths
  - Add logging and metrics collection
  - _Requirements: All Contact Flow integration requirements_

- [ ] 28. Create sample Dialog Module configurations
  - Create DM1000 configuration for 4-digit PIN collection
  - Create DM1001 configuration for Yes/No confirmation
  - Create DM2000 configuration for picklist account selection
  - Store configurations in Dialog Config Store
  - _Requirements: 1.1, 1.2_

- [ ] 29. Create sample prompts
  - Create Initial prompts for each Dialog Module
  - Create NoMatch1/NoMatch2 prompts
  - Create NoInput1/NoInput2 prompts
  - Create Confirmation prompts
  - Create FulfilmentComplete prompts
  - Create Help prompts
  - Store prompts in Prompt Store with variations
  - _Requirements: 21.1, 21.2, 21.3_

- [ ] 30. Set up monitoring and alerting
  - Create CloudWatch dashboards for key metrics
  - Set up alarms for Lambda error rates
  - Set up alarms for DynamoDB throttling
  - Set up alarms for Lex bot errors
  - Set up alarms for Bedrock API errors
  - Configure SNS topics for alert notifications
  - _Requirements: 20.1, 20.3, 20.4, 20.5_

- [ ] 31. Implement dynamic barge-in control for GR1000 language selection prompt
  - [ ] 31.1 Verify Dialog Initializer returns BargeIn attribute
    - Confirm Dialog Initializer Lambda already returns BargeIn flag from DynamoDB config
    - Verify BargeIn value is "true" or "false" string in response
    - Test with GR1000 dialog module configuration
    - _Requirements: 23.1, 23.2_

  - [ ] 31.2 Create GR1000 dialog module configuration in DynamoDB
    - Create or update GR1000 configuration with BargeIn setting
    - Set BargeIn to true for language selection (allows interruption)
    - Include all required fields: DialogModuleId, Feature, Description, Prompts, Retries, Timeouts, Intents, DigitConstraints
    - Load configuration into DynamoDB dialog-config table
    - _Requirements: 1.1, 1.2, 23.1_

  - [ ] 31.3 Update contact flow with conditional barge-in routing for GR1000
    - Add CheckAttribute block after "Init for spanish selection" Lambda invoke
    - Check if $.External.BargeIn equals "true"
    - Create two MessageParticipant blocks for GR1000 prompt:
      - "Play spanish selection (interruptible)" with Interruptible: true parameter
      - "Play spanish selection (non-interruptible)" without Interruptible parameter
    - Both blocks play $.External.prompt text
    - Route CheckAttribute to interruptible block if BargeIn="true", otherwise to non-interruptible block
    - Both prompt blocks transition to "Spanish selection" Lex block
    - Maintain error handling paths to error block
    - _Requirements: 23.1, 23.2_

  - [ ] 31.4 Test barge-in behavior with GR1000 configuration
    - Test with BargeIn=true: verify caller can interrupt language selection prompt
    - Test with BargeIn=false: verify caller must wait for prompt to complete
    - Verify both paths correctly transition to Lex digit collection
    - Verify no regression in PIN collection (DM1000) and confirmation (DM1001) flows
    - _Requirements: 23.1, 23.2_
