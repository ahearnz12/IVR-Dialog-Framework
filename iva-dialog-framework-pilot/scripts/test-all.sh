#!/bin/bash

echo "🧪 IVA Dialog Framework - Complete Test Suite"
echo "=============================================="
echo ""

# Check if bot-info.json exists
if [ ! -f "lex/bot-info.json" ]; then
  echo "❌ Error: lex/bot-info.json not found"
  echo "Run ./lex/create-bot.sh first to create the bot"
  exit 1
fi

FAILED_TESTS=0
PASSED_TESTS=0

run_test() {
  local TEST_NAME=$1
  local TEST_SCRIPT=$2
  
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "Running: $TEST_NAME"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  
  if bash "$TEST_SCRIPT"; then
    PASSED_TESTS=$((PASSED_TESTS + 1))
    echo "✅ $TEST_NAME PASSED"
  else
    FAILED_TESTS=$((FAILED_TESTS + 1))
    echo "❌ $TEST_NAME FAILED"
  fi
}

# Run all tests
run_test "Context-Based Flow Control" "scripts/test-contexts.sh"
run_test "Complete 3-Flow Integration (GR1000, DM1000, DM1001)" "scripts/test-three-flows.sh"
run_test "Navigation Intents" "scripts/test-navigation.sh"

# Summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Test Suite Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Total Tests: $((PASSED_TESTS + FAILED_TESTS))"
echo "✅ Passed: $PASSED_TESTS"
echo "❌ Failed: $FAILED_TESTS"
echo ""

if [ $FAILED_TESTS -eq 0 ]; then
  echo "🎉 All tests passed!"
  echo ""
  echo "✅ IVA Dialog Framework is fully functional:"
  echo "   • Context-based flow control working"
  echo "   • Dialog initialization working"
  echo "   • Intent matching working"
  echo "   • Lambda fulfillment working"
  echo "   • Navigation intents working"
  echo "   • Session state management working"
  echo ""
  echo "🚀 Ready for production integration!"
  exit 0
else
  echo "⚠️  Some tests failed. Please review the output above."
  exit 1
fi
