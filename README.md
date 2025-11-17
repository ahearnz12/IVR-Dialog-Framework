# IVA Dialog Framework

A production-ready Interactive Voice Assistant (IVA) framework for Amazon Connect with Lex V2, featuring context-based intent activation and dynamic dialog management.

## 🎯 Overview

The IVA Dialog Framework provides a flexible, scalable architecture for building conversational IVR systems using Amazon Connect and Lex V2. It features dynamic context activation, modular dialog management, and comprehensive error handling.

## ✨ Features

- **Context-Based Intent Activation** - Dynamic intent activation via Lex PutSession API
- **Modular Dialog Management** - DynamoDB-driven dialog configurations
- **Voice + DTMF Support** - Full support for both voice and touch-tone input
- **Retry Logic** - Configurable retry handling for NoInput and NoMatch scenarios
- **Lambda Code Hooks** - Validation and business logic processing
- **Comprehensive Logging** - Full execution trace in CloudWatch

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Amazon Connect                            │
│  ┌──────────────────────────────────────────────────────┐   │
│  │  Contact Flow (IVA Dialog Framework v4)              │   │
│  │                                                       │   │
│  │  Set Logging → Welcome → Init Lambda → Lex Bot      │   │
│  └──────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                    AWS Lambda Functions                      │
│  ┌──────────────────────┐    ┌──────────────────────────┐   │
│  │ Dialog Initializer   │    │ Dialog Code Hook         │   │
│  │ - Read config        │    │ - Validate input         │   │
│  │ - Set contexts       │    │ - Process logic          │   │
│  │ - Call PutSession    │    │ - Determine next step    │   │
│  └──────────────────────┘    └──────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                    Amazon Lex V2                             │
│  ┌──────────────────────────────────────────────────────┐   │
│  │  Bot: iva-dialog-pilot                               │   │
│  │  - digits intent (numeric input)                     │   │
│  │  - yesno intent (confirmation)                       │   │
│  │  - alphanumeric intent (mixed input)                 │   │
│  │  - agent, help, mainmenu (navigation)                │   │
│  └──────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                    Amazon DynamoDB                           │
│  ┌──────────────────────────────────────────────────────┐   │
│  │  Tables:                                             │   │
│  │  - iva-dialog-config-pilot (dialog configs)          │   │
│  │  - iva-dialog-state-pilot (session state)            │   │
│  │  - iva-prompts-pilot (prompt library)                │   │
│  └──────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## 🚀 Current Status

**Version:** 1.0 (November 17, 2025)  
**Status:** ✅ Production Ready

### Working Features
- ✅ Language selection (GR1000) - Voice + DTMF
- ✅ PIN collection (DM1000) - Voice + DTMF
- ✅ PIN confirmation (DM1001) - Voice only
- ✅ Complete flow logging
- ✅ Error handling and retries
- ✅ Context-based intent activation

### Known Limitations
- ⚠️ DTMF support for yes/no confirmation pending AWS guidance
- 📋 See [KNOWN-LIMITATION-BARGEIN-CONTROL.md](./KNOWN-LIMITATION-BARGEIN-CONTROL.md)
- 📋 See [KNOWN-LIMITATION-NOINPUT-PROMPTS.md](./KNOWN-LIMITATION-NOINPUT-PROMPTS.md)

## 📋 Prerequisites

- AWS Account with Amazon Connect instance
- Amazon Lex V2 bot
- AWS Lambda functions (Go 1.x runtime)
- DynamoDB tables
- IAM permissions for Connect, Lex, Lambda, DynamoDB

## 🛠️ Installation

### 1. Deploy Infrastructure

```bash
cd iva-dialog-framework-pilot
./deploy.sh
```

This will:
- Create DynamoDB tables
- Deploy Lambda functions
- Configure IAM roles
- Set up Lex bot

### 2. Import Contact Flow

1. Open Amazon Connect console
2. Navigate to **Routing → Contact flows**
3. Click **Create contact flow** → **Import flow (beta)**
4. Upload `IVA Dialog Framework v4.json`
5. Click **Save** then **Publish**

### 3. Configure Phone Number

1. Navigate to **Routing → Phone numbers**
2. Select your phone number
3. Set **Contact flow** to "IVA Dialog Framework v4"
4. Click **Save**

## 📖 Documentation

### Core Documentation
- [IVA-DIALOG-FRAMEWORK-STATUS-2025-11-17.md](./IVA-DIALOG-FRAMEWORK-STATUS-2025-11-17.md) - Current status and configuration
- [IVA-Dialog-Framework.md](./IVA-Dialog-Framework.md) - Design document
- [iva-dialog-code-hook-architecture.md](./iva-dialog-code-hook-architecture.md) - Architecture details
- [iva-dialog-framework-implementation-guide.md](./iva-dialog-framework-implementation-guide.md) - Implementation guide

