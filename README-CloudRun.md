# MCP Keycloak Server - Cloud Run Deployment

This guide explains how to deploy the MCP Keycloak Server to Google Cloud Run.

## Prerequisites

1. **Google Cloud Project**: You need a Google Cloud Project with billing enabled
2. **Docker**: Install Docker for local building and testing
3. **Google Cloud CLI**: Install and configure `gcloud` CLI
4. **Keycloak Instance**: A running Keycloak instance with proper configuration

## Quick Start

### 1. Setup Google Cloud

```bash
# Authenticate with Google Cloud
gcloud auth login

# Set your project ID
export PROJECT_ID="your-gcp-project-id"
gcloud config set project $PROJECT_ID

# Enable required APIs
gcloud services enable cloudbuild.googleapis.com
gcloud services enable run.googleapis.com
gcloud services enable containerregistry.googleapis.com
```

### 2. Configure Environment

Copy and customize the environment template:

```bash
cp cloud-run-env.example cloud-run-env.env
# Edit cloud-run-env.env with your values
```

### 3. Deploy Using Script

The easiest way to deploy is using the provided script:

```bash
# Edit deploy.sh with your configuration
vim deploy.sh

# Run the deployment
./deploy.sh
```

### 4. Manual Deployment

Alternatively, deploy manually:

```bash
# Build and push the image
export PROJECT_ID="your-gcp-project-id"
export SERVICE_NAME="mcp-keycloak-server"

docker build -t gcr.io/$PROJECT_ID/$SERVICE_NAME:latest .
docker push gcr.io/$PROJECT_ID/$SERVICE_NAME:latest

# Deploy to Cloud Run
gcloud run deploy $SERVICE_NAME \
    --image gcr.io/$PROJECT_ID/$SERVICE_NAME:latest \
    --region us-central1 \
    --platform managed \
    --allow-unauthenticated \
    --port 8080 \
    --memory 1Gi \
    --cpu 1 \
    --concurrency 80 \
    --max-instances 100 \
    --timeout 300 \
    --set-env-vars "CLOUD_RUN_SERVICE=true" \
    --set-env-vars "KEYCLOAK_URL=https://keycloak.powernotes.com" \
    --set-env-vars "KEYCLOAK_REALM=john-test" \
    --set-env-vars "JWT_ISSUER=https://keycloak.powernotes.com/realms/john-test" \
    --set-env-vars "JWT_AUDIENCE=echo-mcp-server" \
    --set-env-vars "ALLOWED_ORIGIN=https://your-frontend-domain.com" \
    --set-env-vars "FRONTEND_URL=https://your-frontend-domain.com"
```

## Environment Variables

The Cloud Run service requires these environment variables:

### Required Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `CLOUD_RUN_SERVICE` | Indicates running in Cloud Run | `true` |
| `PORT` | Port for the service (set by Cloud Run) | `8080` |
| `KEYCLOAK_URL` | Your Keycloak instance URL | `https://keycloak.powernotes.com` |
| `KEYCLOAK_REALM` | Keycloak realm name | `john-test` |
| `JWT_ISSUER` | JWT issuer (usually Keycloak realm URL) | `https://keycloak.powernotes.com/realms/john-test` |
| `JWT_AUDIENCE` | JWT audience for token validation | `echo-mcp-server` |

### Optional Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `MCP_SERVER_URL` | URL of deployed Cloud Run service | Auto-detected |
| `ALLOWED_ORIGIN` | Additional allowed CORS origin | None |
| `FRONTEND_URL` | Frontend application URL | None |

## Keycloak Configuration

### 1. Client Configuration

Update your Keycloak client to include the Cloud Run URLs:

1. Go to your Keycloak admin console
2. Navigate to your realm → Clients → your MCP client
3. Add the Cloud Run URL to:
   - Valid Redirect URIs: `https://your-service-url.run.app/*`
   - Web Origins: `https://your-service-url.run.app`

### 2. CORS Configuration

The service automatically handles CORS for:
- `localhost` origins (development)
- HTTPS origins (production)
- Origins specified in `ALLOWED_ORIGIN` and `FRONTEND_URL`

## Testing the Deployment

### Health Check

```bash
curl https://your-service-url.run.app/health
```

### OAuth Metadata

```bash
curl https://your-service-url.run.app/.well-known/oauth-protected-resource
```

### MCP Request (with valid JWT token)

```bash
curl -X POST https://your-service-url.run.app/mcp \
  -H "Authorization: Bearer your-jwt-token" \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "ping"
  }'
```

## Monitoring and Logs

### View Logs

```bash
gcloud run services logs read mcp-keycloak-server --region us-central1
```

### Monitor Performance

Use Google Cloud Console to monitor:
- Request latency
- Error rates
- Memory and CPU usage
- Instance scaling

## Security Considerations

### 1. Authentication
- All endpoints except `/health` require valid JWT tokens
- Tokens are validated against Keycloak JWKS
- Scope-based authorization is enforced

### 2. CORS Protection
- Origin validation prevents DNS rebinding attacks
- Only trusted origins are allowed
- HTTPS is enforced in production

### 3. Container Security
- Runs as non-root user
- Minimal base image
- No unnecessary packages

## Troubleshooting

### Common Issues

1. **Service won't start**
   - Check environment variables are set correctly
   - Verify Keycloak URL is accessible from Cloud Run
   - Check logs: `gcloud run services logs read mcp-keycloak-server`

2. **JWT validation fails**
   - Verify `JWT_ISSUER` matches Keycloak configuration
   - Check `JWT_AUDIENCE` matches client configuration
   - Ensure Keycloak JWKS endpoint is accessible

3. **CORS errors**
   - Verify origin is included in allowed origins
   - Check frontend is using HTTPS in production
   - Update `ALLOWED_ORIGIN` environment variable

### Debug Commands

```bash
# Check service configuration
gcloud run services describe mcp-keycloak-server --region us-central1

# View environment variables
gcloud run services describe mcp-keycloak-server --region us-central1 --format="export"

# Test Keycloak connectivity
curl https://keycloak.powernotes.com/realms/john-test/protocol/openid-connect/certs
```

## Scaling and Performance

### Auto-scaling Configuration

The service is configured to:
- Handle up to 80 concurrent requests per instance
- Scale up to 100 instances maximum
- Scale down to 0 when not in use (cost optimization)

### Performance Tuning

For higher load, consider:
- Increasing memory allocation (up to 4Gi)
- Adding more CPU (up to 4 vCPU)
- Adjusting concurrency settings
- Using multiple regions for global deployment

## Cost Optimization

Cloud Run charges for:
- Request processing time
- Memory allocation
- Number of requests

To minimize costs:
- Service scales to zero when not in use
- Efficient JWT token caching (5 minutes)
- Optimized Docker image
- Request-based pricing model

## Next Steps

1. **Set up CI/CD**: Use Cloud Build triggers for automatic deployment
2. **Custom Domain**: Configure custom domain with SSL certificate
3. **Load Balancing**: Use Cloud Load Balancer for multiple regions
4. **Monitoring**: Set up Cloud Monitoring alerts
5. **Backup**: Configure error reporting and audit logging
