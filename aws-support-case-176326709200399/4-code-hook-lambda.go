package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"strconv"
	"strings"

	"github.com/aws/aws-lambda-go/lambda"
)

// LexEvent represents the input from Amazon Lex V2
type LexEvent struct {
	SessionID        string       `json:"sessionId"`
	InputMode        string       `json:"inputMode"`
	InputTranscript  string       `json:"inputTranscript"`
	SessionState     SessionState `json:"sessionState"`
	Interpretations  []interface{} `json:"interpretations"`
	InvocationSource string       `json:"invocationSource"`
}

// SessionState contains the current state of the Lex session
type SessionState struct {
	Intent            Intent            `json:"intent"`
	SessionAttributes map[string]string `json:"sessionAttributes"`
	ActiveContexts    []ActiveContext   `json:"activeContexts"`
}

// Intent represents the detected intent
type Intent struct {
	Name  string          `json:"name"`
	State string          `json:"state"`
	Slots map[string]Slot `json:"slots"`
}

// Slot represents a slot value
type Slot struct {
	Value     SlotValue              `json:"value"`
	Shape     string                 `json:"shape,omitempty"`
	Values    []map[string]SlotValue `json:"values,omitempty"`
}

// SlotValue contains the interpreted value
type SlotValue struct {
	OriginalValue    string `json:"originalValue"`
	InterpretedValue string `json:"interpretedValue"`
	ResolvedValues   []string `json:"resolvedValues,omitempty"`
}

// ActiveContext represents a Lex context
type ActiveContext struct {
	Name              string            `json:"name"`
	TimeToLive        TimeToLive        `json:"timeToLive"`
	ContextAttributes map[string]string `json:"contextAttributes"`
}

// TimeToLive specifies context lifetime
type TimeToLive struct {
	TurnsToLive         int `json:"turnsToLive"`
	TimeToLiveInSeconds int `json:"timeToLiveInSeconds"`
}

// LexResponse represents the output to Amazon Lex V2
type LexResponse struct {
	SessionState ResponseSessionState `json:"sessionState"`
	Messages     []Message            `json:"messages,omitempty"`
}

// ResponseSessionState contains the response session state
type ResponseSessionState struct {
	DialogAction      DialogAction      `json:"dialogAction"`
	Intent            Intent            `json:"intent"`
	SessionAttributes map[string]string `json:"sessionAttributes"`
	ActiveContexts    []ActiveContext   `json:"activeContexts,omitempty"`
}

// DialogAction specifies what Lex should do next
type DialogAction struct {
	Type string `json:"type"`
}

// Message represents a message to the user
type Message struct {
	ContentType string `json:"contentType"`
	Content     string `json:"content"`
}

func handler(ctx context.Context, event LexEvent) (*LexResponse, error) {
	log.Printf("Processing intent: %s, state: %s, mode: %s, source: %s",
		event.SessionState.Intent.Name,
		event.SessionState.Intent.State,
		event.InputMode,
		event.InvocationSource)

	intentName := event.SessionState.Intent.Name
	
	// Handle empty intent name
	if intentName == "" {
		log.Println("Empty intent name - returning close response")
		return &LexResponse{
			SessionState: ResponseSessionState{
				DialogAction: DialogAction{Type: "Close"},
				Intent: Intent{
					Name:  "FallbackIntent",
					State: "Failed",
				},
				SessionAttributes: event.SessionState.SessionAttributes,
			},
		}, nil
	}

	// Route to appropriate handler based on intent
	switch intentName {
	case "digits", "DigitIntent":
		return handleDigitIntent(event)
	case "alphanumeric", "AlphanumericIntent":
		return handleAlphanumericIntent(event)
	case "yesno", "YesNoIntent":
		return handleYesNoIntent(event)
	case "picklist", "PicklistIntent":
		return handlePicklistIntent(event)
	case "wait", "WaitIntent":
		return handleWaitIntent(event)
	case "resume", "ResumeIntent":
		return handleResumeIntent(event)
	case "help", "HelpIntent":
		return handleHelpIntent(event)
	case "agent", "RepIntent":
		return handleRepIntent(event)
	case "mainmenu", "MainMenuIntent":
		return handleMainMenuIntent(event)
	case "repeat", "RepeatIntent":
		return handleRepeatIntent(event)
	case "FallbackIntent":
		return handleFallbackIntent(event)
	default:
		log.Printf("Unknown intent: %s", intentName)
		return closeIntent(intentName, "Failed", event.SessionState.SessionAttributes), nil
	}
}

