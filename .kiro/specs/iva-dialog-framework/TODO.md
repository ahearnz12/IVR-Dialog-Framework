# IVA Dialog Framework - Features Not Yet Implemented

This document lists all features from the original specification that have not been implemented in the pilot.

## 🔴 Not Implemented Features

### Intent Types (3 missing)

#### 1. AlphanumericIntent ❌
- Collect mixed character input (policy numbers, confirmation codes)
- AMAZON.AlphaNumeric slot type
- Min/max length validation
- Regex pattern validation (up to 200 chars)
- **Requirements**: 5.1-5.7

#### 2. PicklistIntent ❌
- AI-powered list selection using Bedrock Inline Agent
- Natural language understanding for item selection
- Disambiguation questions
- Hallucination detection
- PLCurrentState state machine (new → disambig → confirmation → complete)
- **Requirements**: 7.1-7.12, 25.1-25.5

#### 3. WaitIntent & ResumeIntent ❌
- Pause conversation to find information
- Store conversation state as ResumeToState
- 300 second wait limit
- Extended timeout handling (30s)
- Resume with state restoration
- Keep Waiting handler for extended pauses
- **Requirements**: 8.1-8.8, 9.1-9.9, 10.1-10.4

#### 4. RepeatIntent ❌
- Replay last bot message
- Use LastBotResponse session attribute
- Fallback to Initial Prompt
- **Requirements**: 14.1-14.3

---

### Core Services (5 missing)

#### 5. Validation Services ❌
- Digit validator with min/max/regex
- Alphanumeric validator with length/regex
- Regex pattern matching (up to 200 chars)
- Detailed error messages
- **Requirements**: 4.2-4.4, 5.2-5.4

#### 6. NMNI Handler (Advanced) ❌
- Sophisticated retry management
- Separate counters for NoMatch vs NoInput
- Configurable retry limits per Dialog Module
- Progressive re-prompts (NoMatch1, NoMatch2, NoInput1, NoInput2)
- Retry limit exceeded handling
- **Requirements**: 15.1-15.8

#### 7. Confirmation Utility ❌
- Confidence-based verification
- NLU confidence score evaluation
- Multiple transcription comparison
- Confidence difference calculation (5% threshold)
- Always-on vs confidence-based strategies
- Single transcription 80% threshold
- Confirmation response processing
- **Requirements**: 16.1-16.9, 17.1-17.5

#### 8. Bedrock Service Integration ❌
- Bedrock Inline Agent initialization
- Model configuration (from PLDMConfig)
- Instruction injection (PLUserPrompt, PLSelections)
- Synchronous invocation
- Tool handling (Ask Question, Return Selection)
- Session continuity (PLBedrockSessionId, PLBedrockTranscript)
- Timeout and error handling
- **Requirements**: 25.1-25.5

#### 9. Advanced Session Management ❌
- ResumeToState storage and retrieval
- Conversation history tracking
- Response history array
- RepAuthModuleIdx persistence
- **Requirements**: 18.3, 18.4, 18.5

---

### Intent Handler Enhancements (4 missing)

#### 10. Rep Intent Authentication Strategy ❌
- RepAuthModuleIdx tracking
- Two-strike rule (>= 2 transfers to agent)
- RepAuthDMIdx increment
- HelpInvocationIdx check for recovery
- Rep recovery prompt
- Delegate to Flow mode
- **Requirements**: 12.1-12.8

#### 11. Help Intent Modes ❌
- Play Message mode (implemented basic version)
- Delegate to Flow mode (not implemented)
- HelpInvocationIdx tracking
- Re-elicit after help
- **Requirements**: 11.1-11.6

#### 12. Main Menu Confirmation ❌
- Always-on confirmation strategy
- Abandon task confirmation
- Neutral acknowledgement
- **Requirements**: 13.1-13.5

#### 13. FallbackIntent Advanced Handling ❌
- Blank vs non-blank input detection
- Unrecognized input logging for analysis
- Fallback information storage
- **Requirements**: 3.12-3.13

---

### Configuration & Validation (3 missing)

