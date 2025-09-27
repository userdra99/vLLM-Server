# vLLM Standalone API Server

A production-ready, standalone vLLM Docker container that serves Large Language Models via OpenAI-compatible API endpoints. This container can be used by any application or project that needs LLM inference capabilities.

## Features

- **OpenAI-Compatible API**: Drop-in replacement for OpenAI API
- **High Performance**: Optimized for throughput with continuous batching
- **Multi-GPU Support**: Tensor parallelism for large models
- **Model Flexibility**: Support for any HuggingFace model
- **Production Ready**: Health checks, logging, monitoring
- **Easy Integration**: Works with LangChain, LlamaIndex, OpenAI SDK
- **Load Balancing**: Optional Nginx load balancer for multiple instances
- **GPU Optimizations**: Specific optimizations for RTX 5090, A100, H100

## Quick Start

### 1. Prerequisites

- Docker and Docker Compose installed
- NVIDIA GPU with CUDA support
- NVIDIA Container Toolkit installed
- (Optional) HuggingFace account for gated models

### 2. Setup

```bash
# Clone or navigate to the vllm-standalone directory
cd vllm-standalone

# Copy environment file
cp .env.example .env

# Edit .env with your configuration
# Especially set HUGGING_FACE_HUB_TOKEN for gated models
nano .env

# Make scripts executable
chmod +x start.sh stop.sh
```

### 3. Start the Server

```bash
./start.sh
```

The server will be available at `http://localhost:8000` (or your configured port).

### 4. Test the Server

```bash
# List available models
curl http://localhost:8000/v1/models

# Test chat completion
curl -X POST http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "meta-llama/Llama-3.1-8B-Instruct",
    "messages": [{"role": "user", "content": "Hello!"}],
    "max_tokens": 50
  }'
```

## Configuration

### Environment Variables

Key configuration options in `.env`:

| Variable | Description | Default |
|----------|-------------|---------|
| `MODEL` | HuggingFace model ID or local path | `meta-llama/Llama-3.1-8B-Instruct` |
| `VLLM_PORT` | API server port | `8000` |
| `MAX_MODEL_LEN` | Maximum sequence length | `8192` |
| `GPU_MEMORY_UTILIZATION` | GPU memory usage (0.0-1.0) | `0.9` |
| `TENSOR_PARALLEL_SIZE` | Number of GPUs for tensor parallelism | `1` |
| `QUANTIZATION` | Quantization method (none, awq, gptq, fp8) | `none` |
| `CUDA_VISIBLE_DEVICES` | GPU device IDs to use | `0` |

See `.env.example` for all available options.

### Supported Models

Any HuggingFace model that works with vLLM:

- **Llama Family**: Llama-3.1, Llama-3.2, Llama-2
- **Mistral**: Mistral-7B, Mixtral-8x7B
- **Qwen**: Qwen2, Qwen2.5
- **Yi**: Yi-34B, Yi-6B
- **Phi**: Phi-3
- **Custom Models**: Any compatible HuggingFace model

## API Endpoints

### OpenAI-Compatible Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/v1/models` | GET | List available models |
| `/v1/chat/completions` | POST | Create chat completion |
| `/v1/completions` | POST | Create text completion |
| `/v1/embeddings` | POST | Generate embeddings (if model supports) |
| `/health` | GET | Health check endpoint |

### Example API Calls

#### Chat Completion

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://localhost:8000/v1",
    api_key="EMPTY"  # vLLM doesn't require API key
)

response = client.chat.completions.create(
    model="meta-llama/Llama-3.1-8B-Instruct",
    messages=[
        {"role": "system", "content": "You are a helpful assistant."},
        {"role": "user", "content": "What is Docker?"}
    ],
    temperature=0.7,
    max_tokens=500
)

print(response.choices[0].message.content)
```

#### Streaming

```python
stream = client.chat.completions.create(
    model="meta-llama/Llama-3.1-8B-Instruct",
    messages=[{"role": "user", "content": "Count to 5"}],
    stream=True
)

for chunk in stream:
    if chunk.choices[0].delta.content:
        print(chunk.choices[0].delta.content, end="")
```

## Integration Examples

### LangChain

```python
from langchain_openai import ChatOpenAI

llm = ChatOpenAI(
    base_url="http://localhost:8000/v1",
    api_key="EMPTY",
    model="meta-llama/Llama-3.1-8B-Instruct",
    temperature=0.7
)

response = llm.invoke("What is vLLM?")
print(response.content)
```

### LlamaIndex

```python
from llama_index.llms.openai import OpenAI
from llama_index.core import Settings

Settings.llm = OpenAI(
    api_base="http://localhost:8000/v1",
    api_key="EMPTY",
    model="meta-llama/Llama-3.1-8B-Instruct"
)

