#!/bin/bash
echo "🔧 Running GCP Auth Fixer..."

# 1. Clean up old credentials to avoid conflicts
echo "cleaning up old credentials..."
gcloud auth application-default revoke --quiet 2>/dev/null || true

# 2. Run the robust login command with ALL required scopes
# Added 'drive' and 'spreadsheets' specifically for this project's needs
echo "🚀 Launching Browser for Login..."
echo "⚠️  IMPORTANT: Please check all boxes in the consent screen!"

gcloud auth application-default login \
  --scopes=https://www.googleapis.com/auth/cloud-platform,https://www.googleapis.com/auth/drive,https://www.googleapis.com/auth/spreadsheets \
  --client-id-file="OAuth Credential/client_secret_834478009212-tib354i4s5ba5k1ldf45jmmi217j2a1c.apps.googleusercontent.com.json"

echo "✅ Auth Fix Complete. Please restart your dev server if it was running."
