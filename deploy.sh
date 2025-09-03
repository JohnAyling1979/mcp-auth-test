#!/bin/bash

# Cloud Run deployment script for MCP Keycloak Server
# Make sure to customize the variables below for your environment

set -e

# Configuration variables - CUSTOMIZE THESE
PROJECT_ID="powernotes-demo"
REGION="us-central1"
SERVICE_NAME="mcp-test"
IMAGE_NAME="gcr.io/${PROJECT_ID}/${SERVICE_NAME}"

# Keycloak configuration - CUSTOMIZE THESE
KEYCLOAK_URL="https://keycloak.powernotes.com"
KEYCLOAK_REALM="john-test"
JWT_ISSUER="${KEYCLOAK_URL}/realms/${KEYCLOAK_REALM}"
JWT_AUDIENCE="echo-mcp-server"

# Frontend configuration - For Claude Desktop, these can be empty or omitted
# Claude Desktop doesn't send Origin headers, so CORS allows it through
ALLOWED_ORIGIN=""
FRONTEND_URL=""

echo "=== MCP Keycloak Server Cloud Run Deployment ==="
echo "Project ID: $PROJECT_ID"
echo "Region: $REGION"
echo "Service Name: $SERVICE_NAME"
echo "Keycloak URL: $KEYCLOAK_URL"
echo "Keycloak Realm: $KEYCLOAK_REALM"

# Check if user is authenticated
echo "Checking Google Cloud authentication..."
if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | head -n 1 > /dev/null; then
    echo "Please run 'gcloud auth login' first"
    exit 1
fi

# Set the project
echo "Setting project to $PROJECT_ID..."
gcloud config set project $PROJECT_ID

# Enable required APIs
echo "Enabling required APIs..."
gcloud services enable cloudbuild.googleapis.com
gcloud services enable run.googleapis.com
gcloud services enable containerregistry.googleapis.com

# Build the Docker image
echo "Building Docker image..."
docker build -t $IMAGE_NAME:latest .

# Push to Container Registry
echo "Pushing image to Container Registry..."
docker push $IMAGE_NAME:latest

SERVICE_URL="https://mcp-test-299144048324.us-central1.run.app"

# Deploy to Cloud Run
echo "Deploying to Cloud Run..."
gcloud run deploy $SERVICE_NAME \
    --image $IMAGE_NAME:latest \
    --region $REGION \
    --platform managed \
    --allow-unauthenticated \
    --port 8080 \
    --memory 1Gi \
    --cpu 1 \
    --concurrency 80 \
    --max-instances 100 \
    --timeout 300 \
    --set-env-vars "CLOUD_RUN_SERVICE=true" \
    --set-env-vars "KEYCLOAK_URL=$KEYCLOAK_URL" \
    --set-env-vars "KEYCLOAK_REALM=$KEYCLOAK_REALM" \
    --set-env-vars "JWT_ISSUER=$JWT_ISSUER" \
    --set-env-vars "JWT_AUDIENCE=$JWT_AUDIENCE" \
    --set-env-vars "ALLOWED_ORIGIN=$ALLOWED_ORIGIN" \
    --set-env-vars "FRONTEND_URL=$FRONTEND_URL" \
    --set-env-vars "MCP_SERVER_URL=$SERVICE_URL"

echo ""
echo "=== Deployment Complete ==="
echo "Service URL: $SERVICE_URL"
echo ""
echo "Important: Update your MCP_SERVER_URL environment variable to:"
echo "MCP_SERVER_URL=$SERVICE_URL"
echo ""
echo "Test the deployment:"
echo "curl $SERVICE_URL/health"
echo ""
echo "OAuth metadata endpoint:"
echo "curl $SERVICE_URL/.well-known/oauth-protected-resource"
echo ""
echo "Next steps:"
echo "1. Update your Keycloak client configuration to allow the new service URL"
echo "2. Update your frontend configuration to use the new service URL"
echo "3. Test the authentication flow"