response = Settings.llm.complete("Explain containerization")
print(response.text)
```

### cURL

```bash
curl -X POST http://localhost:8000/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "meta-llama/Llama-3.1-8B-Instruct",
    "messages": [
      {"role": "user", "content": "Hello, how are you?"}
    ],
    "temperature": 0.7,
    "max_tokens": 100
  }'
```

## Advanced Features

### Multi-GPU Setup

For models requiring multiple GPUs:

```bash
# In .env
TENSOR_PARALLEL_SIZE=2
CUDA_VISIBLE_DEVICES=0,1
```

### Quantization

For reduced memory usage:

```bash
# In .env
QUANTIZATION=awq  # or gptq, fp8
```

### Load Balancing

To run multiple vLLM instances with load balancing:

```bash
# Start with load balancer profile
docker compose --profile load-balancing up -d

# Access via load balancer at port 80
curl http://localhost/v1/models
```

### Performance Tuning

```bash
# Optimizations in .env
MAX_NUM_SEQS=256  # Batch size
ENABLE_PREFIX_CACHING=true  # Cache common prefixes
ENABLE_CHUNKED_PREFILL=true  # Better throughput
GPU_MEMORY_UTILIZATION=0.95  # Use more GPU memory
```

### RTX 5090 Optimizations

For RTX 5090 GPUs:

```bash
# In .env
GPU_TYPE=RTX5090
```

This enables specific NCCL optimizations for RTX 5090.

## Monitoring

### View Logs

```bash
# Real-time logs
docker compose logs -f

# Last 100 lines
docker compose logs --tail=100
```

### Health Check

```bash
# Check if server is healthy
curl http://localhost:8000/health

# Check available models
curl http://localhost:8000/v1/models
```

### GPU Usage

```bash
# Monitor GPU usage
nvidia-smi -l 1

# Or inside container
docker compose exec vllm-api nvidia-smi
```

## Troubleshooting

### Common Issues

1. **Out of Memory (OOM)**
   - Reduce `MAX_MODEL_LEN`
   - Reduce `GPU_MEMORY_UTILIZATION`
   - Use quantization
   - Use smaller model

2. **Slow Inference**
   - Increase `MAX_NUM_SEQS` for better batching
   - Enable prefix caching
   - Use tensor parallelism for large models

3. **Connection Refused**
   - Check if container is running: `docker compose ps`
   - Check logs: `docker compose logs`
   - Verify port mapping in docker-compose.yml

4. **Model Not Found**
   - Ensure `HUGGING_FACE_HUB_TOKEN` is set for gated models
   - Check model name is correct
   - Verify internet connection for model download

### Debug Mode

Enable debug logging:

```bash
# In .env
VLLM_LOGGING_LEVEL=DEBUG
```

## Integration with Main Application

To update your main application to use this vLLM server:

```python
# In your app configuration
import os

# Point to standalone vLLM server
VLLM_API_BASE = os.getenv("VLLM_API_BASE", "http://localhost:8000/v1")
VLLM_API_KEY = os.getenv("VLLM_API_KEY", "EMPTY")

# Use with OpenAI client
from openai import OpenAI

client = OpenAI(
    base_url=VLLM_API_BASE,
    api_key=VLLM_API_KEY
)

# Now use client as normal
```

## Docker Commands

### Basic Operations

```bash
# Start server
docker compose up -d

# Stop server
docker compose down

# Restart server
docker compose restart

# View logs
docker compose logs -f

# Execute command in container
docker compose exec vllm-api bash
```

### Cleanup

```bash
# Stop and remove containers
docker compose down

# Also remove volumes (model cache)
docker compose down -v

# Remove images
docker compose down --rmi all
```

## Security Considerations

1. **Network Security**
   - Use firewall rules to restrict access
   - Consider using reverse proxy with authentication
   - Enable HTTPS for production

2. **Resource Limits**
   - Set appropriate memory limits
   - Configure GPU allocation
   - Use rate limiting

3. **Model Security**
   - Verify model sources
   - Use trusted model repositories
   - Implement content filtering if needed

## Performance Benchmarks

Typical performance on various GPUs:

| GPU | Model | Batch Size | Throughput |
|-----|-------|------------|------------|
| RTX 3090 | Llama-3.1-8B | 32 | ~2000 tokens/sec |
| RTX 4090 | Llama-3.1-8B | 64 | ~4000 tokens/sec |
| A100 40GB | Llama-3.1-8B | 128 | ~8000 tokens/sec |
| RTX 5090 | Llama-3.1-8B | 128 | ~10000 tokens/sec |

*Note: Actual performance depends on model size, sequence length, and hardware configuration.*

## Contributing

Feel free to submit issues and enhancement requests!

## License

This project follows the same license as the main RAG project.

## Support

For issues specific to vLLM, see: https://github.com/vllm-project/vllm

For integration issues, please open an issue in the main project repository.