#### 14. Intent Compatibility Enforcement ❌
- Digit/Alphanumeric mutual exclusion
- Picklist restrictions (no Digit/Alpha/YesNo/Wait/Help)
- Maximum 5 intents simultaneously
- Always-on global intents (Rep, MainMenu, Repeat)
- **Requirements**: 19.1-19.5

#### 15. Alphanumeric Disambiguation Logic ❌
- Multiple 100% confidence handling
- AlphanumericIntent vs PicklistIntent priority
- Intent selection logic
- **Requirements**: 3.14

#### 16. Advanced Timeout Configuration ❌
- Per-Dialog Module timeout settings
- Start-of-speech timeout
- End-of-speech timeout
- Max-duration timeout
- Wait intent timeout override (30s)
- **Requirements**: 22.1-22.4

---

### Prompt Management (2 missing)

#### 17. Prompt Variations ❌
- Random selection from up to 5 variations
- Weighted selection
- YesNo acknowledgement variations (5 for yes, 5 for no)
- **Requirements**: 21.3

#### 18. Advanced Placeholder Substitution ❌
- ${value} placeholder (partially implemented)
- ${PLUserPrompt} placeholder
- Dynamic prompt building
- **Requirements**: 21.4, 21.5

---

### Monitoring & Observability (3 missing)

#### 19. Structured Logging ❌
- Comprehensive event logging
- Confidence score logging
- Retry count logging
- PII sanitization/redaction
- Log suppression support
- **Requirements**: 20.1-20.5

#### 20. Custom Metrics ❌
- Intent activation rate per Dialog Module
- Validation failure rate per intent type
- Retry rate (no-match, no-input)
- Confirmation trigger rate
- Rep-out rate per Dialog Module
- Average turns to completion
- **Requirements**: Design document monitoring section

#### 21. CloudWatch Dashboards & Alerts ❌
- Real-time conversation metrics
- Intent activation heatmap
- Error rate trends
- Performance metrics dashboard
- Critical alerts (error rate, timeout, throttling)
- Warning alerts (retry rate, rep-out rate)
- **Requirements**: Design document monitoring section

---

### Infrastructure & Deployment (4 missing)

#### 22. Terraform Infrastructure ❌
- Terraform modules for all resources
- Multi-environment support (dev, test, prod)
- Configuration management
- Version control for infrastructure
- **Requirements**: Task 25

#### 23. CI/CD Pipeline ❌
- Automated testing
- Build and deployment automation
- Environment promotion
- Rollback capability
- **Requirements**: Design document deployment section

#### 24. Security Enhancements ❌
- PII redaction in logs
- KMS encryption for DynamoDB
- Input sanitization
- SQL injection prevention
- XSS prevention
- **Requirements**: Design document security section

#### 25. Performance Optimization ❌
- Parallel prompt fetching
- DynamoDB caching
- Lambda optimization
- Connection pooling
- **Requirements**: Design document performance section

---

### Testing (2 missing)

#### 26. Unit Tests ❌
- Validator unit tests
- Service unit tests
- Handler unit tests
- Mock-based testing
- **Requirements**: Design document testing section

#### 27. Performance Testing ❌
- Load testing (100, 500, 1000 concurrent)
- Stress testing
- Latency measurement
- Bottleneck identification
- **Requirements**: Design document testing section

---

### Advanced Features (3 missing)

#### 28. Multi-Language Support ❌
- Additional Lex bot locales
- Language detection
- Locale-specific prompts
- Locale-specific validation
- **Requirements**: Design document future enhancements

#### 29. DTMF Support ❌
- DTMF key mappings
- DTMF-only mode
- Hybrid voice + DTMF
- **Requirements**: Design document future enhancements

#### 30. Configuration UI ❌
- Web-based Dialog Module editor
- Visual intent compatibility checker
- Prompt management interface
- Configuration diff and rollback
- **Requirements**: Design document future enhancements

---

## 📊 Summary Statistics

**Total Features in Original Spec**: ~50+  
**Implemented in Pilot**: ~20 (40%)  
**Not Yet Implemented**: ~30 (60%)

### Breakdown by Category

