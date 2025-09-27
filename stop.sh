#!/bin/bash

# vLLM Standalone API Server Stop Script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Stopping vLLM API server...${NC}"

# Stop the containers
docker compose down

echo -e "${GREEN}✓ vLLM API server stopped successfully.${NC}"

# Optional: Clean up volumes
read -p "Do you want to remove model cache volumes? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    docker compose down -v
    echo -e "${GREEN}✓ Volumes removed.${NC}"
fi