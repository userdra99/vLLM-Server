#!/bin/bash

# Test script for vLLM API server

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
API_URL="${VLLM_API_URL:-http://localhost:8000}"

echo -e "${BLUE}════════════════════════════════════════${NC}"
echo -e "${BLUE}vLLM API Server Test Suite${NC}"
echo -e "${BLUE}════════════════════════════════════════${NC}"
echo ""

# Function to test endpoint
test_endpoint() {
    local name="$1"
    local method="$2"
    local endpoint="$3"
    local data="$4"
    
    echo -e "${YELLOW}Testing: ${name}${NC}"
    
    if [ "$method" = "GET" ]; then
        response=$(curl -s -w "\n%{http_code}" "${API_URL}${endpoint}")
    else
        response=$(curl -s -w "\n%{http_code}" -X POST \
            -H "Content-Type: application/json" \
            -d "$data" \
            "${API_URL}${endpoint}")
    fi
    
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n-1)
    
    if [ "$http_code" = "200" ]; then
        echo -e "${GREEN}✓ ${name} - Success (HTTP ${http_code})${NC}"
        if command -v jq &> /dev/null; then
            echo "$body" | jq -C '.' | head -20
        else
            echo "$body" | head -100
        fi
    else
        echo -e "${RED}✗ ${name} - Failed (HTTP ${http_code})${NC}"
        echo "$body"
    fi
    echo ""
}

# Test 1: Health Check
echo -e "${BLUE}Test 1: Health Check${NC}"
test_endpoint "Health Check" "GET" "/health" ""

# Test 2: List Models
echo -e "${BLUE}Test 2: List Models${NC}"
test_endpoint "List Models" "GET" "/v1/models" ""

# Test 3: Simple Chat Completion
echo -e "${BLUE}Test 3: Simple Chat Completion${NC}"
chat_data='{
  "model": "meta-llama/Llama-3.1-8B-Instruct",
  "messages": [
    {"role": "system", "content": "You are a helpful assistant. Keep responses brief."},
    {"role": "user", "content": "What is 2+2?"}
  ],
  "max_tokens": 50,
  "temperature": 0.1
}'
test_endpoint "Chat Completion" "POST" "/v1/chat/completions" "$chat_data"

# Test 4: Text Completion
echo -e "${BLUE}Test 4: Text Completion${NC}"
completion_data='{
  "model": "meta-llama/Llama-3.1-8B-Instruct",
  "prompt": "The capital of France is",
  "max_tokens": 10,
  "temperature": 0.1
}'
test_endpoint "Text Completion" "POST" "/v1/completions" "$completion_data"

# Test 5: Streaming (if supported)
echo -e "${BLUE}Test 5: Streaming Chat Completion${NC}"
echo -e "${YELLOW}Testing: Streaming Response${NC}"
curl -N -X POST "${API_URL}/v1/chat/completions" \
    -H "Content-Type: application/json" \
    -d '{
      "model": "meta-llama/Llama-3.1-8B-Instruct",
      "messages": [{"role": "user", "content": "Count from 1 to 3"}],
      "max_tokens": 50,
      "stream": true
    }' 2>/dev/null | head -10

echo -e "${GREEN}✓ Streaming test completed${NC}"
echo ""

# Test 6: Performance Test
echo -e "${BLUE}Test 6: Performance Test${NC}"
echo -e "${YELLOW}Sending 5 concurrent requests...${NC}"

for i in {1..5}; do
    (
        start_time=$(date +%s%N)
        curl -s -X POST "${API_URL}/v1/chat/completions" \
            -H "Content-Type: application/json" \
            -d '{
              "model": "meta-llama/Llama-3.1-8B-Instruct",
              "messages": [{"role": "user", "content": "Say hello"}],
              "max_tokens": 20
            }' > /dev/null
        end_time=$(date +%s%N)
        duration=$((($end_time - $start_time) / 1000000))
        echo -e "  Request $i completed in ${duration}ms"
    ) &
done
wait
echo -e "${GREEN}✓ Performance test completed${NC}"
echo ""

# Summary
echo -e "${BLUE}════════════════════════════════════════${NC}"
echo -e "${GREEN}Test suite completed!${NC}"
echo -e "${BLUE}════════════════════════════════════════${NC}"
echo ""
echo "API Server URL: ${API_URL}"
echo ""
echo "To run more comprehensive tests:"
echo "  python3 client_example.py"
echo ""