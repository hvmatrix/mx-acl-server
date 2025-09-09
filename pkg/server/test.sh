#!/bin/bash

# ACL Server Test Script
# This script tests basic functionality of the lakeFS ACL Server

set -e

# Configuration
ACL_SERVER_URL="${ACL_SERVER_URL:-http://localhost:8001/api/v1}"
TEST_USER="testuser"
TEST_GROUP="TestGroup"
TEST_POLICY="TestPolicy"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test results
PASSED=0
FAILED=0

print_header() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}    LakeFS ACL Server Test Suite${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}Testing server: $ACL_SERVER_URL${NC}"
    echo
}

run_test() {
    local test_name="$1"
    local test_command="$2"
    local expected_status="$3"
    
    echo -n "Testing $test_name... "
    
    if status=$(eval "$test_command" 2>/dev/null); then
        if [[ -z "$expected_status" ]] || [[ "$status" == "$expected_status" ]]; then
            echo -e "${GREEN}PASS${NC}"
            ((PASSED++))
            return 0
        else
            echo -e "${RED}FAIL${NC} (unexpected status: $status)"
            ((FAILED++))
            return 1
        fi
    else
        echo -e "${RED}FAIL${NC}"
        ((FAILED++))
        return 1
    fi
}

# Test health endpoint
test_health() {
    local health_url="${ACL_SERVER_URL%/api/v1}/_health"
    run_test "Health Check" \
        "curl -s -o /dev/null -w '%{http_code}' $health_url" \
        "200"
}

# Test version endpoint
test_version() {
    run_test "Version Check" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/version" \
        "200"
}

# Test list users (should be empty initially)
test_list_users() {
    run_test "List Users" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/users" \
        "200"
}

# Test create user
test_create_user() {
    run_test "Create User" \
        "curl -s -o /dev/null -w '%{http_code}' -X POST $ACL_SERVER_URL/auth/users -H 'Content-Type: application/json' -d '{\"username\":\"$TEST_USER\",\"email\":\"$TEST_USER@example.com\"}'" \
        "201"
}

# Test get user
test_get_user() {
    run_test "Get User" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/users/$TEST_USER" \
        "200"
}

# Test create credentials
test_create_credentials() {
    run_test "Create Credentials" \
        "curl -s -o /dev/null -w '%{http_code}' -X POST $ACL_SERVER_URL/auth/users/$TEST_USER/credentials" \
        "201"
}

# Test list credentials
test_list_credentials() {
    run_test "List User Credentials" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/users/$TEST_USER/credentials" \
        "200"
}

# Test list groups (should have default groups)
test_list_groups() {
    run_test "List Groups" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/groups" \
        "200"
}

# Test create group
test_create_group() {
    run_test "Create Group" \
        "curl -s -o /dev/null -w '%{http_code}' -X POST $ACL_SERVER_URL/auth/groups -H 'Content-Type: application/json' -d '{\"id\":\"$TEST_GROUP\",\"description\":\"Test group\"}'" \
        "201"
}

# Test get group
test_get_group() {
    run_test "Get Group" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/groups/$TEST_GROUP" \
        "200"
}

# Test add user to group
test_add_user_to_group() {
    run_test "Add User to Group" \
        "curl -s -o /dev/null -w '%{http_code}' -X PUT $ACL_SERVER_URL/auth/groups/$TEST_GROUP/members/$TEST_USER" \
        "201"
}

# Test list group members
test_list_group_members() {
    run_test "List Group Members" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/groups/$TEST_GROUP/members" \
        "200"
}

# Test list user groups
test_list_user_groups() {
    run_test "List User Groups" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/users/$TEST_USER/groups" \
        "200"
}

# Test list policies (should have default policies)
test_list_policies() {
    run_test "List Policies" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/policies" \
        "200"
}

# Test create policy
test_create_policy() {
    run_test "Create Policy" \
        "curl -s -o /dev/null -w '%{http_code}' -X POST $ACL_SERVER_URL/auth/policies -H 'Content-Type: application/json' -d '{\"name\":\"$TEST_POLICY\",\"acl\":\"Read\"}'" \
        "201"
}

# Test get policy
test_get_policy() {
    run_test "Get Policy" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/policies/$TEST_POLICY" \
        "200"
}

# Test attach policy to user
test_attach_policy_to_user() {
    run_test "Attach Policy to User" \
        "curl -s -o /dev/null -w '%{http_code}' -X PUT $ACL_SERVER_URL/auth/users/$TEST_USER/policies/$TEST_POLICY" \
        "201"
}

# Test list user policies
test_list_user_policies() {
    run_test "List User Policies" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/users/$TEST_USER/policies" \
        "200"
}

# Test attach policy to group
test_attach_policy_to_group() {
    run_test "Attach Policy to Group" \
        "curl -s -o /dev/null -w '%{http_code}' -X PUT $ACL_SERVER_URL/auth/groups/$TEST_GROUP/policies/$TEST_POLICY" \
        "201"
}

# Test list group policies
test_list_group_policies() {
    run_test "List Group Policies" \
        "curl -s -o /dev/null -w '%{http_code}' $ACL_SERVER_URL/auth/groups/$TEST_GROUP/policies" \
        "200"
}

