#!/bin/bash
set -e

echo "🔨 Building Lambda functions..."

# Build dialog-initializer
echo "Building dialog-initializer..."
cd lambda/dialog-initializer
make build
cd ../..

# Build code-hook
echo "Building code-hook..."
cd lambda/code-hook
make build
cd ../..

echo "✅ All Lambda functions built successfully!"