// ============================================================================
// Intent Handlers
// ============================================================================

func handleDigitIntent(event LexEvent) (*LexResponse, error) {
	slots := event.SessionState.Intent.Slots
	sessionAttrs := event.SessionState.SessionAttributes

	// Extract digit slot value
	dialogModuleID := sessionAttrs["DialogModuleId"]
	digitSlot, ok := slots["DigitData"]
	if !ok || digitSlot.Value.InterpretedValue == "" {
		log.Println("No digit value provided - checking input transcript")
		
		// Check if the user provided input in the transcript
		if event.InputTranscript != "" {
			log.Printf("Using input transcript as digit value: %s", event.InputTranscript)
			// Manually set the slot value from the transcript
			digitValue := event.InputTranscript
			
			// Get digit constraints from session attributes
			var constraints map[string]interface{}
			if constraintsJSON, ok := sessionAttrs["DigitConstraints"]; ok {
				json.Unmarshal([]byte(constraintsJSON), &constraints)
			}
			
			// Validate based on constraints
			isValid := true
			if constraints != nil {
				if minDigits, ok := constraints["MinDigits"].(float64); ok {
					if len(digitValue) < int(minDigits) {
						isValid = false
						log.Printf("Validation failed: too short (min %d)", int(minDigits))
					}
				}
				if maxDigits, ok := constraints["MaxDigits"].(float64); ok {
					if len(digitValue) > int(maxDigits) {
						isValid = false
						log.Printf("Validation failed: too long (max %d)", int(maxDigits))
					}
				}
			}
			
			if isValid {
				// Valid input - store and close
				sessionAttrs["DigitData"] = digitValue
				dialogModuleID := sessionAttrs["DialogModuleId"]
				sessionAttrs[fmt.Sprintf("%s_value", dialogModuleID)] = digitValue
				sessionAttrs[fmt.Sprintf("%s_complete", dialogModuleID)] = "true"
				sessionAttrs["retryCount"] = "0"
				
				log.Printf("Digit validation passed: %s", digitValue)
				
				return &LexResponse{
					SessionState: ResponseSessionState{
						DialogAction: DialogAction{Type: "Close"},
						Intent: Intent{
							Name:  event.SessionState.Intent.Name,
							State: "Fulfilled",
						},
						SessionAttributes: sessionAttrs,
					},
				}, nil
			}
		}
		
		// No valid input - handle NoInput retry with custom prompts
		log.Println("No valid digit input found - handling NoInput retry")
		
		// Get NoInput prompt from session attributes
		noInputPrompt, retryCount, maxRetriesExceeded := getNoInputPrompt(sessionAttrs)
		sessionAttrs["retryCount"] = fmt.Sprintf("%d", retryCount)
		
		// If max retries exceeded, escalate to error handler
		if maxRetriesExceeded {
			log.Printf("Max NoInput retries exceeded, setting navigationIntent to Rep for escalation")
			sessionAttrs["navigationIntent"] = "Rep"
			sessionAttrs["escalationReason"] = "MaxNoInputRetries"
			
			return &LexResponse{
				SessionState: ResponseSessionState{
					DialogAction: DialogAction{Type: "Close"},
					Intent: Intent{
						Name:  event.SessionState.Intent.Name,
						State: "Failed",
					},
					SessionAttributes: sessionAttrs,
				},
			}, nil
		}
		
		log.Printf("Using NoInput prompt (retry %d): %s", retryCount, noInputPrompt)
		
		// Return NoInput prompt and re-elicit the slot
		return &LexResponse{
			SessionState: ResponseSessionState{
				DialogAction: DialogAction{Type: "ElicitIntent"},
				Intent: Intent{
					Name:  event.SessionState.Intent.Name,
					State: "InProgress",
					Slots: slots,
				},
				SessionAttributes: sessionAttrs,
				ActiveContexts:    buildContexts("digit"),
			},
			Messages: []Message{
				{
					ContentType: "PlainText",
					Content:     noInputPrompt,
				},
			},
		}, nil
	}

	digitValue := digitSlot.Value.InterpretedValue
	log.Printf("Collected digit value: %s", digitValue)

	// Validate digit input length (e.g., 4-digit PIN)
	if len(digitValue) != 4 {
		log.Printf("Validation failed: expected 4 digits, got %d", len(digitValue))
		
		// Get NoMatch prompt from session attributes
		noMatchPrompt, retryCount, maxRetriesExceeded := getNoMatchPrompt(sessionAttrs)
		sessionAttrs["retryCount"] = fmt.Sprintf("%d", retryCount)
		
		// If max retries exceeded, escalate to error handler
		if maxRetriesExceeded {
			log.Printf("Max retries exceeded, setting navigationIntent to Rep for escalation")
			sessionAttrs["navigationIntent"] = "Rep"
			sessionAttrs["escalationReason"] = "MaxNoMatchRetries"
			
			return &LexResponse{
				SessionState: ResponseSessionState{
					DialogAction: DialogAction{Type: "Close"},
					Intent: Intent{
						Name:  event.SessionState.Intent.Name,
						State: "Failed",
					},
					SessionAttributes: sessionAttrs,
				},
			}, nil
		}
		
		log.Printf("Using NoMatch prompt (retry %d): %s", retryCount, noMatchPrompt)
		
		// Return validation error and re-elicit the slot
		return &LexResponse{
			SessionState: ResponseSessionState{
				DialogAction: DialogAction{Type: "ElicitIntent"},
				Intent: Intent{
					Name:  event.SessionState.Intent.Name,
					State: "InProgress",
					Slots: slots,
				},
				SessionAttributes: sessionAttrs,
				ActiveContexts:    buildContexts("digit"),
			},
			Messages: []Message{
				{
					ContentType: "PlainText",
					Content:     noMatchPrompt,
				},
			},
		}, nil
	}
	
	// Reset retry count on successful validation
	sessionAttrs["retryCount"] = "0"

	// Store result in session attributes
	sessionAttrs["DigitData"] = digitValue
	sessionAttrs[fmt.Sprintf("%s_value", dialogModuleID)] = digitValue
	sessionAttrs[fmt.Sprintf("%s_complete", dialogModuleID)] = "true"

	// Determine next context based on dialog flow
	nextContext := getNextContext(sessionAttrs)
	
	return &LexResponse{
		SessionState: ResponseSessionState{
			DialogAction: DialogAction{Type: "Close"},
			Intent: Intent{
				Name:  event.SessionState.Intent.Name,
				State: "Fulfilled",
			},
			SessionAttributes: sessionAttrs,
			ActiveContexts:    buildContexts(nextContext),
		},
	}, nil
}

