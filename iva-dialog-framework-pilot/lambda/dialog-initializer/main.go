package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"os"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/feature/dynamodb/attributevalue"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb/types"
	"github.com/aws/aws-sdk-go-v2/service/lexruntimev2"
	ltypes "github.com/aws/aws-sdk-go-v2/service/lexruntimev2/types"
)

// InitializerEvent represents the input from Amazon Connect
type InitializerEvent struct {
	Details struct {
		ContactData struct {
			ContactID  string            `json:"ContactId"`
			Attributes map[string]string `json:"Attributes"`
		} `json:"ContactData"`
		Parameters map[string]string `json:"Parameters"`
	} `json:"Details"`
}

// DialogConfig represents a Dialog Module configuration from DynamoDB
type DialogConfig struct {
	DialogModuleID   string                 `dynamodbav:"DialogModuleId"`
	Feature          string                 `dynamodbav:"Feature"`
	Description      string                 `dynamodbav:"Description"`
	Intents          map[string]interface{} `dynamodbav:"Intents"`
	Prompts          map[string]string      `dynamodbav:"Prompts"`
	Retries          map[string]int         `dynamodbav:"Retries"`
	Timeouts         map[string]int         `dynamodbav:"Timeouts"`
	BargeIn          bool                   `dynamodbav:"BargeIn"`
	DigitConstraints map[string]interface{} `dynamodbav:"DigitConstraints"`
	AlphaConstraints map[string]interface{} `dynamodbav:"AlphaConstraints"`
}

// InitializerResponse represents the output to Amazon Connect
// Connect expects individual attributes at root level, not nested
// Each field becomes $.External.FieldName in the contact flow
type InitializerResponse map[string]interface{}

// ActiveContext represents a Lex input context
type ActiveContext struct {
	Name       string     `json:"name"`
	TimeToLive TimeToLive `json:"timeToLive"`
}

// TimeToLive specifies how long a context remains active
type TimeToLive struct {
	TurnsToLive         int `json:"turnsToLive"`
	TimeToLiveInSeconds int `json:"timeToLiveInSeconds"`
}

var (
	ddbClient   *dynamodb.Client
	lexClient   *lexruntimev2.Client
	configTable string
	stateTable  string
	promptTable string
	botId       string
	botAliasId  string
	localeId    string
)

func init() {
	// Load AWS configuration
	cfg, err := config.LoadDefaultConfig(context.TODO())
	if err != nil {
		log.Fatalf("Unable to load AWS config: %v", err)
	}

	ddbClient = dynamodb.NewFromConfig(cfg)
	lexClient = lexruntimev2.NewFromConfig(cfg)
	
	configTable = os.Getenv("CONFIG_TABLE")
	stateTable = os.Getenv("STATE_TABLE")
	promptTable = os.Getenv("PROMPT_TABLE")
	botId = os.Getenv("BOT_ID")
	botAliasId = os.Getenv("BOT_ALIAS_ID")
	localeId = os.Getenv("LOCALE_ID")

	log.Printf("Initialized with tables: config=%s, state=%s, prompt=%s",
		configTable, stateTable, promptTable)
	log.Printf("Lex bot: %s, alias: %s, locale: %s", botId, botAliasId, localeId)
}

func handler(ctx context.Context, event InitializerEvent) (*InitializerResponse, error) {
	// Extract parameters from Connect's standard format
	dialogModuleID := event.Details.Parameters["DialogModuleId"]
	contactID := event.Details.ContactData.ContactID
	
	log.Printf("Initializing dialog: ContactId=%s, DialogModuleId=%s", contactID, dialogModuleID)
	
	if dialogModuleID == "" {
		return nil, fmt.Errorf("DialogModuleId is required")
	}

	// Fetch Dialog Module configuration from DynamoDB
	dialogConfig, err := fetchDialogConfig(ctx, dialogModuleID)
	if err != nil {
		return nil, fmt.Errorf("failed to fetch dialog config: %w", err)
	}

	// Build session attributes
	sessionAttrs, err := buildSessionAttributes(dialogConfig, contactID)
	if err != nil {
		return nil, fmt.Errorf("failed to build session attributes: %w", err)
	}

	// Build active contexts based on enabled intents
	activeContexts := buildActiveContexts(dialogConfig)

	log.Printf("Initialized session with %d contexts", len(activeContexts))

	// Initialize Lex session with PutSession API
	// This sets the contexts and session attributes before Connect invokes the bot
	err = initializeLexSession(ctx, contactID, sessionAttrs, activeContexts)
	if err != nil {
		return nil, fmt.Errorf("failed to initialize Lex session: %w", err)
	}

	// Return individual attributes at root level for Connect
	// Connect will store each as $.External.AttributeName
	response := InitializerResponse{}
	
	// Add all session attributes as individual fields
	for key, value := range sessionAttrs {
		response[key] = value
	}
	
	// Extract and add the initial prompt text for Connect to play
	// Contact flow expects $.External.prompt
	if initialPrompt, ok := dialogConfig.Prompts["Initial"]; ok {
		response["prompt"] = initialPrompt
	} else {
		response["prompt"] = dialogConfig.Description // Fallback to description
	}
	
	// Add BargeIn setting for Connect to control prompt interruptibility
	response["BargeIn"] = fmt.Sprintf("%t", dialogConfig.BargeIn)
	
	// Add activeContexts as a JSON string (Connect can't handle complex objects)
	activeContextsJSON, _ := json.Marshal(activeContexts)
	response["activeContexts"] = string(activeContextsJSON)
	
	// Also return sessionAttributes as a JSON string for Lex
	sessionAttrsJSON, _ := json.Marshal(sessionAttrs)
	response["sessionAttributes"] = string(sessionAttrsJSON)

	return &response, nil
}

