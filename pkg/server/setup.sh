#!/bin/bash

# LakeFS ACL Server Setup Script
# This script helps you set up and run the lakeFS ACL Server

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
DB_TYPE="postgres"
DB_HOST="localhost"
DB_PORT="5432"
DB_NAME="aclserver"
DB_USER="aclserver"
DB_PASS="aclserver"
ACL_PORT="8001"
ENCRYPTION_KEY=""

print_header() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}    LakeFS ACL Server Setup Script${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo
}

print_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  -h, --help              Show this help message"
    echo "  -t, --db-type TYPE      Database type (postgres, local, dynamodb) [default: postgres]"
    echo "  -H, --db-host HOST      Database host [default: localhost]"
    echo "  -P, --db-port PORT      Database port [default: 5432]"
    echo "  -d, --db-name NAME      Database name [default: aclserver]"
    echo "  -u, --db-user USER      Database user [default: aclserver]"
    echo "  -p, --db-pass PASS      Database password [default: aclserver]"
    echo "  -l, --listen-port PORT  ACL server listen port [default: 8001]"
    echo "  -k, --encryption-key KEY Encryption key (if not provided, will be generated)"
    echo "  --docker                Use Docker Compose to run with PostgreSQL"
    echo "  --build-only            Only build the binary, don't run setup"
    echo
    echo "Examples:"
    echo "  $0                              # Interactive setup with defaults"
    echo "  $0 --docker                     # Run with Docker Compose"
    echo "  $0 --db-type local              # Use local BadgerDB"
    echo "  $0 --build-only                 # Just build the binary"
}

generate_encryption_key() {
    # Generate a secure 32-character encryption key
    openssl rand -hex 32 2>/dev/null || head -c 32 /dev/urandom | xxd -p -c 32 | head -n 1
}

create_config_file() {
    local config_file="$1"
    
    if [[ -z "$ENCRYPTION_KEY" ]]; then
        echo -e "${YELLOW}Generating encryption key...${NC}"
        ENCRYPTION_KEY=$(generate_encryption_key)
    fi
    
    echo -e "${BLUE}Creating configuration file: $config_file${NC}"
    
    cat > "$config_file" << EOF
---
listen_address: "0.0.0.0:$ACL_PORT"

database:
  type: "$DB_TYPE"
EOF

    if [[ "$DB_TYPE" == "postgres" ]]; then
        cat >> "$config_file" << EOF
  postgres:
    connection_string: "postgres://$DB_USER:$DB_PASS@$DB_HOST:$DB_PORT/$DB_NAME?sslmode=disable"
    max_open_connections: 25
    max_idle_connections: 25
    connection_max_lifetime: "5m"
EOF
    elif [[ "$DB_TYPE" == "local" ]]; then
        cat >> "$config_file" << EOF
  local:
    path: "~/aclserver/metadata"
    prefetch_size: 256
    sync_writes: true
EOF
    elif [[ "$DB_TYPE" == "dynamodb" ]]; then
        cat >> "$config_file" << EOF
  dynamodb:
    table_name: "aclserver"
    scan_limit: 1024
EOF
    fi

    cat >> "$config_file" << EOF

encrypt:
  secret_key: "$ENCRYPTION_KEY"

cache:
  enabled: true
  size: 1024
  ttl: "20s"
  jitter: "3s"
EOF
    
    echo -e "${GREEN}Configuration file created successfully!${NC}"
    echo -e "${YELLOW}Encryption key: $ENCRYPTION_KEY${NC}"
    echo -e "${YELLOW}Please save this encryption key securely!${NC}"
}

build_binary() {
    echo -e "${BLUE}Building ACL server binary...${NC}"
    
    if [[ ! -f "go.mod" ]]; then
        echo -e "${RED}Error: Must run from lakeFS root directory${NC}"
        exit 1
    fi
    
    cd contrib/auth/acl/cmd/acl
    go build -o aclserver .
    cd - > /dev/null
    
    echo -e "${GREEN}Binary built successfully: contrib/auth/acl/cmd/acl/aclserver${NC}"
}

setup_database() {
    if [[ "$DB_TYPE" == "postgres" ]]; then
        echo -e "${BLUE}Setting up PostgreSQL database...${NC}"
        
        # Check if PostgreSQL is running
        if ! pg_isready -h "$DB_HOST" -p "$DB_PORT" > /dev/null 2>&1; then
            echo -e "${YELLOW}PostgreSQL is not running on $DB_HOST:$DB_PORT${NC}"
            echo -e "${YELLOW}Please start PostgreSQL or use --docker option${NC}"
            return 1
        fi
        
        # Create database if it doesn't exist
        psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -lqt | cut -d \| -f 1 | grep -qw "$DB_NAME" || {
            echo -e "${BLUE}Creating database $DB_NAME...${NC}"
            createdb -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" "$DB_NAME"
        }
        
        echo -e "${GREEN}Database setup completed!${NC}"
    elif [[ "$DB_TYPE" == "local" ]]; then
        echo -e "${BLUE}Using local BadgerDB - no additional setup required${NC}"
    elif [[ "$DB_TYPE" == "dynamodb" ]]; then
        echo -e "${BLUE}Using DynamoDB - ensure AWS credentials are configured${NC}"
    fi
}

