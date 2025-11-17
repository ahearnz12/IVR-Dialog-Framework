package main

import (
	"context"
	"encoding/json"
	"fmt"
	"strconv"
	"testing"
)

func TestDigitValidation(t *testing.T) {
	// Sample prompts and retries JSON from DynamoDB
	promptsJSON := `{"Initial":"Please enter your 4-digit PIN","NoMatch1":"I didn't get that. Please enter your 4-digit PIN","NoMatch2":"I'm sorry, I still didn't understand. Please enter your 4-digit PIN using the numbers 0 through 9","NoMatch3":"I am having trouble understanding your PIN. Let me transfer you to an agent who can help.","NoInput1":"I didn't hear anything. Please enter your 4-digit PIN","NoInput2":"I still didn't hear anything. Please enter your 4-digit PIN","NoInput3":"I am not receiving any input. Let me transfer you to an agent who can assist you.","FulfilmentComplete":"Thank you, I've received your PIN"}`
	retriesJSON := `{"NoMatch":3,"NoInput":3}`
	
	tests := []struct {
		name           string
		digitValue     string
		retryCount     string
		expectValid    bool
		expectMessage  string
		expectDialogAction string
		expectIntentState  string
		expectEscalation   bool
	}{
		{
			name:           "Valid 4-digit PIN",
			digitValue:     "1234",
			retryCount:     "0",
			expectValid:    true,
			expectDialogAction: "Close",
			expectIntentState:  "Fulfilled",
			expectEscalation:   false,
		},
		{
			name:           "Invalid - First Attempt (NoMatch1)",
			digitValue:     "123",
			retryCount:     "0",
			expectValid:    false,
			expectMessage:  "I didn't get that. Please enter your 4-digit PIN",
			expectDialogAction: "ElicitIntent",
			expectIntentState:  "InProgress",
			expectEscalation:   false,
		},
		{
			name:           "Invalid - Second Attempt (NoMatch2)",
			digitValue:     "12345",
			retryCount:     "1",
			expectValid:    false,
			expectMessage:  "I'm sorry, I still didn't understand. Please enter your 4-digit PIN using the numbers 0 through 9",
			expectDialogAction: "ElicitIntent",
			expectIntentState:  "InProgress",
			expectEscalation:   false,
		},
		{
			name:           "Invalid - Third Attempt (NoMatch3)",
			digitValue:     "123456",
			retryCount:     "2",
			expectValid:    false,
			expectMessage:  "I am having trouble understanding your PIN. Let me transfer you to an agent who can help.",
			expectDialogAction: "ElicitIntent",
			expectIntentState:  "InProgress",
			expectEscalation:   false,
		},
		{
			name:           "Invalid - Fourth Attempt (Max Retries Exceeded - Escalate)",
			digitValue:     "12",
			retryCount:     "3",
			expectValid:    false,
			expectMessage:  "",
			expectDialogAction: "Close",
			expectIntentState:  "Failed",
			expectEscalation:   true,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			event := LexEvent{
				SessionID:       "test-session",
				InputMode:       "Speech",
				InputTranscript: tt.digitValue,
				SessionState: SessionState{
					Intent: Intent{
						Name:  "DigitIntent",
						State: "ReadyForFulfillment",
						Slots: map[string]Slot{
							"DigitData": {
								Value: SlotValue{
									InterpretedValue: tt.digitValue,
									OriginalValue:    tt.digitValue,
								},
							},
						},
					},
					SessionAttributes: map[string]string{
						"DialogModuleId": "DM1000",
						"Prompts":        promptsJSON,
						"Retries":        retriesJSON,
						"retryCount":     tt.retryCount,
					},
				},
			}

			response, err := handler(context.Background(), event)
			if err != nil {
				t.Fatalf("Unexpected error: %v", err)
			}

			// Check dialog action
			if response.SessionState.DialogAction.Type != tt.expectDialogAction {
				t.Errorf("Expected dialog action %s, got %s", 
					tt.expectDialogAction, response.SessionState.DialogAction.Type)
			}
			
			// Check intent state
			if response.SessionState.Intent.State != tt.expectIntentState {
				t.Errorf("Expected intent state %s, got %s",
					tt.expectIntentState, response.SessionState.Intent.State)
			}

			// Check validation message for invalid cases
			if !tt.expectValid && !tt.expectEscalation {
				if len(response.Messages) == 0 {
					t.Error("Expected validation message, got none")
				} else if response.Messages[0].Content != tt.expectMessage {
					t.Errorf("Expected message '%s', got '%s'", 
						tt.expectMessage, response.Messages[0].Content)
				}
				
				// Check that DigitData was NOT stored
				if _, exists := response.SessionState.SessionAttributes["DigitData"]; exists {
					t.Error("DigitData should not be stored for invalid input")
				}
			}
			
			// Check escalation for max retries exceeded
			if tt.expectEscalation {
				navIntent := response.SessionState.SessionAttributes["navigationIntent"]
				if navIntent != "Rep" {
					t.Errorf("Expected navigationIntent=Rep for escalation, got %s", navIntent)
				}
				escalationReason := response.SessionState.SessionAttributes["escalationReason"]
				if escalationReason != "MaxNoMatchRetries" {
					t.Errorf("Expected escalationReason=MaxNoMatchRetries, got %s", escalationReason)
				}
			}

			// Check that valid input is stored
			if tt.expectValid {
				storedValue := response.SessionState.SessionAttributes["DigitData"]
				if storedValue != tt.digitValue {
					t.Errorf("Expected stored value %s, got %s", tt.digitValue, storedValue)
				}
				
				// Check intent state is Fulfilled
				if response.SessionState.Intent.State != "Fulfilled" {
					t.Errorf("Expected intent state Fulfilled, got %s", 
						response.SessionState.Intent.State)
				}
				
				// Check retry count was reset
				if response.SessionState.SessionAttributes["retryCount"] != "0" {
					t.Errorf("Expected retryCount to be reset to 0, got %s",
						response.SessionState.SessionAttributes["retryCount"])
				}
			} else if !tt.expectEscalation {
				// Check retry count was incremented for invalid input (but not escalated)
				expectedRetryCount := fmt.Sprintf("%d", mustAtoi(tt.retryCount)+1)
				actualRetryCount := response.SessionState.SessionAttributes["retryCount"]
				if actualRetryCount != expectedRetryCount {
					t.Errorf("Expected retryCount %s, got %s", expectedRetryCount, actualRetryCount)
				}
			}

			// Print response for manual inspection
			jsonBytes, _ := json.MarshalIndent(response, "", "  ")
			t.Logf("Response:\n%s", string(jsonBytes))
		})
	}
}

