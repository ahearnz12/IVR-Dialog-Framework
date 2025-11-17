.PHONY: build deploy clean test

FUNCTION_NAME=iva-dialog-code-hook-pilot
REGION=us-east-1

build:
	@echo "Building Go Lambda function..."
	GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -o bootstrap main.go
	zip function.zip bootstrap
	@echo "Build complete: function.zip"

deploy: build
	@echo "Deploying to AWS Lambda..."
	aws lambda update-function-code \
		--function-name $(FUNCTION_NAME) \
		--zip-file fileb://function.zip \
		--region $(REGION)
	@echo "Deployment complete!"

clean:
	@echo "Cleaning build artifacts..."
	rm -f bootstrap function.zip
	@echo "Clean complete!"

test:
	@echo "Running tests..."
	go test -v ./...

deps:
	@echo "Downloading dependencies..."
	go mod download
	go mod tidy
	@echo "Dependencies updated!"

invoke-local:
	@echo "Testing locally with valid 4-digit PIN..."
	@echo '{"sessionId":"test","sessionState":{"intent":{"name":"DigitIntent","state":"ReadyForFulfillment","slots":{"DigitData":{"value":{"interpretedValue":"1234"}}}},"sessionAttributes":{"DialogModuleId":"DM1000"}}}' | go run main.go

invoke-local-invalid:
	@echo "Testing locally with invalid PIN (too short)..."
	@echo '{"sessionId":"test","sessionState":{"intent":{"name":"DigitIntent","state":"ReadyForFulfillment","slots":{"DigitData":{"value":{"interpretedValue":"123"}}}},"sessionAttributes":{"DialogModuleId":"DM1000"}}}' | go run main.go
	@echo ""
	@echo "Testing locally with invalid PIN (too long)..."
	@echo '{"sessionId":"test","sessionState":{"intent":{"name":"DigitIntent","state":"ReadyForFulfillment","slots":{"DigitData":{"value":{"interpretedValue":"12345"}}}},"sessionAttributes":{"DialogModuleId":"DM1000"}}}' | go run main.go