run_with_docker() {
    echo -e "${BLUE}Running ACL server with Docker Compose...${NC}"
    
    if [[ ! -f "contrib/auth/acl/docker-compose.yml" ]]; then
        echo -e "${RED}Error: docker-compose.yml not found${NC}"
        exit 1
    fi
    
    cd contrib/auth/acl
    
    echo -e "${YELLOW}Starting services...${NC}"
    docker-compose up --build -d
    
    echo -e "${GREEN}Services started successfully!${NC}"
    echo -e "${BLUE}ACL Server: http://localhost:8001${NC}"
    echo -e "${BLUE}PostgreSQL: localhost:5432${NC}"
    echo
    echo "To view logs: docker-compose logs -f"
    echo "To stop: docker-compose down"
    
    cd - > /dev/null
}

run_server() {
    local config_file="$1"
    
    echo -e "${BLUE}Starting ACL server...${NC}"
    echo -e "${BLUE}Config file: $config_file${NC}"
    echo -e "${BLUE}Listen address: 0.0.0.0:$ACL_PORT${NC}"
    echo
    
    ./contrib/auth/acl/cmd/acl/aclserver run --config "$config_file"
}

print_lakefs_config() {
    echo
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}    LakeFS Configuration${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo
    echo "Add the following to your lakeFS config.yaml:"
    echo
    echo "auth:"
    echo "  encrypt:"
    echo "    secret_key: \"$ENCRYPTION_KEY\""
    echo "  ui_config:"
    echo "    rbac: \"simplified\""
    echo "  api:"
    echo "    endpoint: \"http://localhost:$ACL_PORT/api/v1\""
    echo "    # token: \"optional-jwt-token\"  # Optional"
    echo
    echo -e "${YELLOW}Important: Use the same encryption key in both lakeFS and ACL server!${NC}"
}

interactive_setup() {
    echo -e "${BLUE}Interactive setup mode${NC}"
    echo
    
    read -p "Database type (postgres/local/dynamodb) [$DB_TYPE]: " input
    DB_TYPE=${input:-$DB_TYPE}
    
    if [[ "$DB_TYPE" == "postgres" ]]; then
        read -p "Database host [$DB_HOST]: " input
        DB_HOST=${input:-$DB_HOST}
        
        read -p "Database port [$DB_PORT]: " input
        DB_PORT=${input:-$DB_PORT}
        
        read -p "Database name [$DB_NAME]: " input
        DB_NAME=${input:-$DB_NAME}
        
        read -p "Database user [$DB_USER]: " input
        DB_USER=${input:-$DB_USER}
        
        read -s -p "Database password [$DB_PASS]: " input
        echo
        DB_PASS=${input:-$DB_PASS}
    fi
    
    read -p "ACL server port [$ACL_PORT]: " input
    ACL_PORT=${input:-$ACL_PORT}
    
    read -p "Encryption key (leave empty to generate): " input
    ENCRYPTION_KEY=${input}
}

main() {
    local use_docker=false
    local build_only=false
    local interactive=true
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                print_usage
                exit 0
                ;;
            -t|--db-type)
                DB_TYPE="$2"
                interactive=false
                shift 2
                ;;
            -H|--db-host)
                DB_HOST="$2"
                interactive=false
                shift 2
                ;;
            -P|--db-port)
                DB_PORT="$2"
                interactive=false
                shift 2
                ;;
            -d|--db-name)
                DB_NAME="$2"
                interactive=false
                shift 2
                ;;
            -u|--db-user)
                DB_USER="$2"
                interactive=false
                shift 2
                ;;
            -p|--db-pass)
                DB_PASS="$2"
                interactive=false
                shift 2
                ;;
            -l|--listen-port)
                ACL_PORT="$2"
                interactive=false
                shift 2
                ;;
            -k|--encryption-key)
                ENCRYPTION_KEY="$2"
                interactive=false
                shift 2
                ;;
            --docker)
                use_docker=true
                interactive=false
                shift
                ;;
            --build-only)
                build_only=true
                interactive=false
                shift
                ;;
            *)
                echo -e "${RED}Unknown option: $1${NC}"
                print_usage
                exit 1
                ;;
        esac
    done
    
    print_header
    
    if [[ "$use_docker" == true ]]; then
        run_with_docker
        exit 0
    fi
    
    # Build binary
    build_binary
    
    if [[ "$build_only" == true ]]; then
        echo -e "${GREEN}Build completed successfully!${NC}"
        exit 0
    fi
    
    # Interactive setup if no options provided
    if [[ "$interactive" == true ]]; then
        interactive_setup
    fi
    
    # Create configuration
    local config_file="aclserver.yaml"
    create_config_file "$config_file"
    
    # Setup database
    if ! setup_database; then
        echo -e "${RED}Database setup failed${NC}"
        exit 1
    fi
    
    # Print lakeFS configuration
    print_lakefs_config
    
    # Ask if user wants to start the server
    echo
    read -p "Start the ACL server now? (y/N): " start_server
    if [[ "$start_server" =~ ^[Yy]$ ]]; then
        run_server "$config_file"
    else
        echo
        echo -e "${GREEN}Setup completed!${NC}"
        echo -e "${BLUE}To start the server manually:${NC}"
        echo "  ./contrib/auth/acl/cmd/acl/aclserver run --config $config_file"
    fi
}

# Check if running from correct directory
if [[ ! -f "go.mod" ]] || [[ ! -d "contrib/auth/acl" ]]; then
    echo -e "${RED}Error: Please run this script from the lakeFS root directory${NC}"
    exit 1
fi

main "$@"
