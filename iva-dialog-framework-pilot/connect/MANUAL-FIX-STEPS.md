# Manual Steps to Fix Contact Flow

## For Each Lex Block (Spanish selection, Pin selection, Pin confirmation)

### Step 1: Open the Lex Block
1. Click on the "Get customer input" block
2. Look for the configuration panel on the right

### Step 2: Add Customer Prompt
**In the "Customer prompt" section:**
1. Select "Text"
2. Click "Set dynamically"
3. Select "External"
4. Type: `Description`
5. This creates: `$.External.Description`

### Step 3: Fix Session Attributes
**In the "Session attributes" section:**

**REMOVE THIS (if present):**
- Key: `External.sessionState.sessionAttributes`
- Value: `External.sessionState.sessionAttributes`

**ADD THESE INSTEAD:**

1. **DialogModuleId**
   - Click "Add parameter"
   - Key: `DialogModuleId`
   - Value: Click "Set dynamically" → External → `DialogModuleId`

2. **Prompts**
   - Click "Add parameter"
   - Key: `Prompts`
   - Value: Click "Set dynamically" → External → `Prompts`

3. **Retries**
   - Click "Add parameter"
   - Key: `Retries`
   - Value: Click "Set dynamically" → External → `Retries`

4. **retryCount**
   - Click "Add parameter"
   - Key: `retryCount`
   - Value: Click "Set dynamically" → External → `retryCount`

### Step 4: Save the Block
Click "Save" at the bottom of the configuration panel

## Repeat for All 3 Lex Blocks
- Spanish selection (GR1000)
- Pin selection (DM1000)
- Pin confirmation (DM1001)

## Then Publish
1. Click "Save" (top right)
2. Click "Publish"
3. Should work now!
