#!/bin/bash

# vLLM Standalone API Server Startup Script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}╔════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║     vLLM Standalone API Server         ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════╝${NC}"

# Check if .env file exists, if not copy from example
if [ ! -f .env ]; then
    echo -e "${YELLOW}No .env file found. Creating from .env.example...${NC}"
    cp .env.example .env
    echo -e "${RED}Please edit .env file with your configuration before running.${NC}"
    exit 1
fi

# Load environment variables
source .env

# Check for HUGGING_FACE_HUB_TOKEN
if [ "$HUGGING_FACE_HUB_TOKEN" = "your_huggingface_token_here" ] || [ -z "$HUGGING_FACE_HUB_TOKEN" ]; then
    echo -e "${YELLOW}Warning: HUGGING_FACE_HUB_TOKEN not set or using default value.${NC}"
    echo -e "${YELLOW}Some models (like Llama) require authentication.${NC}"
    read -p "Continue without token? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Display configuration
echo -e "${GREEN}Configuration:${NC}"
echo "  Model: $MODEL"
echo "  Port: $VLLM_PORT"
echo "  GPU(s): $CUDA_VISIBLE_DEVICES"
echo "  Tensor Parallel Size: $TENSOR_PARALLEL_SIZE"
echo "  Max Model Length: $MAX_MODEL_LEN"
echo "  GPU Memory Utilization: $GPU_MEMORY_UTILIZATION"
echo ""

# Check GPU availability
echo -e "${YELLOW}Checking GPU availability...${NC}"
if ! command -v nvidia-smi &> /dev/null; then
    echo -e "${RED}nvidia-smi not found. Please ensure NVIDIA drivers are installed.${NC}"
    exit 1
fi

nvidia-smi --query-gpu=name,memory.total,memory.free --format=csv,noheader
echo ""

# Pull latest image if needed
echo -e "${YELLOW}Building/updating Docker image...${NC}"
docker compose build

# Start the service
echo -e "${GREEN}Starting vLLM API server...${NC}"
docker compose up -d

# Wait for service to be ready
echo -e "${YELLOW}Waiting for vLLM to be ready...${NC}"
MAX_RETRIES=60
RETRY_COUNT=0

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    if curl -s -f http://localhost:$VLLM_PORT/v1/models > /dev/null 2>&1; then
        echo -e "${GREEN}✓ vLLM API server is ready!${NC}"
        break
    fi
    echo -n "."
    sleep 5
    RETRY_COUNT=$((RETRY_COUNT + 1))
done

if [ $RETRY_COUNT -eq $MAX_RETRIES ]; then
    echo -e "${RED}Failed to start vLLM server. Check logs with: docker compose logs${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}════════════════════════════════════════${NC}"
echo -e "${GREEN}vLLM API Server is running!${NC}"
echo -e "${GREEN}════════════════════════════════════════${NC}"
echo ""
echo "API Endpoints:"
echo "  - Base URL: http://localhost:$VLLM_PORT"
echo "  - Models: http://localhost:$VLLM_PORT/v1/models"
echo "  - Chat Completions: http://localhost:$VLLM_PORT/v1/chat/completions"
echo "  - Completions: http://localhost:$VLLM_PORT/v1/completions"
echo "  - Embeddings: http://localhost:$VLLM_PORT/v1/embeddings"
echo ""
echo "Commands:"
echo "  - View logs: docker compose logs -f"
echo "  - Stop server: docker compose down"
echo "  - Restart server: docker compose restart"
echo ""