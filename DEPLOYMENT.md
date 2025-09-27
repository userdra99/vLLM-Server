# vLLM Production Deployment Guide

## Deployment Options

### 1. Single Server Deployment

For small to medium workloads on a single GPU server:

```bash
cd vllm-standalone
cp .env.example .env
# Edit .env with production settings
vim .env

# Start with systemd service (recommended)
sudo cp vllm.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable vllm
sudo systemctl start vllm
```

### 2. Multi-GPU Server Deployment

For large models requiring multiple GPUs:

```bash
# In .env
TENSOR_PARALLEL_SIZE=4
CUDA_VISIBLE_DEVICES=0,1,2,3
MAX_MODEL_LEN=32768
MODEL=meta-llama/Llama-3.1-70B-Instruct
```

### 3. Kubernetes Deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: vllm-server
spec:
  replicas: 1
  selector:
    matchLabels:
      app: vllm
  template:
    metadata:
      labels:
        app: vllm
    spec:
      containers:
      - name: vllm
        image: vllm/vllm-openai:v0.10.0
        ports:
        - containerPort: 8000
        env:
        - name: MODEL
          value: "meta-llama/Llama-3.1-8B-Instruct"
        - name: GPU_MEMORY_UTILIZATION
          value: "0.9"
        resources:
          limits:
            nvidia.com/gpu: 1
---
apiVersion: v1
kind: Service
metadata:
  name: vllm-service
spec:
  selector:
    app: vllm
  ports:
  - port: 8000
    targetPort: 8000
  type: LoadBalancer
```

### 4. Docker Swarm Deployment

```bash
# Initialize swarm
docker swarm init

# Deploy stack
docker stack deploy -c docker-compose.yml vllm-stack

# Scale service
docker service scale vllm-stack_vllm-api=3
```

## Production Configurations

### High Availability Setup

```yaml
# docker-compose.ha.yml
version: '3.8'

services:
  vllm-1:
    extends:
      file: docker-compose.yml
      service: vllm-api
    container_name: vllm-1
    environment:
      - CUDA_VISIBLE_DEVICES=0

  vllm-2:
    extends:
      file: docker-compose.yml
      service: vllm-api
    container_name: vllm-2
    environment:
      - CUDA_VISIBLE_DEVICES=1
    
  haproxy:
    image: haproxy:alpine
    ports:
      - "8000:8000"
    volumes:
      - ./haproxy.cfg:/usr/local/etc/haproxy/haproxy.cfg
    depends_on:
      - vllm-1
      - vllm-2
