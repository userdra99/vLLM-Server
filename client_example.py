#!/usr/bin/env python3
"""
vLLM API Client Example
Demonstrates how to connect and use the vLLM API server from any application.
"""

import os
import json
import requests
from typing import List, Dict, Any, Optional
from openai import OpenAI

# Configuration
VLLM_BASE_URL = os.getenv("VLLM_BASE_URL", "http://localhost:8000/v1")
VLLM_API_KEY = os.getenv("VLLM_API_KEY", "EMPTY")  # vLLM doesn't require API key by default


class VLLMClient:
    """Simple client for vLLM API server"""
    
    def __init__(self, base_url: str = VLLM_BASE_URL, api_key: str = VLLM_API_KEY):
        self.base_url = base_url.rstrip("/")
        self.api_key = api_key
        self.headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json"
        }
        
    def list_models(self) -> List[str]:
        """List available models"""
        response = requests.get(f"{self.base_url}/models", headers=self.headers)
        response.raise_for_status()
        data = response.json()
        return [model["id"] for model in data.get("data", [])]
    
    def chat_completion(
        self,
        messages: List[Dict[str, str]],
        model: Optional[str] = None,
        temperature: float = 0.7,
        max_tokens: int = 1000,
        stream: bool = False
    ) -> Dict[str, Any]:
        """Create a chat completion"""
        payload = {
            "messages": messages,
            "temperature": temperature,
            "max_tokens": max_tokens,
            "stream": stream
        }
        
        if model:
            payload["model"] = model
            
        response = requests.post(
            f"{self.base_url}/chat/completions",
            headers=self.headers,
            json=payload
        )
        response.raise_for_status()
        return response.json()
    
    def completion(
        self,
        prompt: str,
        model: Optional[str] = None,
        temperature: float = 0.7,
        max_tokens: int = 1000,
        stream: bool = False
    ) -> Dict[str, Any]:
        """Create a text completion"""
        payload = {
            "prompt": prompt,
            "temperature": temperature,
            "max_tokens": max_tokens,
            "stream": stream
        }
        
        if model:
            payload["model"] = model
            
        response = requests.post(
            f"{self.base_url}/completions",
            headers=self.headers,
            json=payload
        )
        response.raise_for_status()
        return response.json()


def example_with_openai_client():
    """Example using OpenAI Python client (recommended for production)"""
    print("=" * 50)
    print("Example using OpenAI Python Client")
    print("=" * 50)
    
    # Initialize OpenAI client pointing to vLLM server
    client = OpenAI(
        base_url=VLLM_BASE_URL,
        api_key=VLLM_API_KEY  # vLLM doesn't validate this, but it's required by the client
    )
    
    # List models
    models = client.models.list()
    print("\nAvailable models:")
    for model in models:
        print(f"  - {model.id}")
    
    # Chat completion example
    response = client.chat.completions.create(
        model=models.data[0].id if models.data else "meta-llama/Llama-3.1-8B-Instruct",
        messages=[
            {"role": "system", "content": "You are a helpful assistant."},
            {"role": "user", "content": "What is vLLM and why is it useful?"}
        ],
        temperature=0.7,
        max_tokens=500
    )
    
    print("\nChat Response:")
    print(response.choices[0].message.content)
    
    # Stream example
    print("\nStreaming Response:")
    stream = client.chat.completions.create(
        model=models.data[0].id if models.data else "meta-llama/Llama-3.1-8B-Instruct",
        messages=[
            {"role": "user", "content": "Count from 1 to 5 slowly."}
        ],
        stream=True
    )
    
    for chunk in stream:
        if chunk.choices[0].delta.content:
            print(chunk.choices[0].delta.content, end="", flush=True)
    print()


def example_with_custom_client():
    """Example using custom client"""
    print("=" * 50)
    print("Example using Custom Client")
    print("=" * 50)
    
    client = VLLMClient()
    
    # List models
    try:
        models = client.list_models()
        print("\nAvailable models:")
        for model in models:
            print(f"  - {model}")
    except Exception as e:
        print(f"Error listing models: {e}")
        return
    
    # Chat completion
    try:
        response = client.chat_completion(
            messages=[
                {"role": "system", "content": "You are a helpful assistant."},
                {"role": "user", "content": "Explain what Docker is in 2 sentences."}
            ],
            temperature=0.7,
            max_tokens=100
        )
        
        print("\nChat Response:")
        print(response["choices"][0]["message"]["content"])
    except Exception as e:
        print(f"Error in chat completion: {e}")
    
    # Text completion
    try:
        response = client.completion(
            prompt="The capital of France is",
            temperature=0.1,
            max_tokens=10
        )
        
        print("\nCompletion Response:")
        print(response["choices"][0]["text"])
    except Exception as e:
        print(f"Error in text completion: {e}")


def example_langchain_integration():
    """Example integration with LangChain"""
    print("=" * 50)
    print("Example LangChain Integration")
    print("=" * 50)
    
    try:
        from langchain_openai import ChatOpenAI
        from langchain.schema import HumanMessage, SystemMessage
        
        # Initialize LangChain with vLLM endpoint
        llm = ChatOpenAI(
            base_url=VLLM_BASE_URL,
            api_key=VLLM_API_KEY,
            model="meta-llama/Llama-3.1-8B-Instruct",
            temperature=0.7,
            max_tokens=500
        )
        
        messages = [
            SystemMessage(content="You are a helpful coding assistant."),
            HumanMessage(content="Write a Python function to calculate fibonacci numbers.")
        ]
        
        response = llm.invoke(messages)
        print("\nLangChain Response:")
        print(response.content)
        
    except ImportError:
        print("LangChain not installed. Install with: pip install langchain langchain-openai")


def example_llamaindex_integration():
    """Example integration with LlamaIndex"""
    print("=" * 50)
    print("Example LlamaIndex Integration")
    print("=" * 50)
    
    try:
        from llama_index.llms.openai import OpenAI as LlamaOpenAI
        from llama_index.core import Settings
        
        # Configure LlamaIndex to use vLLM
        Settings.llm = LlamaOpenAI(
            api_base=VLLM_BASE_URL,
            api_key=VLLM_API_KEY,
            model="meta-llama/Llama-3.1-8B-Instruct",
            temperature=0.7,
            max_tokens=500
        )
        
        # Use the LLM
        response = Settings.llm.complete("What are the benefits of using vLLM?")
        print("\nLlamaIndex Response:")
        print(response.text)
        
    except ImportError:
        print("LlamaIndex not installed. Install with: pip install llama-index")


if __name__ == "__main__":
    import sys
    
    print("vLLM API Client Examples")
    print("========================\n")
    
    # Check if server is running
    try:
        response = requests.get(f"{VLLM_BASE_URL}/models")
        response.raise_for_status()
    except Exception as e:
        print(f"Error: Cannot connect to vLLM server at {VLLM_BASE_URL}")
        print(f"Make sure the server is running: ./start.sh")
        sys.exit(1)
    
    # Run examples
    try:
        example_with_openai_client()
        print("\n")
        example_with_custom_client()
        print("\n")
        example_langchain_integration()
        print("\n")
        example_llamaindex_integration()
    except KeyboardInterrupt:
        print("\n\nExiting...")
    except Exception as e:
        print(f"\nError: {e}")