func handleAlphanumericIntent(event LexEvent) (*LexResponse, error) {
	slots := event.SessionState.Intent.Slots
	sessionAttrs := event.SessionState.SessionAttributes

	alphaSlot, ok := slots["AlphanumericData"]
	if !ok || alphaSlot.Value.InterpretedValue == "" {
		return elicitIntent(sessionAttrs), nil
	}

	alphaValue := alphaSlot.Value.InterpretedValue
	log.Printf("Collected alphanumeric value: %s", alphaValue)

	dialogModuleID := sessionAttrs["DialogModuleId"]
	sessionAttrs["AlphanumericData"] = alphaValue
	sessionAttrs[fmt.Sprintf("%s_value", dialogModuleID)] = alphaValue
	sessionAttrs[fmt.Sprintf("%s_complete", dialogModuleID)] = "true"

	return closeIntent("AlphanumericIntent", "Fulfilled", sessionAttrs), nil
}

func handleYesNoIntent(event LexEvent) (*LexResponse, error) {
	sessionAttrs := event.SessionState.SessionAttributes
	
	// Get the user's input from the transcript
	inputTranscript := event.InputTranscript
	log.Printf("YesNo intent - input transcript: %s", inputTranscript)
	
	// Determine yes/no from transcript (case-insensitive)
	yesNoValue := "no"
	lowerInput := strings.ToLower(inputTranscript)
	
	// Check for numeric DTMF input (1 = yes, 2 = no)
	if lowerInput == "1" {
		yesNoValue = "yes"
		log.Printf("Detected DTMF '1' - interpreting as 'yes'")
	} else if lowerInput == "2" {
		yesNoValue = "no"
		log.Printf("Detected DTMF '2' - interpreting as 'no'")
	} else if strings.Contains(lowerInput, "yes") || strings.Contains(lowerInput, "yeah") || 
	   strings.Contains(lowerInput, "yep") || strings.Contains(lowerInput, "sure") ||
	   strings.Contains(lowerInput, "correct") || strings.Contains(lowerInput, "right") {
		yesNoValue = "yes"
	}
	
	// Also check slot if it exists
	slots := event.SessionState.Intent.Slots
	if yesNoSlot, ok := slots["YesNoData"]; ok && yesNoSlot.Value.InterpretedValue != "" {
		interpretedValue := yesNoSlot.Value.InterpretedValue
		if interpretedValue == "yes" || interpretedValue == "Confirmed" {
			yesNoValue = "yes"
		}
	}

	log.Printf("Collected yes/no value: %s", yesNoValue)

	dialogModuleID := sessionAttrs["DialogModuleId"]
	sessionAttrs["YNResult"] = yesNoValue
	sessionAttrs[fmt.Sprintf("%s_value", dialogModuleID)] = yesNoValue
	sessionAttrs[fmt.Sprintf("%s_complete", dialogModuleID)] = "true"

	// Determine next context based on dialog flow
	nextContext := getNextContext(sessionAttrs)
	
	return &LexResponse{
		SessionState: ResponseSessionState{
			DialogAction: DialogAction{Type: "Close"},
			Intent: Intent{
				Name:  event.SessionState.Intent.Name,
				State: "Fulfilled",
			},
			SessionAttributes: sessionAttrs,
			ActiveContexts:    buildContexts(nextContext),
		},
	}, nil
}

