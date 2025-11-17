#!/usr/bin/env python3
"""
AWS Connect Contact Flow JSON Validator

This script helps diagnose issues with contact flow JSON files before importing to AWS Connect.
"""

import json
import sys
import re
from typing import Dict, List, Tuple

def validate_json_syntax(file_path: str) -> Tuple[bool, str]:
    """Validate basic JSON syntax."""
    try:
        with open(file_path, 'r') as f:
            json.load(f)
        return True, "✓ Valid JSON syntax"
    except json.JSONDecodeError as e:
        return False, f"✗ JSON syntax error: {e}"
    except FileNotFoundError:
        return False, f"✗ File not found: {file_path}"

def validate_required_fields(data: Dict) -> Tuple[bool, List[str]]:
    """Validate required top-level fields."""
    required_fields = ["Version", "StartAction", "Metadata", "Actions"]
    issues = []

    for field in required_fields:
        if field not in data:
            issues.append(f"✗ Missing required field: {field}")

    if not issues:
        issues.append("✓ All required top-level fields present")
        return True, issues

    return False, issues

def validate_version(data: Dict) -> Tuple[bool, str]:
    """Validate version field."""
    if "Version" in data:
        if data["Version"] == "2019-10-30":
            return True, "✓ Version correct: 2019-10-30"
        else:
            return False, f"✗ Unexpected version: {data['Version']} (expected: 2019-10-30)"
    return False, "✗ Version field missing"

def validate_uuid_format(uuid_str: str) -> bool:
    """Validate UUID format."""
    uuid_pattern = r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    return bool(re.match(uuid_pattern, uuid_str.lower()))

def validate_action_identifiers(data: Dict) -> Tuple[bool, List[str]]:
    """Validate action identifiers are valid UUIDs."""
    issues = []

    if "Actions" not in data:
        return False, ["✗ No Actions array found"]

    for i, action in enumerate(data["Actions"]):
        if "Identifier" not in action:
            issues.append(f"✗ Action {i} missing Identifier")
        elif not validate_uuid_format(action["Identifier"]):
            issues.append(f"✗ Action {i} has invalid UUID format: {action['Identifier']}")

    if not issues:
        issues.append(f"✓ All {len(data['Actions'])} action identifiers are valid UUIDs")
        return True, issues

    return False, issues

def validate_start_action(data: Dict) -> Tuple[bool, str]:
    """Validate StartAction references an existing action."""
    if "StartAction" not in data:
        return False, "✗ StartAction field missing"

    start_action = data["StartAction"]

    if not validate_uuid_format(start_action):
        return False, f"✗ StartAction has invalid UUID format: {start_action}"

    if "Actions" in data:
        action_ids = [action.get("Identifier") for action in data["Actions"]]
        if start_action in action_ids:
            return True, f"✓ StartAction references valid action: {start_action}"
        else:
            return False, f"✗ StartAction references non-existent action: {start_action}"

    return False, "✗ No Actions array to validate StartAction against"

def validate_action_transitions(data: Dict) -> Tuple[bool, List[str]]:
    """Validate all transition references point to existing actions."""
    issues = []

    if "Actions" not in data:
        return False, ["✗ No Actions array found"]

    action_ids = {action.get("Identifier") for action in data["Actions"]}

    for action in data["Actions"]:
        action_id = action.get("Identifier", "unknown")
        transitions = action.get("Transitions", {})

        # Check NextAction
        if "NextAction" in transitions:
            next_action = transitions["NextAction"]
            if next_action not in action_ids:
                issues.append(f"✗ Action {action_id} references non-existent NextAction: {next_action}")

        # Check Error transitions
        if "Errors" in transitions:
            for error in transitions["Errors"]:
                if "NextAction" in error:
                    error_next = error["NextAction"]
                    if error_next not in action_ids:
                        issues.append(f"✗ Action {action_id} error handler references non-existent action: {error_next}")

        # Check Conditions
        if "Conditions" in transitions:
            for condition in transitions["Conditions"]:
                if "NextAction" in condition:
                    condition_next = condition["NextAction"]
                    if condition_next not in action_ids:
                        issues.append(f"✗ Action {action_id} condition references non-existent action: {condition_next}")

    if not issues:
        issues.append("✓ All action transitions reference valid actions")
        return True, issues

    return False, issues

def validate_action_types(data: Dict) -> Tuple[bool, List[str]]:
    """Validate action types are supported."""
    issues = []

    supported_types = {
        "UpdateContactAttributes",
        "InvokeLambdaFunction",
        "MessageParticipant",
        "DisconnectParticipant",
        "ConnectParticipantWithLexBot",
        "Compare",
        "TransferContactToQueue",
        "TransferContactToFlow",
        "UpdateFlowLoggingBehavior"
    }

    if "Actions" not in data:
        return False, ["✗ No Actions array found"]

    for action in data["Actions"]:
        action_type = action.get("Type")
        action_id = action.get("Identifier", "unknown")

        if not action_type:
            issues.append(f"✗ Action {action_id} missing Type field")
        elif action_type not in supported_types:
            issues.append(f"⚠ Action {action_id} uses type '{action_type}' (may not be supported)")

    if not issues:
        issues.append(f"✓ All {len(data['Actions'])} action types are standard")
        return True, issues

    return len([i for i in issues if i.startswith("✗")]) == 0, issues

