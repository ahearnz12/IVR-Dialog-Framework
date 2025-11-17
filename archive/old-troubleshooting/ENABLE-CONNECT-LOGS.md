# Enable Connect Flow Logs for Troubleshooting

## Why We Need This

Connect flow logs will show us exactly which block is failing and why. Currently we can only see Lambda logs, which show the Init Lambda works but then nothing happens.

## How to Enable

### Option 1: Via Connect Console (Recommended)

1. Open Amazon Connect console
2. Go to your instance: **ahearnz**
3. Click on **Data storage** (left sidebar)
4. Scroll to **Contact flow logs**
5. Click **Edit**
6. Enable **Contact flow logs**
7. Select or create a log group: `/aws/connect/ahearnz`
8. Click **Save**

### Option 2: Via AWS CLI

```bash
# This might not work due to API limitations
aws connect update-instance-storage-config \
  --instance-id 3fd44650-4de4-4277-82a7-2d1aad682987 \
  --resource-type CONTACT_FLOW_LOGS \
  --storage-config StorageType=S3,S3Config={BucketName=your-bucket,BucketPrefix=connect-logs}
```

## After Enabling

Once enabled, you can view logs:

```bash
aws logs tail /aws/connect/ahearnz --follow
```

The logs will show:
- Which blocks are executed
- What parameters are passed
- Which transitions are taken
- Any errors that occur

This will help us see exactly where and why the flow is failing.

## Current Issue

Without Connect logs, we can only see:
1. ✅ Init Lambda executes successfully
2. ❌ Flow stops (we don't know why)

With Connect logs, we'll see:
1. ✅ Init block executes
2. ✅ Init Lambda executes
3. ✅ Play Prompt block executes
4. ❌ Lex block fails (and we'll see the error message)
5. ✅ Error handler executes
6. ✅ Disconnect executes

This will tell us the exact error message from the Lex block.
