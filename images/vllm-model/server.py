import os
import time
import uuid
from typing import Any

import torch
from fastapi import FastAPI
from fastapi.responses import Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest
from pydantic import BaseModel
from transformers import AutoModelForCausalLM, AutoTokenizer


MODEL_PATH = os.environ.get("MODEL_PATH", "/models/model")
SERVED_MODEL_NAME = os.environ.get("MODEL_SERVED_NAME", "local-model")
PORT = int(os.environ.get("PORT", "8000"))

REQUESTS = Counter("llm_requests_total", "Total OpenAI-compatible chat completion requests")
TOKENS = Counter("llm_generated_tokens_total", "Total generated tokens")
LATENCY = Histogram("llm_request_latency_seconds", "Chat completion request latency")
MODEL_LOADED = Gauge("llm_model_loaded", "Whether the model is loaded")

app = FastAPI(title="Air-gapped LLM server")

tokenizer = AutoTokenizer.from_pretrained(MODEL_PATH, local_files_only=True)
model = AutoModelForCausalLM.from_pretrained(
    MODEL_PATH,
    local_files_only=True,
    torch_dtype=torch.float32,
    low_cpu_mem_usage=True,
)
model.eval()
MODEL_LOADED.set(1)


class Message(BaseModel):
    role: str
    content: str


class ChatCompletionRequest(BaseModel):
    model: str | None = None
    messages: list[Message]
    max_tokens: int = 64
    temperature: float = 0.7


def render_prompt(messages: list[Message]) -> str:
    chat = [message.model_dump() for message in messages]
    if hasattr(tokenizer, "apply_chat_template") and tokenizer.chat_template:
        return tokenizer.apply_chat_template(chat, tokenize=False, add_generation_prompt=True)
    return "\n".join(f"{message.role}: {message.content}" for message in messages) + "\nassistant:"


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/v1/models")
def models() -> dict[str, Any]:
    return {
        "object": "list",
        "data": [{"id": SERVED_MODEL_NAME, "object": "model", "owned_by": "local"}],
    }


@app.get("/metrics")
def metrics() -> Response:
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.post("/v1/chat/completions")
def chat_completions(request: ChatCompletionRequest) -> dict[str, Any]:
    start = time.time()
    REQUESTS.inc()

    prompt = render_prompt(request.messages)
    inputs = tokenizer(prompt, return_tensors="pt")

    with torch.inference_mode():
        output_ids = model.generate(
            **inputs,
            max_new_tokens=request.max_tokens,
            do_sample=request.temperature > 0,
            temperature=max(request.temperature, 0.01),
            pad_token_id=tokenizer.eos_token_id,
        )

    generated_ids = output_ids[0][inputs["input_ids"].shape[-1] :]
    content = tokenizer.decode(generated_ids, skip_special_tokens=True).strip()
    TOKENS.inc(len(generated_ids))
    LATENCY.observe(time.time() - start)

    return {
        "id": f"chatcmpl-{uuid.uuid4().hex}",
        "object": "chat.completion",
        "created": int(time.time()),
        "model": request.model or SERVED_MODEL_NAME,
        "choices": [
            {
                "index": 0,
                "message": {"role": "assistant", "content": content},
                "finish_reason": "stop",
            }
        ],
        "usage": {
            "prompt_tokens": int(inputs["input_ids"].shape[-1]),
            "completion_tokens": len(generated_ids),
            "total_tokens": int(inputs["input_ids"].shape[-1]) + len(generated_ids),
        },
    }


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=PORT)
