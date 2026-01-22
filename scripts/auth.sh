#!/bin/bash
# Script to authenticate local ADC with required scopes for Health Assistant

# Revoke existing credentials to force a fresh login flow
echo "🧹 Cleaning up old credentials..."
gcloud auth application-default revoke --quiet 2>/dev/null || true

echo "🔑 Logging in... (Please WATCH THE BROWSER)"
echo "⚠️  IMPORTANT: You MUST select 'SELECT ALL' or tick 'Google Sheets' and 'Google Drive' boxes!"
gcloud auth application-default login --scopes=https://www.googleapis.com/auth/spreadsheets,https://www.googleapis.com/auth/drive,https://www.googleapis.com/auth/cloud-platform

echo "---------------------------------------------------"
echo "✅ Authentication complete! (Assuming you ticked the boxes)"
echo "🔄 Restarting local server..."
pkill -f "next-server" || true
pkill -f "next dev" || true