### Implementation Details
- [iva-dialog-framework-pilot/README.md](./iva-dialog-framework-pilot/README.md) - Pilot implementation
- [iva-dialog-framework-pilot/QUICKSTART.md](./iva-dialog-framework-pilot/QUICKSTART.md) - Quick start guide
- [iva-dialog-framework-pilot/DEPLOYMENT-GUIDE.md](./iva-dialog-framework-pilot/DEPLOYMENT-GUIDE.md) - Deployment guide

### Known Issues & Resolutions
- [FLOW-LOGS-ISSUE-RESOLVED.md](./FLOW-LOGS-ISSUE-RESOLVED.md) - Flow logs resolution
- [KNOWN-LIMITATION-BARGEIN-CONTROL.md](./KNOWN-LIMITATION-BARGEIN-CONTROL.md) - Barge-in limitation
- [KNOWN-LIMITATION-NOINPUT-PROMPTS.md](./KNOWN-LIMITATION-NOINPUT-PROMPTS.md) - NoInput prompts limitation

## 🧪 Testing

### Manual Testing

Call your Connect phone number and follow the prompts:

1. **Language Selection:** Press 1 for English or 2 for Spanish
2. **PIN Collection:** Enter a 4-digit PIN
3. **PIN Confirmation:** Say "yes" or "no"
4. **Success:** Hear confirmation message

### Automated Testing

```bash
cd iva-dialog-framework-pilot
./scripts/test-all.sh
```

## 📊 Monitoring

### CloudWatch Logs

**Flow Logs:**
```
/aws/connect/ahearnz
```

**Lambda Logs:**
```
/aws/lambda/iva-dialog-initializer-pilot
/aws/lambda/iva-dialog-code-hook-pilot
```

### Viewing Logs

```bash
# Flow logs
aws logs tail /aws/connect/ahearnz --follow --region us-east-1

# Init Lambda logs
aws logs tail /aws/lambda/iva-dialog-initializer-pilot --follow --region us-east-1

# Code Hook Lambda logs
aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --follow --region us-east-1
```

## 🔧 Configuration

### Dialog Module Configuration

Dialog modules are configured in DynamoDB (`iva-dialog-config-pilot` table):

```json
{
  "DialogModuleId": "GR1000",
  "Feature": "Greeting",
  "Description": "Language selection",
  "Intents": {
    "Digit": {"Enabled": true},
    "Help": {"Enabled": true}
  },
  "Prompts": {
    "Initial": "Press 1 for English, or press 2 for Spanish",
    "NoInput1": "I did not hear you. Press 1 for English, or press 2 for Spanish",
    "NoMatch1": "I did not understand. Press 1 for English, or press 2 for Spanish"
  },
  "Retries": {
    "NoInput": 2,
    "NoMatch": 2
  }
}
```

See [dialog_configs.json](./dialog_configs.json) for examples.

## 🐛 Troubleshooting

### Flow Logs Not Appearing

**Solution:** Add "Set logging behavior" block as first block in contact flow.

See [FLOW-LOGS-ISSUE-RESOLVED.md](./FLOW-LOGS-ISSUE-RESOLVED.md) for details.

### DTMF Not Working

**Check:**
1. Lex bot has DTMF enabled in slot prompts
2. No conflicting intents with numeric synonyms
3. Contexts are properly set via PutSession

### Lambda Errors

**Check CloudWatch logs:**
```bash
aws logs tail /aws/lambda/iva-dialog-code-hook-pilot --since 5m --region us-east-1
```

## 📝 AWS Support Cases

### Resolved Cases
- ✅ **176340335500967** - Flow logs not writing (Resolved: Add "Set logging behavior" block)
- ✅ **176295484800265** - Lex V2 publishing issue (Resolved: Session attribute mapping)

### Active Cases
- ⏳ **176326709200399** - DTMF support for yes/no prompts (Awaiting AWS guidance)

## 🤝 Contributing

This is a production implementation. For questions or issues:

1. Check existing documentation
2. Review [IVA-DIALOG-FRAMEWORK-STATUS-2025-11-17.md](./IVA-DIALOG-FRAMEWORK-STATUS-2025-11-17.md)
3. Check AWS Support case history

## 📄 License

Proprietary - Internal Use Only

## 👤 Author

Alexander Hearnz  
Email: a_hearnz@att.net  
Phone: 210-505-5684

## 🔗 Related Resources

- [Amazon Connect Documentation](https://docs.aws.amazon.com/connect/)
- [Amazon Lex V2 Documentation](https://docs.aws.amazon.com/lexv2/)
- [AWS Lambda Documentation](https://docs.aws.amazon.com/lambda/)

## 📅 Version History

### v1.0 (November 17, 2025)
- Initial production release
- Language selection with voice + DTMF
- PIN collection with voice + DTMF
- PIN confirmation with voice
- Complete flow logging
- Comprehensive documentation

---

**Last Updated:** November 17, 2025  
**Status:** ✅ Production Ready