```

### SSL/TLS Configuration

```nginx
# nginx-ssl.conf
server {
    listen 443 ssl http2;
    server_name api.yourdomain.com;
    
    ssl_certificate /etc/ssl/certs/cert.pem;
    ssl_certificate_key /etc/ssl/private/key.pem;
    
    location / {
        proxy_pass http://vllm-api:8000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

## Monitoring & Observability

### Prometheus Integration

```yaml
# prometheus.yml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'vllm'
    static_configs:
      - targets: ['vllm-api:9090']
    metrics_path: '/metrics'
```

### Grafana Dashboard

Import dashboard JSON from `monitoring/grafana-dashboard.json` for:
- Request rate
- Token generation rate
- GPU utilization
- Memory usage
- Queue depth
- Latency percentiles

### Logging with ELK Stack

```yaml
# docker-compose.logging.yml
services:
  elasticsearch:
    image: elasticsearch:7.17.0
    environment:
      - discovery.type=single-node
    ports:
      - "9200:9200"
  
  logstash:
    image: logstash:7.17.0
    volumes:
      - ./logstash.conf:/usr/share/logstash/pipeline/logstash.conf
    
  kibana:
    image: kibana:7.17.0
    ports:
      - "5601:5601"
```

## Performance Optimization

### 1. Model Quantization

For reduced memory and faster inference:

```bash
# AWQ Quantization (4-bit)
MODEL=TheBloke/Llama-2-7B-AWQ
QUANTIZATION=awq

# GPTQ Quantization (4-bit)
MODEL=TheBloke/Llama-2-7B-GPTQ
QUANTIZATION=gptq
```

### 2. Batch Processing

```bash
# Optimize for throughput
MAX_NUM_SEQS=256
MAX_NUM_BATCHED_TOKENS=8192
ENABLE_CHUNKED_PREFILL=true
```

### 3. Caching Strategy

```bash
# Enable prefix caching for repeated prompts
ENABLE_PREFIX_CACHING=true
GPU_MEMORY_UTILIZATION=0.95
```

### 4. Connection Pooling

```python
# Client-side connection pooling
from concurrent.futures import ThreadPoolExecutor
import requests

class VLLMPool:
    def __init__(self, base_url, pool_size=10):
        self.base_url = base_url
        self.session = requests.Session()
        self.session.mount('http://', requests.adapters.HTTPAdapter(
            pool_connections=pool_size,
            pool_maxsize=pool_size
        ))
```

## Security Best Practices

### 1. API Authentication

```python
# Add authentication middleware
from flask import Flask, request, jsonify
import jwt

app = Flask(__name__)

@app.before_request
def verify_token():
    token = request.headers.get('Authorization')
    if not token or not verify_jwt(token):
        return jsonify({'error': 'Unauthorized'}), 401
```

### 2. Rate Limiting

```nginx
# nginx rate limiting
http {
    limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;
    
    server {
        location / {
            limit_req zone=api burst=20 nodelay;
            proxy_pass http://vllm-api:8000;
        }
    }
}
```

### 3. Network Isolation

```yaml
# docker-compose with network isolation
networks:
  frontend:
    driver: bridge
  backend:
    driver: bridge
    internal: true
    
services:
  vllm-api:
    networks:
      - backend
  
  api-gateway:
    networks:
      - frontend
      - backend
```

### 4. Secrets Management

```bash
# Use Docker secrets
echo "your-token" | docker secret create hf_token -

# In docker-compose.yml
services:
  vllm-api:
    secrets:
      - hf_token
    environment:
      - HUGGING_FACE_HUB_TOKEN_FILE=/run/secrets/hf_token
```

## Backup & Recovery

### Model Cache Backup

```bash
#!/bin/bash
# backup-models.sh
BACKUP_DIR="/backup/models/$(date +%Y%m%d)"
mkdir -p "$BACKUP_DIR"
rsync -av ~/.cache/huggingface/ "$BACKUP_DIR/"
```

### Configuration Backup

```bash
# Backup all configurations
tar czf vllm-config-$(date +%Y%m%d).tar.gz \
  .env \
  docker-compose.yml \
  nginx-lb.conf
```

## Troubleshooting Production Issues

### Memory Leaks

```bash
# Monitor memory usage
docker stats vllm-api

# Set memory limits
docker update --memory="32g" --memory-swap="32g" vllm-api
```

### GPU Errors

```bash
# Reset GPU
nvidia-smi --gpu-reset

# Check GPU health
nvidia-smi -q | grep -E "GPU|Memory|Temperature"
```

### Performance Degradation

```bash
# Profile inference
python -m cProfile -o profile.out test_performance.py

# Analyze with snakeviz
pip install snakeviz
snakeviz profile.out
```

## Scaling Guidelines

### Vertical Scaling

| Model Size | GPUs | Memory | Config |
|------------|------|--------|--------|
| 7B | 1x RTX 3090 | 24GB | Default |
| 13B | 1x A100 40GB | 40GB | TP=1 |
| 30B | 2x A100 40GB | 80GB | TP=2 |
| 70B | 4x A100 80GB | 320GB | TP=4 |

### Horizontal Scaling

```bash
# Auto-scaling with Docker Swarm
docker service update \
  --replicas-max-per-node 2 \
  --replicas 4 \
  vllm-stack_vllm-api
```

## Maintenance

### Rolling Updates

```bash
# Update without downtime
docker service update \
  --image vllm/vllm-openai:v0.11.0 \
  --update-parallelism 1 \
  --update-delay 30s \
  vllm-stack_vllm-api
```

### Health Monitoring

```bash
#!/bin/bash
# health-check.sh
while true; do
  if ! curl -f http://localhost:8000/health; then
    systemctl restart vllm
    echo "vLLM restarted at $(date)" >> /var/log/vllm-restarts.log
  fi
  sleep 60
done
```

## Cost Optimization

### Spot Instances

```yaml
# AWS ECS with Spot
capacityProviders:
  - FARGATE_SPOT
  - FARGATE
    
defaultCapacityProviderStrategy:
  - base: 0
    weight: 1
    capacityProvider: FARGATE_SPOT
```

### Scheduled Scaling

```bash
# Scale down during off-hours
0 20 * * * docker service scale vllm-stack_vllm-api=1
0 8 * * * docker service scale vllm-stack_vllm-api=3
```

## Compliance & Governance

### Audit Logging

```python
# Log all API requests
import logging
from datetime import datetime

logging.basicConfig(
    filename='vllm-audit.log',
    format='%(asctime)s - %(message)s'
)

@app.before_request
def log_request():
    logging.info(f"Request: {request.method} {request.path} from {request.remote_addr}")
```

### Data Privacy

```bash
# Disable request logging in production
VLLM_LOGGING_LEVEL=ERROR
LOG_REQUESTS=false
```

## Disaster Recovery

### Automated Backups

```bash
# Cron job for daily backups
0 2 * * * /usr/local/bin/backup-vllm.sh
```

### Failover Configuration

```yaml
# HAProxy with health checks
backend vllm_servers
  option httpchk GET /health
  server primary vllm-1:8000 check
  server backup vllm-2:8000 backup check
```

This deployment guide provides comprehensive instructions for running vLLM in production environments with high availability, security, and performance optimization.