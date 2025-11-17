#!/bin/bash
set -e

echo "📤 Deploying Lambda functions..."

# Deploy dialog-initializer
echo "Deploying dialog-initializer..."
cd lambda/dialog-initializer
make deploy
cd ../..

# Deploy code-hook
echo "Deploying code-hook..."
cd lambda/code-hook
make deploy
cd ../..

echo "✅ All Lambda functions deployed successfully!"