func initializeLexSession(ctx context.Context, sessionId string, sessionAttrs map[string]string, activeContexts []ActiveContext) error {
	// Convert ActiveContext to Lex types
	lexContexts := make([]ltypes.ActiveContext, len(activeContexts))
	for i, ac := range activeContexts {
		lexContexts[i] = ltypes.ActiveContext{
			Name: aws.String(ac.Name),
			TimeToLive: &ltypes.ActiveContextTimeToLive{
				TurnsToLive:         aws.Int32(int32(ac.TimeToLive.TurnsToLive)),
				TimeToLiveInSeconds: aws.Int32(int32(ac.TimeToLive.TimeToLiveInSeconds)),
			},
			ContextAttributes: map[string]string{},
		}
	}

	// Call PutSession to initialize the Lex session
	// Note: We don't set DialogAction here - Connect will handle the initial invocation
	_, err := lexClient.PutSession(ctx, &lexruntimev2.PutSessionInput{
		BotId:      aws.String(botId),
		BotAliasId: aws.String(botAliasId),
		LocaleId:   aws.String(localeId),
		SessionId:  aws.String(sessionId),
		SessionState: &ltypes.SessionState{
			SessionAttributes: sessionAttrs,
			ActiveContexts:    lexContexts,
		},
	})

	if err != nil {
		return fmt.Errorf("PutSession failed: %w", err)
	}

	log.Printf("Lex session initialized: sessionId=%s, contexts=%d", sessionId, len(lexContexts))
	return nil
}

func fetchDialogConfig(ctx context.Context, dialogModuleID string) (*DialogConfig, error) {
	result, err := ddbClient.GetItem(ctx, &dynamodb.GetItemInput{
		TableName: &configTable,
		Key: map[string]types.AttributeValue{
			"DialogModuleId": &types.AttributeValueMemberS{Value: dialogModuleID},
		},
	})
	if err != nil {
		return nil, fmt.Errorf("DynamoDB GetItem failed: %w", err)
	}

	if result.Item == nil {
		return nil, fmt.Errorf("dialog module not found: %s", dialogModuleID)
	}

	var config DialogConfig
	err = attributevalue.UnmarshalMap(result.Item, &config)
	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal config: %w", err)
	}

	return &config, nil
}

func buildSessionAttributes(config *DialogConfig, contactID string) (map[string]string, error) {
	// Convert complex objects to JSON strings for session attributes
	intentsJSON, err := json.Marshal(config.Intents)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal intents: %w", err)
	}

	promptsJSON, err := json.Marshal(config.Prompts)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal prompts: %w", err)
	}

	retriesJSON, err := json.Marshal(config.Retries)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal retries: %w", err)
	}

	sessionAttrs := map[string]string{
		"DialogModuleId": config.DialogModuleID,
		"ContactId":      contactID,
		"Intents":        string(intentsJSON),
		"Prompts":        string(promptsJSON),
		"Retries":        string(retriesJSON),
		"retryCount":     "0",
		"Feature":        config.Feature,
		"Description":    config.Description,
	}

	// Add optional attributes
	if config.DigitConstraints != nil {
		constraintsJSON, _ := json.Marshal(config.DigitConstraints)
		sessionAttrs["DigitConstraints"] = string(constraintsJSON)
	}

	if config.AlphaConstraints != nil {
		constraintsJSON, _ := json.Marshal(config.AlphaConstraints)
		sessionAttrs["AlphaConstraints"] = string(constraintsJSON)
	}

	if config.Timeouts != nil {
		timeoutsJSON, _ := json.Marshal(config.Timeouts)
		sessionAttrs["Timeouts"] = string(timeoutsJSON)
	}

	sessionAttrs["BargeIn"] = fmt.Sprintf("%t", config.BargeIn)

	return sessionAttrs, nil
}

func buildActiveContexts(config *DialogConfig) []ActiveContext {
	contexts := []ActiveContext{}

	// Check each intent and add context if enabled
	if isIntentEnabled(config.Intents, "Digit") {
		contexts = append(contexts, ActiveContext{
			Name: "digit",
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
		})
	}

	if isIntentEnabled(config.Intents, "Alphanumeric") {
		contexts = append(contexts, ActiveContext{
			Name: "alphanumeric",
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
		})
	}

	if isIntentEnabled(config.Intents, "YesNo") {
		contexts = append(contexts, ActiveContext{
			Name: "yesno",
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
		})
	}

	if isIntentEnabled(config.Intents, "Picklist") {
		contexts = append(contexts, ActiveContext{
			Name: "picklist",
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
		})
	}

	if isIntentEnabled(config.Intents, "Wait") {
		contexts = append(contexts, ActiveContext{
			Name: "wait",
			TimeToLive: TimeToLive{
				TurnsToLive:         1,
				TimeToLiveInSeconds: 300,
			},
		})
	}

	if isIntentEnabled(config.Intents, "Help") {
		contexts = append(contexts, ActiveContext{
			Name: "help",
			TimeToLive: TimeToLive{
				TurnsToLive:         20,
				TimeToLiveInSeconds: 3600,
			},
		})
	}

	if isIntentEnabled(config.Intents, "MainMenu") {
		contexts = append(contexts, ActiveContext{
			Name: "mainmenu",
			TimeToLive: TimeToLive{
				TurnsToLive:         20,
				TimeToLiveInSeconds: 3600,
			},
		})
	}

	return contexts
}

func isIntentEnabled(intents map[string]interface{}, intentName string) bool {
	if intentConfig, ok := intents[intentName].(map[string]interface{}); ok {
		if enabled, ok := intentConfig["Enabled"].(bool); ok {
			return enabled
		}
	}
	return false
}

func main() {
	lambda.Start(handler)
}