# Cleanup tests (removal operations)
test_detach_policy_from_user() {
    run_test "Detach Policy from User" \
        "curl -s -o /dev/null -w '%{http_code}' -X DELETE $ACL_SERVER_URL/auth/users/$TEST_USER/policies/$TEST_POLICY" \
        "204"
}

test_detach_policy_from_group() {
    run_test "Detach Policy from Group" \
        "curl -s -o /dev/null -w '%{http_code}' -X DELETE $ACL_SERVER_URL/auth/groups/$TEST_GROUP/policies/$TEST_POLICY" \
        "204"
}

test_remove_user_from_group() {
    run_test "Remove User from Group" \
        "curl -s -o /dev/null -w '%{http_code}' -X DELETE $ACL_SERVER_URL/auth/groups/$TEST_GROUP/members/$TEST_USER" \
        "204"
}

test_delete_policy() {
    run_test "Delete Policy" \
        "curl -s -o /dev/null -w '%{http_code}' -X DELETE $ACL_SERVER_URL/auth/policies/$TEST_POLICY" \
        "204"
}

test_delete_group() {
    run_test "Delete Group" \
        "curl -s -o /dev/null -w '%{http_code}' -X DELETE $ACL_SERVER_URL/auth/groups/$TEST_GROUP" \
        "204"
}

test_delete_user() {
    run_test "Delete User" \
        "curl -s -o /dev/null -w '%{http_code}' -X DELETE $ACL_SERVER_URL/auth/users/$TEST_USER" \
        "204"
}

# Test connectivity
test_connectivity() {
    echo -e "${BLUE}Testing connectivity to ACL server...${NC}"
    
    local health_url="${ACL_SERVER_URL%/api/v1}/_health"
    if ! curl -s --connect-timeout 5 "$health_url" > /dev/null; then
        echo -e "${RED}Error: Cannot connect to ACL server at $ACL_SERVER_URL${NC}"
        echo -e "${YELLOW}Please ensure the ACL server is running and accessible${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}Connection successful${NC}"
    echo
}

# Run all tests
run_all_tests() {
    echo -e "${BLUE}Running ACL Server API tests...${NC}"
    echo
    
    # Basic connectivity and health tests
    test_health
    test_version
    
    # User management tests
    test_list_users
    test_create_user
    test_get_user
    
    # Credential management tests
    test_create_credentials
    test_list_credentials
    
    # Group management tests
    test_list_groups
    test_create_group
    test_get_group
    test_add_user_to_group
    test_list_group_members
    test_list_user_groups
    
    # Policy management tests
    test_list_policies
    test_create_policy
    test_get_policy
    
    # Policy attachment tests
    test_attach_policy_to_user
    test_list_user_policies
    test_attach_policy_to_group
    test_list_group_policies
    
    # Cleanup tests
    test_detach_policy_from_user
    test_detach_policy_from_group
    test_remove_user_from_group
    test_delete_policy
    test_delete_group
    test_delete_user
}

# Print test results
print_results() {
    echo
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}           Test Results${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo -e "${GREEN}Passed: $PASSED${NC}"
    echo -e "${RED}Failed: $FAILED${NC}"
    echo -e "${BLUE}Total:  $((PASSED + FAILED))${NC}"
    
    if [[ $FAILED -eq 0 ]]; then
        echo
        echo -e "${GREEN}All tests passed! ✅${NC}"
        echo -e "${GREEN}ACL Server is working correctly.${NC}"
        exit 0
    else
        echo
        echo -e "${RED}Some tests failed! ❌${NC}"
        echo -e "${YELLOW}Please check the ACL server logs for more details.${NC}"
        exit 1
    fi
}

# Show usage
show_usage() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  -h, --help              Show this help message"
    echo "  -u, --url URL           ACL server URL [default: http://localhost:8001/api/v1]"
    echo "  --connectivity-only     Only test connectivity"
    echo "  --skip-cleanup          Skip cleanup tests"
    echo
    echo "Environment variables:"
    echo "  ACL_SERVER_URL          ACL server base URL"
    echo
    echo "Examples:"
    echo "  $0                              # Run all tests"
    echo "  $0 --url http://acl:8001/api/v1 # Test remote server"
    echo "  $0 --connectivity-only          # Quick connectivity test"
}

# Parse command line arguments
main() {
    local connectivity_only=false
    local skip_cleanup=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_usage
                exit 0
                ;;
            -u|--url)
                ACL_SERVER_URL="$2"
                shift 2
                ;;
            --connectivity-only)
                connectivity_only=true
                shift
                ;;
            --skip-cleanup)
                skip_cleanup=true
                shift
                ;;
            *)
                echo -e "${RED}Unknown option: $1${NC}"
                show_usage
                exit 1
                ;;
        esac
    done
    
    print_header
    test_connectivity
    
    if [[ "$connectivity_only" == true ]]; then
        echo -e "${GREEN}Connectivity test completed successfully!${NC}"
        exit 0
    fi
    
    run_all_tests
    print_results
}

# Check if curl is available
if ! command -v curl &> /dev/null; then
    echo -e "${RED}Error: curl is required but not installed${NC}"
    exit 1
fi

main "$@"
