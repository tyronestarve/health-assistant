---
name: gcp_auth_doctor
description: Diagnoses and fixes Google Cloud Platform (GCP) Authentication (ADC) issues, specifically for local development involving Sheets/Drive APIs.
---

# GCP Auth Doctor Skill

This skill helps you verify and fix "Application Default Credentials" (ADC) when you encounter 401/403 Permission Denied errors or "Quota Project" issues locally.

## When to use
- You see error: `The caller does not have permission`
- You see error: `Quota exceeded` or `Project not found`
- The user cannot access Google Sheets or Vertex AI from localhost.
- You need to switch the active GCP identity.

## Capability 1: Verify Current Auth

Use the included script to print the current ADC status, project ID, and available scopes.

```bash
npx tsx .agent/skills/gcp_auth_doctor/scripts/verify_adc.ts
```

**Analyze the Output:**
- Check if `Credential File` is FOUND.
- Check if `Project ID` matches the user's expected project.
- **Critical**: If you see "Scopes" listed, verify `drive` and `spreadsheets` are present if the app interacts with Sheets.

## Capability 2: Fix / Reset Auth

If verification fails or permissions are missing, use the fix script. This script forces a re-login with BROAD scopes (Cloud Platform + Drive + Sheets) to ensure maximum compatibility for development.

```bash
bash .agent/skills/gcp_auth_doctor/scripts/fix_auth.sh
```

**Instructions to User during Fix:**
1. Tell the user to "Watch the browser window" that pops up.
2. Explicitly remind them to "Tick the checkboxes" for Drive/Sheets permissions if asked.
3. Advise them to "Restart the dev server" after the fix script completes.

## Capability 3: Set Quota Project

Sometimes creating a new ADC file resets the quota project. If the user still has issues, explicitly set the quota project:

```bash
gcloud auth application-default set-quota-project <PROJECT_ID>
```