func handlePicklistIntent(event LexEvent) (*LexResponse, error) {
	// TODO: Implement Bedrock integration for picklist
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Picklist intent - not yet implemented")
	return closeIntent("PicklistIntent", "Fulfilled", sessionAttrs), nil
}

func handleWaitIntent(event LexEvent) (*LexResponse, error) {
	// TODO: Implement wait/resume logic
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Wait intent - not yet implemented")
	return closeIntent("WaitIntent", "Fulfilled", sessionAttrs), nil
}

func handleResumeIntent(event LexEvent) (*LexResponse, error) {
	// TODO: Implement resume logic
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Resume intent - not yet implemented")
	return closeIntent("ResumeIntent", "Fulfilled", sessionAttrs), nil
}

func handleHelpIntent(event LexEvent) (*LexResponse, error) {
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Help intent triggered")

	// Store help invocation
	sessionAttrs["navigationIntent"] = "Help"

	return closeIntent(event.SessionState.Intent.Name, "Fulfilled", sessionAttrs), nil
}

func handleRepIntent(event LexEvent) (*LexResponse, error) {
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Rep intent triggered - transferring to agent")

	// Store rep-out information
	sessionAttrs["navigationIntent"] = "Rep"

	return closeIntent(event.SessionState.Intent.Name, "Fulfilled", sessionAttrs), nil
}

func handleMainMenuIntent(event LexEvent) (*LexResponse, error) {
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Main menu intent triggered")

	// Store main menu navigation
	sessionAttrs["navigationIntent"] = "MainMenu"

	return closeIntent(event.SessionState.Intent.Name, "Fulfilled", sessionAttrs), nil
}

func handleRepeatIntent(event LexEvent) (*LexResponse, error) {
	sessionAttrs := event.SessionState.SessionAttributes
	log.Println("Repeat intent triggered")

	// TODO: Implement repeat last message logic
	sessionAttrs["navigationIntent"] = "Repeat"

	return closeIntent("RepeatIntent", "Fulfilled", sessionAttrs), nil
}

func handleFallbackIntent(event LexEvent) (*LexResponse, error) {
	sessionAttrs := event.SessionState.SessionAttributes
	log.Printf("Fallback intent triggered with input: %s", event.InputTranscript)

	// Store fallback information
	sessionAttrs["fallbackReason"] = "UnrecognizedInput"
	sessionAttrs["fallbackInput"] = event.InputTranscript

	return closeIntent("FallbackIntent", "Failed", sessionAttrs), nil
}

// ============================================================================
// Response Builders
// ============================================================================

