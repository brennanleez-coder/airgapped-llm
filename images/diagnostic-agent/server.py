import os
import time
from typing import Any

import requests
import uvicorn
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel


PROMETHEUS_URL = os.environ["PROMETHEUS_URL"].rstrip("/")
LLM_BASE_URL = os.environ["LLM_BASE_URL"].rstrip("/")
LLM_MODEL = os.environ["LLM_MODEL"]
PORT = int(os.environ.get("PORT", "8080"))

QUERIES = {
    "request_count_5m": "sum(increase(llm_requests_total[5m]))",
    "p95_latency_seconds": "histogram_quantile(0.95, sum(rate(llm_request_latency_seconds_bucket[5m])) by (le))",
    "cpu_cores": 'sum(rate(container_cpu_usage_seconds_total{namespace="llm", container="vllm"}[5m]))',
    "memory_bytes": 'sum(container_memory_working_set_bytes{namespace="llm", container="vllm"})',
}

app = FastAPI(title="LLM Self-Diagnosis Agent")


class DiagnosisRequest(BaseModel):
    question: str = "Diagnose the LLM service health."


def prometheus_query(query: str) -> dict[str, Any]:
    response = requests.get(
        f"{PROMETHEUS_URL}/api/v1/query",
        params={"query": query},
        timeout=10,
    )
    response.raise_for_status()
    payload = response.json()
    if payload.get("status") != "success":
        raise RuntimeError(f"Prometheus query failed: {payload}")
    return payload["data"]


def compact_metric(data: dict[str, Any]) -> str:
    result = data.get("result", [])
    if not result:
        return "no data"
    values = []
    for item in result:
        metric = item.get("metric", {})
        value = item.get("value", [None, "unknown"])[1]
        labels = ",".join(f"{key}={val}" for key, val in sorted(metric.items()))
        values.append(f"{labels or 'value'} {value}")
    return "; ".join(values)


def ask_llm(question: str, metrics: dict[str, str]) -> str:
    metric_lines = "\n".join(f"- {name}: {value}" for name, value in metrics.items())
    prompt = (
        "You are an on-call Kubernetes/LLM inference operator. "
        "Use the Prometheus metrics below to diagnose service health. "
        "Answer in at most six concise bullet points. "
        "Call out likely issues, confidence, and the next concrete check.\n\n"
        f"Operator question: {question}\n\n"
        f"Metrics:\n{metric_lines}"
    )
    response = requests.post(
        f"{LLM_BASE_URL}/chat/completions",
        json={
            "model": LLM_MODEL,
            "messages": [{"role": "user", "content": prompt}],
            "max_tokens": 96,
            "temperature": 0.2,
        },
        timeout=180,
    )
    response.raise_for_status()
    return response.json()["choices"][0]["message"]["content"]


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/diagnose")
def diagnose(request: DiagnosisRequest) -> dict[str, Any]:
    started = time.time()
    try:
        metrics = {
            name: compact_metric(prometheus_query(query))
            for name, query in QUERIES.items()
        }
        diagnosis = ask_llm(request.question, metrics)
    except requests.RequestException as exc:
        raise HTTPException(status_code=502, detail=f"dependency request failed: {exc}") from exc
    return {
        "question": request.question,
        "metrics": metrics,
        "diagnosis": diagnosis,
        "elapsed_seconds": round(time.time() - started, 3),
    }


if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=PORT)
