#!/bin/bash

# Configuration
PROJECT_ID="mylearningproject-429903"
SERVICE_NAME="health-assistant"
REGION="us-central1" # Cloud Run region

echo "========================================================"
echo "Deploying $SERVICE_NAME to GCP Project: $PROJECT_ID"
echo "========================================================"

# 1. Set the project
echo "Setting GCP project to $PROJECT_ID..."
gcloud config set project "$PROJECT_ID"

# 2. Deploy to Cloud Run
# - --source .: Builds the container from the current directory (requires Dockerfile or Buildpacks)
#   Next.js works well with Buildpacks usually, but adding a Dockerfile is more robust.
#   However, 'gcloud run deploy --source .' is the easiest path.
echo "Starting deployment..."
gcloud run deploy "$SERVICE_NAME" \
  --source . \
  --region "$REGION" \
  --allow-unauthenticated \
  --project "$PROJECT_ID"

echo "========================================================"
echo "Deployment command finished."
echo "Use the URL above to access your application."