func closeIntent(intentName, state string, sessionAttrs map[string]string) *LexResponse {
	return &LexResponse{
		SessionState: ResponseSessionState{
			DialogAction: DialogAction{Type: "Close"},
			Intent: Intent{
				Name:  intentName,
				State: state,
			},
			SessionAttributes: sessionAttrs,
			ActiveContexts:    []ActiveContext{}, // Clear contexts when closing
		},
	}
}

func closeIntentWithContext(intentName, state string, sessionAttrs map[string]string, contextName string) *LexResponse {
	contexts := []ActiveContext{}
	if contextName != "" {
		contexts = append(contexts, ActiveContext{
			Name: contextName,
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
		})
	}
	
	return &LexResponse{
		SessionState: ResponseSessionState{
			DialogAction: DialogAction{Type: "Close"},
			Intent: Intent{
				Name:  intentName,
				State: state,
			},
			SessionAttributes: sessionAttrs,
			ActiveContexts:    contexts,
		},
	}
}

func elicitIntent(sessionAttrs map[string]string) *LexResponse {
	return &LexResponse{
		SessionState: ResponseSessionState{
			DialogAction:      DialogAction{Type: "Close"},
			Intent: Intent{
				Name:  "FallbackIntent",
				State: "Failed",
			},
			SessionAttributes: sessionAttrs,
		},
	}
}

func elicitSlot(intentName, slotName string, sessionAttrs map[string]string) *LexResponse {
	return &LexResponse{
		SessionState: ResponseSessionState{
			DialogAction: DialogAction{
				Type: "ElicitSlot",
			},
			Intent: Intent{
				Name: intentName,
			},
			SessionAttributes: sessionAttrs,
		},
	}
}

// getNextContext determines which context to activate based on dialog configuration
// This should be called after an intent is fulfilled to set up the next expected input
func getNextContext(sessionAttrs map[string]string) string {
	// Check if dialog module is complete
	dialogModuleID := sessionAttrs["DialogModuleId"]
	if sessionAttrs[fmt.Sprintf("%s_complete", dialogModuleID)] == "true" {
		return "" // No context needed, dialog is complete
	}

	// Parse intents configuration to determine next context
	// For now, return empty - this will be enhanced when we integrate with dialog flow
	return ""
}

// getNoInputPrompt retrieves the appropriate NoInput prompt based on retry count
// Returns the prompt message, the incremented retry count, and whether max retries exceeded
func getNoInputPrompt(sessionAttrs map[string]string) (string, int, bool) {
	// Get current retry count
	retryCountStr := sessionAttrs["retryCount"]
	retryCount := 0
	if retryCountStr != "" {
		if count, err := strconv.Atoi(retryCountStr); err == nil {
			retryCount = count
		}
	}
	
	// Increment retry count
	retryCount++
	
	// Get max retries from session attributes
	maxRetries := 2 // default
	retriesJSON := sessionAttrs["Retries"]
	if retriesJSON != "" {
		var retries map[string]int
		if err := json.Unmarshal([]byte(retriesJSON), &retries); err == nil {
			if noInputRetries, ok := retries["NoInput"]; ok {
				maxRetries = noInputRetries
				log.Printf("Loaded maxRetries for NoInput from config: %d", maxRetries)
			}
		} else {
			log.Printf("Error parsing Retries JSON: %v", err)
		}
	}
	
	log.Printf("NoInput retry check: retryCount=%d, maxRetries=%d", retryCount, maxRetries)
	
	// Check if max retries exceeded
	if retryCount > maxRetries {
		log.Printf("Max NoInput retries (%d) exceeded, escalating", maxRetries)
		return "", retryCount, true
	}
	
	// Parse prompts from session attributes
	promptsJSON := sessionAttrs["Prompts"]
	if promptsJSON == "" {
		log.Println("Warning: No prompts found in session attributes, using default")
		return "I didn't hear you. Please try again.", retryCount, false
	}
	
	var prompts map[string]string
	if err := json.Unmarshal([]byte(promptsJSON), &prompts); err != nil {
		log.Printf("Error parsing prompts JSON: %v", err)
		return "I didn't hear you. Please try again.", retryCount, false
	}
	
	// Select appropriate NoInput prompt based on retry count
	promptKey := fmt.Sprintf("NoInput%d", retryCount)
	
	// If specific retry prompt doesn't exist, use the last available one
	prompt, ok := prompts[promptKey]
	if !ok {
		// Fall back to NoInput2 or NoInput1
		if retryCount > 2 {
			prompt, ok = prompts["NoInput3"]
			if !ok {
				prompt, ok = prompts["NoInput2"]
			}
		} else if retryCount > 1 {
			prompt, ok = prompts["NoInput2"]
		} else {
			prompt, ok = prompts["NoInput1"]
		}
		
		if !ok {
			log.Printf("Warning: NoInput prompts not found, using default")
			return "I didn't hear you. Please try again.", retryCount, false
		}
	}
	
	return prompt, retryCount, false
}