func mustAtoi(s string) int {
	i, _ := strconv.Atoi(s)
	return i
}

func TestDigitValidationManual(t *testing.T) {
	fmt.Println("\n=== Manual Test Output ===")
	fmt.Println()
	
	testCases := []struct {
		name  string
		value string
	}{
		{"Valid 4-digit PIN", "1234"},
		{"Invalid - Too Short", "123"},
		{"Invalid - Too Long", "12345"},
	}
	
	for _, tc := range testCases {
		fmt.Printf("--- %s ---\n", tc.name)
		
		event := LexEvent{
			SessionID:       "test-session",
			InputMode:       "Speech",
			InputTranscript: tc.value,
			SessionState: SessionState{
				Intent: Intent{
					Name:  "DigitIntent",
					State: "ReadyForFulfillment",
					Slots: map[string]Slot{
						"DigitData": {
							Value: SlotValue{
								InterpretedValue: tc.value,
								OriginalValue:    tc.value,
							},
						},
					},
				},
				SessionAttributes: map[string]string{
					"DialogModuleId": "DM1000",
				},
			},
		}
		
		response, _ := handler(context.Background(), event)
		
		fmt.Printf("Input: %s\n", tc.value)
		fmt.Printf("Dialog Action: %s\n", response.SessionState.DialogAction.Type)
		fmt.Printf("Intent State: %s\n", response.SessionState.Intent.State)
		
		if len(response.Messages) > 0 {
			fmt.Printf("Message: %s\n", response.Messages[0].Content)
		}
		
		if digitData, ok := response.SessionState.SessionAttributes["DigitData"]; ok {
			fmt.Printf("Stored DigitData: %s\n", digitData)
		} else {
			fmt.Println("DigitData: Not stored (validation failed)")
		}
		
		fmt.Println()
	}
}
