# Enhanced vLLM container for standalone API service
FROM vllm/vllm-openai:v0.10.0

# Update system packages and install monitoring tools
RUN apt-get update && apt-get install -y \
    curl \
    htop \
    nvtop \
    jq \
    && rm -rf /var/lib/apt/lists/*

# Update NCCL for RTX 5090 support if needed
RUN pip install --upgrade \
    nvidia-nccl-cu12>=2.26.5 \
    prometheus-client \
    uvloop

# Create configuration directory
RUN mkdir -p /config

# Create enhanced startup script with logging and monitoring
RUN cat <<'EOF' > /start.sh
#!/bin/bash
set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}vLLM Standalone API Server${NC}"
echo -e "${GREEN}========================================${NC}"

# Display configuration
echo -e "${YELLOW}Configuration:${NC}"
echo "  Model: ${MODEL:-meta-llama/Llama-3.1-8B-Instruct}"
echo "  Port: ${PORT:-8000}"
echo "  Max Model Length: ${MAX_MODEL_LEN:-8192}"
echo "  GPU Memory Utilization: ${GPU_MEMORY_UTILIZATION:-0.9}"
echo "  Tensor Parallel Size: ${TENSOR_PARALLEL_SIZE:-1}"
echo "  Quantization: ${QUANTIZATION:-none}"

# Set environment variables for optimization
export PYTORCH_CUDA_ALLOC_CONF="${PYTORCH_CUDA_ALLOC_CONF:-expandable_segments:True}"
export VLLM_WORKER_MULTIPROC_METHOD="${VLLM_WORKER_MULTIPROC_METHOD:-spawn}"

# GPU-specific optimizations
if [ "${GPU_TYPE}" = "RTX5090" ]; then
    echo -e "${YELLOW}Applying RTX 5090 optimizations...${NC}"
    export NCCL_DEBUG="${NCCL_DEBUG:-INFO}"
    export NCCL_MIN_NRINGS="${NCCL_MIN_NRINGS:-2}"
    export NCCL_MAX_NRINGS="${NCCL_MAX_NRINGS:-4}"
    export NCCL_TREE_THRESHOLD="${NCCL_TREE_THRESHOLD:-0}"
    export NCCL_NET_GDR_LEVEL="${NCCL_NET_GDR_LEVEL:-5}"
    export NCCL_P2P_LEVEL="${NCCL_P2P_LEVEL:-SYS}"
fi

# Build vLLM command
VLLM_CMD="/usr/bin/python3 -m vllm.entrypoints.openai.api_server"
VLLM_ARGS="--model ${MODEL:-meta-llama/Llama-3.1-8B-Instruct}"
VLLM_ARGS="$VLLM_ARGS --port ${PORT:-8000}"
VLLM_ARGS="$VLLM_ARGS --host 0.0.0.0"
VLLM_ARGS="$VLLM_ARGS --max-model-len ${MAX_MODEL_LEN:-8192}"
VLLM_ARGS="$VLLM_ARGS --gpu-memory-utilization ${GPU_MEMORY_UTILIZATION:-0.9}"
VLLM_ARGS="$VLLM_ARGS --tensor-parallel-size ${TENSOR_PARALLEL_SIZE:-1}"
VLLM_ARGS="$VLLM_ARGS --trust-remote-code"

# Add optional parameters
if [ "${DTYPE}" != "" ]; then
    VLLM_ARGS="$VLLM_ARGS --dtype ${DTYPE}"
fi

if [ "${QUANTIZATION}" != "" ] && [ "${QUANTIZATION}" != "none" ]; then
    VLLM_ARGS="$VLLM_ARGS --quantization ${QUANTIZATION}"
fi

if [ "${SERVED_MODEL_NAME}" != "" ]; then
    VLLM_ARGS="$VLLM_ARGS --served-model-name ${SERVED_MODEL_NAME}"
fi

if [ "${ENABLE_PREFIX_CACHING}" = "true" ]; then
    VLLM_ARGS="$VLLM_ARGS --enable-prefix-caching"
fi

if [ "${ENABLE_CHUNKED_PREFILL}" = "true" ]; then
    VLLM_ARGS="$VLLM_ARGS --enable-chunked-prefill"
fi

if [ "${MAX_NUM_SEQS}" != "" ]; then
    VLLM_ARGS="$VLLM_ARGS --max-num-seqs ${MAX_NUM_SEQS}"
fi

if [ "${MAX_PARALLEL_LOADING_WORKERS}" != "" ]; then
    VLLM_ARGS="$VLLM_ARGS --max-parallel-loading-workers ${MAX_PARALLEL_LOADING_WORKERS}"
fi

# Add any additional arguments passed to the container
VLLM_ARGS="$VLLM_ARGS $@"

echo -e "${GREEN}Starting vLLM server...${NC}"
echo "Command: $VLLM_CMD $VLLM_ARGS"

# Start the server
exec $VLLM_CMD $VLLM_ARGS
EOF
RUN chmod +x /start.sh

# Create health check script
RUN cat <<'EOF' > /health_check.sh
#!/bin/bash
curl -f http://localhost:${PORT:-8000}/v1/models || exit 1
EOF
RUN chmod +x /health_check.sh

# Expose port
EXPOSE 8000

# Set up health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=120s --retries=3 \
    CMD /health_check.sh

# Set entrypoint
ENTRYPOINT ["bash", "/start.sh"]