def check_placeholders(data: Dict) -> Tuple[bool, List[str]]:
    """Check for placeholder values that need to be replaced."""
    issues = []
    json_str = json.dumps(data)

    placeholders = [
        "ACCOUNT_ID",
        "INSTANCE_ID",
        "QUEUE_ID",
        "MAIN_MENU_FLOW_ID"
    ]

    for placeholder in placeholders:
        if placeholder in json_str:
            count = json_str.count(placeholder)
            issues.append(f"⚠ Found placeholder '{placeholder}' ({count} occurrence(s)) - needs replacement")

    if not issues:
        issues.append("✓ No placeholders found - all ARNs appear to be real")
        return True, issues

    return False, issues

def validate_metadata(data: Dict) -> Tuple[bool, List[str]]:
    """Validate metadata structure."""
    issues = []

    if "Metadata" not in data:
        return False, ["✗ Metadata field missing"]

    metadata = data["Metadata"]

    if "entryPointPosition" not in metadata:
        issues.append("⚠ Missing entryPointPosition in Metadata")

    if "ActionMetadata" not in metadata:
        issues.append("✗ Missing ActionMetadata in Metadata")
        return False, issues

    # Check that all actions have metadata
    if "Actions" in data:
        action_ids = {action.get("Identifier") for action in data["Actions"]}
        metadata_ids = set(metadata["ActionMetadata"].keys())

        missing = action_ids - metadata_ids
        extra = metadata_ids - action_ids

        if missing:
            issues.append(f"⚠ Actions missing metadata: {len(missing)} actions")
        if extra:
            issues.append(f"⚠ Metadata for non-existent actions: {len(extra)} entries")

    if not issues:
        issues.append("✓ Metadata structure valid")
        return True, issues

    return len([i for i in issues if i.startswith("✗")]) == 0, issues

def main():
    if len(sys.argv) < 2:
        print("Usage: python validate_contact_flow.py <contact-flow.json>")
        print("\nExample:")
        print("  python validate_contact_flow.py iva-call-start-contact-flow.json")
        sys.exit(1)

    file_path = sys.argv[1]

    print("=" * 70)
    print("AWS Connect Contact Flow JSON Validator")
    print("=" * 70)
    print(f"\nValidating: {file_path}\n")

    # 1. Validate JSON syntax
    print("1. JSON Syntax Check")
    print("-" * 70)
    valid, message = validate_json_syntax(file_path)
    print(message)
    if not valid:
        print("\n❌ VALIDATION FAILED: Fix JSON syntax errors first")
        sys.exit(1)

    # Load the data
    with open(file_path, 'r') as f:
        data = json.load(f)

    all_passed = True

    # 2. Required fields
    print("\n2. Required Fields Check")
    print("-" * 70)
    valid, messages = validate_required_fields(data)
    for msg in messages:
        print(msg)
    all_passed = all_passed and valid

    # 3. Version check
    print("\n3. Version Check")
    print("-" * 70)
    valid, message = validate_version(data)
    print(message)
    all_passed = all_passed and valid

    # 4. StartAction check
    print("\n4. StartAction Validation")
    print("-" * 70)
    valid, message = validate_start_action(data)
    print(message)
    all_passed = all_passed and valid

    # 5. Action identifier check
    print("\n5. Action Identifier Validation")
    print("-" * 70)
    valid, messages = validate_action_identifiers(data)
    for msg in messages:
        print(msg)
    all_passed = all_passed and valid

    # 6. Action type check
    print("\n6. Action Type Validation")
    print("-" * 70)
    valid, messages = validate_action_types(data)
    for msg in messages:
        print(msg)

    # 7. Transition validation
    print("\n7. Transition Validation")
    print("-" * 70)
    valid, messages = validate_action_transitions(data)
    for msg in messages:
        print(msg)
    all_passed = all_passed and valid

    # 8. Metadata validation
    print("\n8. Metadata Validation")
    print("-" * 70)
    valid, messages = validate_metadata(data)
    for msg in messages:
        print(msg)

    # 9. Placeholder check
    print("\n9. Placeholder Check")
    print("-" * 70)
    valid, messages = check_placeholders(data)
    for msg in messages:
        print(msg)
    if not valid:
        print("\n⚠️  Replace placeholders before importing to AWS Connect")

    # Summary
    print("\n" + "=" * 70)
    if all_passed:
        print("✅ VALIDATION PASSED")
        print("\nYour contact flow JSON appears valid.")
        print("If import still fails, check:")
        print("  - Lambda function is associated with Connect instance")
        print("  - Lex bot is associated with Connect instance")
        print("  - All ARNs are correct for your AWS account/region")
    else:
        print("❌ VALIDATION FAILED")
        print("\nFix the issues above before importing to AWS Connect")
    print("=" * 70)

    sys.exit(0 if all_passed else 1)

if __name__ == "__main__":
    main()