| Category | Total | Implemented | Missing | % Complete |
|----------|-------|-------------|---------|------------|
| Intent Types | 8 | 5 | 3 | 63% |
| Core Services | 9 | 4 | 5 | 44% |
| Intent Enhancements | 8 | 4 | 4 | 50% |
| Configuration | 5 | 2 | 3 | 40% |
| Prompts | 4 | 2 | 2 | 50% |
| Monitoring | 5 | 2 | 3 | 40% |
| Infrastructure | 6 | 2 | 4 | 33% |
| Testing | 6 | 4 | 2 | 67% |
| Advanced Features | 3 | 0 | 3 | 0% |

---

## 🎯 Recommended Implementation Priority

### Phase 1: Production Hardening (High Priority)

**Critical for production deployment:**

1. **NMNI Handler** - Advanced retry logic with configurable limits
2. **Validation Services** - Comprehensive input validation
3. **Structured Logging** - PII redaction and comprehensive event logging
4. **Security Enhancements** - KMS encryption, input sanitization
5. **AlphanumericIntent** - Common use case for policy numbers, codes

**Estimated Effort**: 3-4 weeks  
**Business Value**: High - Required for production

### Phase 2: Enhanced Functionality (Medium Priority)

**Improves user experience and reduces errors:**

6. **Confirmation Utility** - Confidence-based verification
7. **RepeatIntent** - Replay last message
8. **Prompt Variations** - Natural-sounding variety
9. **Intent Compatibility Enforcement** - Prevent configuration errors
10. **Performance Optimization** - Faster response times

**Estimated Effort**: 2-3 weeks  
**Business Value**: Medium - Enhances quality

### Phase 3: Advanced Features (Low Priority)

**Nice-to-have features for specific use cases:**

11. **PicklistIntent with Bedrock** - AI-powered selection
12. **Wait/Resume functionality** - Pause conversations
13. **Multi-language support** - International deployment
14. **DTMF support** - Alternative input method
15. **Configuration UI** - Self-service management

**Estimated Effort**: 6-8 weeks  
**Business Value**: Low-Medium - Specific use cases

### Phase 4: Enterprise Features (Future)

**Long-term enhancements:**

16. **CI/CD Pipeline** - Automated deployment
17. **Terraform Infrastructure** - Multi-environment
18. **CloudWatch Dashboards** - Advanced monitoring
19. **Performance Testing** - Load and stress testing
20. **Unit Tests** - Comprehensive test coverage

**Estimated Effort**: 4-6 weeks  
**Business Value**: Low - Operational efficiency

---

## 📝 Notes

### What's Working Well in Pilot

✅ Context-based flow control  
✅ Dialog module configuration  
✅ Basic intent handling (digits, yesno)  
✅ Navigation intents (help, agent, mainmenu)  
✅ Amazon Connect integration  
✅ Session state management  
✅ Go Lambda performance  

### Key Architectural Decisions

- **YesNo uses transcript parsing** instead of slot (more robust)
- **Context TTL limited to 20 turns** (Lex V2 max)
- **Bot versioning required** (can't use DRAFT for aliases)
- **Context attributes required** (Lex V2 API requirement)

### Dependencies

- **AlphanumericIntent** → Validation Services
- **PicklistIntent** → Bedrock Service Integration
- **Wait/Resume** → Advanced Session Management
- **Confirmation Utility** → Multiple intent handlers
- **NMNI Handler** → All data collection intents

### Estimated Total Effort

- **Phase 1**: 3-4 weeks (Production Hardening)
- **Phase 2**: 2-3 weeks (Enhanced Functionality)
- **Phase 3**: 6-8 weeks (Advanced Features)
- **Phase 4**: 4-6 weeks (Enterprise Features)

**Total**: 15-21 weeks for complete implementation

---

## 🔗 Related Documents

- **requirements.md** - Complete requirements specification
- **design.md** - Comprehensive architecture design
- **tasks.md** - Detailed implementation tasks
- **AS-BUILT-SUMMARY.md** - What was actually built in pilot
- **../README.md** - Pilot implementation overview

---

**Document Version**: 1.0  
**Last Updated**: 2025-11-10  
**Status**: Feature Gap Analysis
