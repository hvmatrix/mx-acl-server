# LakeFS ACL Server - Comprehensive Guide

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Permission System](#permission-system)
4. [Quick Start](#quick-start)
   - [Prerequisites](#prerequisites)
   - [Verifying Successful Installation](#verifying-successful-installation)
5. [Database Configuration](#database-configuration)
6. [API Reference](#api-reference)
7. [Deployment Guide](#deployment-guide)
8. [Configuration](#configuration)
9. [User Management](#user-management)
10. [Monitoring and Maintenance](#monitoring-and-maintenance)
11. [Troubleshooting](#troubleshooting)
    - [Common Issues](#common-issues)

## Overview

The lakeFS ACL Server provides authentication and authorization capabilities for lakeFS, enabling multi-user support with credential management, group-based permissions, and policy management. This is a reference implementation that was moved out of core lakeFS but provides essential multi-user functionality.

### ⚠️ Build Requirements

**CRITICAL**: Before building the ACL server, you must generate API client code:
```bash
# From lakeFS root directory - ALWAYS run this first
make gen-code
```

**Common Build Failure**: If you see `undefined: ClientWithResponsesInterface` errors, you skipped this step.

### Key Features

- **User Management**: Create, delete, and manage users with email support
- **Credential Management**: Generate and manage access keys and secret keys
- **Group Management**: Create groups and manage user memberships
- **Policy Management**: Create and manage access control policies with ACL permissions
- **Four-Tier Permission System**: Read, Write, Super, and Admin permissions
- **Multiple Database Support**: PostgreSQL, BadgerDB (local), and DynamoDB
- **RESTful API**: Complete authorization API implementation
- **Production Ready**: Docker, Kubernetes, and systemd deployment options

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    lakeFS ACL Server                        │
├─────────────────────────────────────────────────────────────┤
│  REST API (Chi Router)                                     │
│  ├── Users: CRUD operations + credential management        │
│  ├── Groups: CRUD operations + membership management       │
│  ├── Policies: CRUD operations + ACL permissions          │
│  └── Associations: User-Policy & Group-Policy bindings     │
├─────────────────────────────────────────────────────────────┤
│  Service Layer (Business Logic)                            │
│  ├── Authentication & Authorization                        │
│  ├── Permission Resolution (Read/Write/Super/Admin)        │
│  ├── Cache Management (LRU with TTL)                       │
│  └── Database Abstraction                                  │
├─────────────────────────────────────────────────────────────┤
│  Storage Layer                                             │
│  ├── PostgreSQL (Production)                               │
│  ├── BadgerDB (Development/Local)                          │
│  └── DynamoDB (Cloud/AWS)                                  │
└─────────────────────────────────────────────────────────────┘
```

### Components

- **Service Layer** (`service.go`): Core business logic and data operations
- **Controller Layer** (`controller.go`): HTTP request handling and API endpoints
- **Configuration** (`config.go`): Server configuration management
- **Setup** (`setup.go`): Initial setup and default group creation

## Permission System

The ACL server implements a four-tier permission system with inheritance:

### 1. **Read Permission**
- Read access to repositories
- Manage own credentials
- **Policies**: `FSRead`, `FSReadConfig`, `AuthManageOwnCredentials`

### 2. **Write Permission** 
- Read and write access to repositories
- Manage own credentials
- Repository management read access
- **Policies**: `FSReadWrite`, `AuthManageOwnCredentials`, `RepoManagementRead`

### 3. **Super Permission**
- Full access to repositories (read, write, all other actions)
- Manage own credentials
- Repository management read access
- **Policies**: `FSFullAccess`, `AuthManageOwnCredentials`, `RepoManagementRead`

### 4. **Admin Permission**
- All operations including user and authorization management
- Complete system access
- **Policies**: `AllAccess`

### Default Groups

The ACL server automatically creates four default groups during setup:

- **Admins**: Users with Admin permission
- **Supers**: Users with Super permission  
- **Writers**: Users with Write permission
- **Readers**: Users with Read permission

## Quick Start

⚠️ **Important**: All build methods require code generation as a prerequisite step. See [Prerequisites](#prerequisites) below.

### Prerequisites

**Before building the ACL server**, you must generate the required API client code. This is critical for a successful build:

```bash
# From lakeFS root directory - REQUIRED BEFORE ANY BUILD
make gen-code
```

This generates:
- OpenAPI client code (`pkg/auth/client.gen.go`)
- Service wrapper code (`pkg/auth/*_wrapper.gen.go`) 
- Mock interfaces for testing

**Common Build Error**: If you see errors like `undefined: ClientWithResponsesInterface`, you need to run `make gen-code` first.

### Option 1: Automated Setup Script (Recommended)

```bash
# From lakeFS root directory
# First, generate required code (prerequisite)
make gen-code

# Then run the automated setup
./contrib/auth/acl/setup.sh
```

The script will:
- Build the ACL server binary
- Create a configuration file
- Set up the database (if PostgreSQL)
- Generate encryption keys
- Provide lakeFS configuration instructions

### Option 2: Manual Build (Step-by-Step)

```bash
# From lakeFS root directory

# Step 1: Generate required API code (CRITICAL)
make gen-code

# Step 2: Build the ACL server binary
cd contrib/auth/acl/cmd/acl
go build -o aclserver .

# Step 3: Verify the build succeeded
./aclserver --help

# Step 4: Create configuration
cd ../..  # Back to contrib/auth/acl/
cp config.example.yaml aclserver.yaml

# Step 5: Run the server
cd cmd/acl
./aclserver run --config ../../aclserver.yaml
```

### Option 3: Docker Compose 

```bash
# From lakeFS root directory
cd /home/devavrat/matrix/mx-lakefs-acl-server
docker-compose up --build -d
```

This starts:
- PostgreSQL database
- ACL Server on port 8001
- LakeFS on port 8000

**Note**: Docker build automatically handles code generation via the Dockerfile.

### Initial User Setup

After starting the services, create an admin user:

```bash
# Create admin user
curl -X POST http://localhost:8001/api/v1/auth/users \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "email": "admin@example.com"}'

# Add to Admins group
curl -X PUT http://localhost:8001/api/v1/auth/groups/Admins/members/admin

# Generate credentials
curl -X POST http://localhost:8001/api/v1/auth/users/admin/credentials \
  -H "Content-Type: application/json" -d '{}'
```

### Verifying Successful Installation

#### Test the ACL Server Binary
```bash
# Check binary was built successfully
cd contrib/auth/acl/cmd/acl
./aclserver --help

# Expected output should show:
# acl is an acl auth server example for LakeFS
# Usage: acl [command]
# Available Commands: completion, help, run

# Check version and run command
./aclserver run --help
```

#### Test the Server is Running
```bash
# Health check (after starting server)
curl -f http://localhost:8001/_health

# API version check
curl http://localhost:8001/api/v1/auth/version

# List default groups (should return Admins, Supers, Writers, Readers)
curl http://localhost:8001/api/v1/auth/groups
```

#### Validate Generated Files Exist
```bash
# Check that code generation worked
ls -la pkg/auth/client.gen.go
ls -la pkg/auth/*wrapper*.gen.go
ls -la pkg/auth/mock/mock_auth_client.go

# All files should exist and have recent timestamps
```

#### Run Tests to Verify Everything Works
```bash
# From ACL directory - run the comprehensive test suite
cd contrib/auth/acl
go test -v

# Expected: All tests should pass, including:
# - TestAuthService_ListUsers_PagedWithPrefix
# - TestAuthService_ListPaged  
# - TestAuthService_DeleteUserWithRelations
# - TestAuthService_DeleteGroupWithRelations
# - TestACL (comprehensive permission tests)
```

## Database Configuration

### PostgreSQL (Recommended for Production)
```yaml
database:
  type: "postgres"
  postgres:
    connection_string: "postgres://user:pass@host:port/db?sslmode=disable"
    max_open_connections: 25
    max_idle_connections: 25
    connection_max_lifetime: "5m"
```

### Local BadgerDB (Development)
```yaml
database:
  type: "local"
  local:
    path: "~/aclserver/metadata"
    sync_writes: true
    prefetch_size: 256
```

### DynamoDB (AWS Cloud)
```yaml
database:
  type: "dynamodb"
  dynamodb:
    table_name: "aclserver"
    scan_limit: 1024
    aws_region: "us-east-1"
```

## API Reference

### Users

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/auth/users` | List users |
| `POST` | `/auth/users` | Create user |
| `GET` | `/auth/users/{userId}` | Get user |
| `DELETE` | `/auth/users/{userId}` | Delete user |

### Credentials

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/auth/users/{userId}/credentials` | List user credentials |
| `POST` | `/auth/users/{userId}/credentials` | Create credentials |
| `GET` | `/auth/users/{userId}/credentials/{accessKeyId}` | Get specific credentials |
| `DELETE` | `/auth/users/{userId}/credentials/{accessKeyId}` | Delete credentials |
| `GET` | `/auth/credentials/{accessKeyId}` | Get credentials by access key |

### Groups

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/auth/groups` | List groups |
| `POST` | `/auth/groups` | Create group |
| `GET` | `/auth/groups/{groupId}` | Get group |
| `DELETE` | `/auth/groups/{groupId}` | Delete group |
| `GET` | `/auth/groups/{groupId}/members` | List group members |
| `PUT` | `/auth/groups/{groupId}/members/{userId}` | Add user to group |
| `DELETE` | `/auth/groups/{groupId}/members/{userId}` | Remove user from group |

### Policies

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/auth/policies` | List policies |
| `POST` | `/auth/policies` | Create policy |
| `GET` | `/auth/policies/{policyId}` | Get policy |
| `PUT` | `/auth/policies/{policyId}` | Update policy |
| `DELETE` | `/auth/policies/{policyId}` | Delete policy |

### User-Policy Associations

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/auth/users/{userId}/policies` | List user policies |
| `PUT` | `/auth/users/{userId}/policies/{policyId}` | Attach policy to user |
| `DELETE` | `/auth/users/{userId}/policies/{policyId}` | Detach policy from user |

### Group-Policy Associations

| Method | Endpoint | Description |
|--------|----------|-------------|
| `GET` | `/auth/groups/{groupId}/policies` | List group policies |
| `PUT` | `/auth/groups/{groupId}/policies/{policyId}` | Attach policy to group |
| `DELETE` | `/auth/groups/{groupId}/policies/{policyId}` | Detach policy from group |

## Deployment Guide

### Docker Deployment

#### Single Container
```bash
# Build image
docker build -t lakefs-acl-server -f contrib/auth/acl/Dockerfile .

# Run with external PostgreSQL
docker run -d \
  --name lakefs-acl-server \
  -p 8001:8001 \
  -e ACLSERVER_DATABASE_TYPE=postgres \
  -e ACLSERVER_DATABASE_POSTGRES_CONNECTION_STRING="postgres://user:pass@db:5432/aclserver" \
  -e ACLSERVER_ENCRYPT_SECRET_KEY="your-secret-key" \
  lakefs-acl-server
```

#### Docker Compose with LakeFS
```yaml
services:
  postgres:
    image: postgres:15-alpine
    environment:
      POSTGRES_USER: lakefs
      POSTGRES_PASSWORD: lakefs
      POSTGRES_DB: lakefs
    volumes:
      - lakefs_postgres_data:/var/lib/postgresql/data
    restart: unless-stopped

  acl-server:
    build:
      context: .
      dockerfile: ./contrib/auth/acl/Dockerfile
    ports:
      - "8001:8001"
    environment:
      - ACLSERVER_LISTEN_ADDRESS=0.0.0.0:8001
      - ACLSERVER_DATABASE_TYPE=postgres
      - ACLSERVER_DATABASE_POSTGRES_CONNECTION_STRING=postgres://lakefs:lakefs@postgres:5432/lakefs?sslmode=disable
      - ACLSERVER_ENCRYPT_SECRET_KEY=your-secret-key
    depends_on:
      - postgres
    restart: unless-stopped

  lakefs:
    image: treeverse/lakefs:latest
    ports:
      - "8000:8000"
    environment:
      - LAKEFS_AUTH_ENCRYPT_SECRET_KEY=your-secret-key
      - LAKEFS_AUTH_UI_CONFIG_RBAC=simplified
      - LAKEFS_AUTH_API_ENDPOINT=http://acl-server:8001/api/v1
      - LAKEFS_DATABASE_TYPE=postgres
      - LAKEFS_DATABASE_POSTGRES_CONNECTION_STRING=postgres://lakefs:lakefs@postgres:5432/lakefs?sslmode=disable
    depends_on:
      - postgres
      - acl-server
    restart: unless-stopped

volumes:
  lakefs_postgres_data:
```

### Production Deployment (Linux Service)

Create service file `/etc/systemd/system/lakefs-acl.service`:

```ini
[Unit]
Description=LakeFS ACL Server
After=network.target postgresql.service
Requires=network.target

[Service]
Type=simple
User=aclserver
Group=aclserver
WorkingDirectory=/opt/lakefs-acl
ExecStart=/opt/lakefs-acl/aclserver run --config /etc/lakefs-acl/config.yaml
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

# Security settings
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=/var/lib/lakefs-acl
EnvironmentFile=/etc/lakefs-acl/environment

[Install]
WantedBy=multi-user.target
```

Enable and start:
```bash
sudo systemctl daemon-reload
sudo systemctl enable lakefs-acl
sudo systemctl start lakefs-acl
sudo systemctl status lakefs-acl
```

### Kubernetes Deployment

#### Namespace and ConfigMap
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: lakefs-acl
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: aclserver-config
  namespace: lakefs-acl
data:
  config.yaml: |
    listen_address: "0.0.0.0:8001"
    database:
      type: "postgres"
      postgres:
        connection_string: "postgres://aclserver:password@postgres:5432/aclserver?sslmode=require"
    encrypt:
      secret_key: "your-encryption-key"
    cache:
      enabled: true
      size: 1024
      ttl: "20s"
```

#### ACL Server Deployment
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: aclserver
  namespace: lakefs-acl
spec:
  replicas: 2
  selector:
    matchLabels:
      app: aclserver
  template:
    metadata:
      labels:
        app: aclserver
    spec:
      containers:
      - name: aclserver
        image: lakefs-acl-server:latest
        ports:
        - containerPort: 8001
        env:
        - name: ACLSERVER_DATABASE_POSTGRES_CONNECTION_STRING
          valueFrom:
            secretKeyRef:
              name: aclserver-secrets
              key: db-connection-string
        - name: ACLSERVER_ENCRYPT_SECRET_KEY
          valueFrom:
            secretKeyRef:
              name: aclserver-secrets
              key: encryption-key
        livenessProbe:
          httpGet:
            path: /_health
            port: 8001
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /_health
            port: 8001
          initialDelaySeconds: 5
          periodSeconds: 5
        resources:
          requests:
            memory: "512Mi"
            cpu: "250m"
          limits:
            memory: "1Gi"
            cpu: "500m"
```

## Configuration

### Complete Configuration Example

```yaml
---
listen_address: "0.0.0.0:8001"

database:
  type: "postgres"
  postgres:
    connection_string: "postgres://username:password@localhost/aclserver?sslmode=disable"
    max_open_connections: 25
    max_idle_connections: 25
    connection_max_lifetime: "5m"

encrypt:
  secret_key: "your-secure-encryption-key-here"

cache:
  enabled: true
  size: 1024
  ttl: "20s"
  jitter: "3s"

logging:
  level: "INFO"
  format: "json"
```

### Environment Variables

All configuration options can be set via environment variables with `ACLSERVER_` prefix:

```bash
export ACLSERVER_LISTEN_ADDRESS="0.0.0.0:8001"
export ACLSERVER_DATABASE_TYPE="postgres"
export ACLSERVER_DATABASE_POSTGRES_CONNECTION_STRING="postgres://username:password@localhost/aclserver?sslmode=disable"
export ACLSERVER_ENCRYPT_SECRET_KEY="your-secure-encryption-key-here"
export ACLSERVER_CACHE_ENABLED=true
export ACLSERVER_CACHE_SIZE=1024
export ACLSERVER_CACHE_TTL="20s"
```

### LakeFS Integration Configuration

Update your lakeFS configuration (`config.yaml`):

```yaml
auth:
  encrypt:
    secret_key: "your-secure-encryption-key-here"  # Same as ACL server
  ui_config:
    rbac: "simplified"
  api:
    endpoint: "http://localhost:8001/api/v1"  # ACL server endpoint
    token: "optional-jwt-token"  # Optional authentication token

database:
  type: "postgres"
  postgres:
    connection_string: "postgres://lakefs:lakefs@localhost:5432/lakefs?sslmode=disable"

blockstore:
  type: "s3"
  s3:
    region: "us-east-1"
    # other S3 configuration...
```

## User Management

### Creating Users and Credentials

```bash
# Create a user
curl -X POST http://localhost:8001/api/v1/auth/users \
  -H "Content-Type: application/json" \
  -d '{
    "username": "alice",
    "email": "alice@example.com",
    "friendlyName": "Alice Smith"
  }'

# Create credentials for user
curl -X POST http://localhost:8001/api/v1/auth/users/alice/credentials

# Add user to Writers group
curl -X PUT http://localhost:8001/api/v1/auth/groups/Writers/members/alice

# List user's effective permissions
curl -s http://localhost:8001/api/v1/auth/users/alice/policies?effective=true
```

### Group Management

```bash
# Create custom group
curl -X POST http://localhost:8001/api/v1/auth/groups \
  -H "Content-Type: application/json" \
  -d '{
    "id": "DataScientists",
    "description": "Data science team members"
  }'

# List group members
curl -s http://localhost:8001/api/v1/auth/groups/DataScientists/members

# Remove user from group
curl -X DELETE http://localhost:8001/api/v1/auth/groups/DataScientists/members/alice
```

### Policy Management

```bash
# Create custom policy
curl -X POST http://localhost:8001/api/v1/auth/policies \
  -H "Content-Type: application/json" \
  -d '{
    "name": "CustomReadPolicy",
    "acl": "Read",
    "statement": [
      {
        "effect": "allow",
        "action": ["fs:ReadObject", "fs:ListObjects"],
        "resource": "arn:lakefs:fs:::repository/*/object/*"
      }
    ]
  }'

# Attach policy to group
curl -X PUT http://localhost:8001/api/v1/auth/groups/DataScientists/policies/CustomReadPolicy

# List group policies
curl -s http://localhost:8001/api/v1/auth/groups/DataScientists/policies
```

## Monitoring and Maintenance

### Health Checks

```bash
# Basic health check
curl -f http://localhost:8001/_health

# Get version information
curl http://localhost:8001/api/v1/auth/version
```

### Logging

Configure structured logging for better observability:

```yaml
logging:
  level: "INFO"
  format: "json"
  fields:
    service: "aclserver"
    environment: "production"
```

### Database Maintenance

#### PostgreSQL Backup and Maintenance
```bash
# Create backup
pg_dump -h localhost -U aclserver aclserver > backup-$(date +%Y%m%d).sql

# Automated backup script
#!/bin/bash
BACKUP_DIR="/backups/aclserver"
DATE=$(date +%Y%m%d_%H%M%S)
pg_dump -h localhost -U aclserver aclserver | gzip > "$BACKUP_DIR/aclserver_$DATE.sql.gz"

# Keep only last 30 days
find "$BACKUP_DIR" -name "*.sql.gz" -mtime +30 -delete

# Database maintenance
psql -U aclserver -d aclserver -c "VACUUM ANALYZE;"
psql -U aclserver -d aclserver -c "REINDEX DATABASE aclserver;"
```

#### Docker Volume Management

```bash
# List Docker volumes
docker volume ls

# Backup volume data
docker run --rm -v lakefs_postgres_data:/data -v $(pwd):/backup alpine tar czf /backup/postgres-backup.tar.gz /data

# Restore volume data
docker run --rm -v lakefs_postgres_data:/data -v $(pwd):/backup alpine tar xzf /backup/postgres-backup.tar.gz -C /

# Remove volume (start fresh)
docker-compose down -v
docker volume rm lakefs_postgres_data
```

### Updates

```bash
# Update ACL server
cd contrib/auth/acl/cmd/acl
go build -o aclserver-new .

# For systemd service
sudo systemctl stop lakefs-acl
sudo mv aclserver-new /opt/lakefs-acl/aclserver
sudo systemctl start lakefs-acl

# For Docker
docker-compose down
docker-compose up --build -d
```

## Troubleshooting

### Common Issues

#### 1. "insufficient permissions: not allowed to fs:ListRepositories"
**Problem**: User doesn't have proper group membership or policies.

**Solution**:
```bash
# Check user's groups
curl -s http://localhost:8001/api/v1/auth/users/admin/groups

# Add user to Admins group
curl -X PUT http://localhost:8001/api/v1/auth/groups/Admins/members/admin

# Verify effective policies
curl -s http://localhost:8001/api/v1/auth/users/admin/policies?effective=true
```

#### 2. Connection Refused
**Problem**: ACL server not running or not accessible.

**Solution**:
```bash
# Check if service is running
docker-compose ps
# or
sudo systemctl status lakefs-acl

# Check network connectivity
curl -f http://localhost:8001/_health

# Check logs
docker-compose logs acl-server
# or
sudo journalctl -u lakefs-acl -f
```

#### 3. Authentication Errors
**Problem**: Encryption keys don't match between lakeFS and ACL server.

**Solution**:
- Verify both services use the same `ENCRYPT_SECRET_KEY`
- Check configuration files and environment variables
- Restart both services after key updates

#### 4. Database Connection Issues
**Problem**: Can't connect to database.

**Solution**:
```bash
# Check database connectivity
docker exec -it lakefs-postgres psql -U lakefs -d lakefs -c "\l"

# Verify connection string
echo $ACLSERVER_DATABASE_POSTGRES_CONNECTION_STRING

# Check database logs
docker-compose logs postgres
```

#### 5. Performance Issues
**Problem**: Slow response times.

**Solution**:
- Monitor resource usage: `docker stats`
- Adjust cache settings in configuration
- Check database performance
- Scale horizontally if needed

### Debug Mode

Enable debug logging for troubleshooting:

```bash
export ACLSERVER_LOGGING_LEVEL=DEBUG
./aclserver run --config .aclserver.yaml
```

### Log Analysis

```bash
# Follow logs in real-time
docker-compose logs -f acl-server

# Search for specific errors
docker-compose logs acl-server 2>&1 | grep -i error

# Check startup logs
docker-compose logs acl-server | head -20
```

### Production Security Checklist

- [ ] Use TLS/SSL certificates for HTTPS
- [ ] Implement proper firewall rules
- [ ] Use strong, unique encryption keys
- [ ] Enable database SSL connections
- [ ] Regular security updates
- [ ] Log monitoring and alerting
- [ ] Network isolation (VPC/private networks)
- [ ] Regular backups with encryption
- [ ] Access logging and audit trails

### Recommended for Production

- **Managed database services** (AWS RDS, GCP Cloud SQL, Azure Database)
- **Container orchestration** (Kubernetes with proper security policies)
- **Service mesh** for secure service-to-service communication
- **Monitoring and alerting** (Prometheus, Grafana, ELK stack)