// getNoMatchPrompt retrieves the appropriate NoMatch prompt based on retry count
// Returns the prompt message, the incremented retry count, and whether max retries exceeded
func getNoMatchPrompt(sessionAttrs map[string]string) (string, int, bool) {
	// Get current retry count
	retryCountStr := sessionAttrs["retryCount"]
	retryCount := 0
	if retryCountStr != "" {
		if count, err := strconv.Atoi(retryCountStr); err == nil {
			retryCount = count
		}
	}
	
	// Increment retry count
	retryCount++
	
	// Get max retries from session attributes
	maxRetries := 2 // default changed to 2
	retriesJSON := sessionAttrs["Retries"]
	if retriesJSON != "" {
		var retries map[string]int
		if err := json.Unmarshal([]byte(retriesJSON), &retries); err == nil {
			if noMatchRetries, ok := retries["NoMatch"]; ok {
				maxRetries = noMatchRetries
				log.Printf("Loaded maxRetries from config: %d", maxRetries)
			}
		} else {
			log.Printf("Error parsing Retries JSON: %v", err)
		}
	}
	
	log.Printf("Retry check: retryCount=%d, maxRetries=%d", retryCount, maxRetries)
	
	// Check if max retries exceeded
	if retryCount > maxRetries {
		log.Printf("Max retries (%d) exceeded, escalating", maxRetries)
		return "", retryCount, true
	}
	
	// Parse prompts from session attributes
	promptsJSON := sessionAttrs["Prompts"]
	if promptsJSON == "" {
		log.Println("Warning: No prompts found in session attributes, using default")
		return "Please enter exactly 4 digits for your PIN.", retryCount, false
	}
	
	var prompts map[string]string
	if err := json.Unmarshal([]byte(promptsJSON), &prompts); err != nil {
		log.Printf("Error parsing prompts JSON: %v", err)
		return "Please enter exactly 4 digits for your PIN.", retryCount, false
	}
	
	// Select appropriate NoMatch prompt based on retry count
	promptKey := fmt.Sprintf("NoMatch%d", retryCount)
	
	// If specific retry prompt doesn't exist, use the last available one
	prompt, ok := prompts[promptKey]
	if !ok {
		// Fall back to NoMatch2 or NoMatch1
		if retryCount > 2 {
			prompt, ok = prompts["NoMatch3"]
			if !ok {
				prompt, ok = prompts["NoMatch2"]
			}
		} else if retryCount > 1 {
			prompt, ok = prompts["NoMatch2"]
		} else {
			prompt, ok = prompts["NoMatch1"]
		}
		
		if !ok {
			log.Printf("Warning: NoMatch prompts not found, using default")
			return "Please enter exactly 4 digits for your PIN.", retryCount, false
		}
	}
	
	return prompt, retryCount, false
}

// buildContexts creates context list with always-available navigation intents
func buildContexts(primaryContext string) []ActiveContext {
	contexts := []ActiveContext{}
	
	// Add primary context if specified
	if primaryContext != "" {
		contexts = append(contexts, ActiveContext{
			Name: primaryContext,
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
			ContextAttributes: map[string]string{},
		})
	}
	
	// Always enable navigation intents (help, agent, mainmenu)
	navigationContexts := []string{"help", "agent", "mainmenu"}
	for _, ctx := range navigationContexts {
		contexts = append(contexts, ActiveContext{
			Name: ctx,
			TimeToLive: TimeToLive{
				TurnsToLive:         20, // Max allowed is 20
				TimeToLiveInSeconds: 3600,
			},
			ContextAttributes: map[string]string{},
		})
	}
	
	return contexts
}

func main() {
	lambda.Start(handler)
}
