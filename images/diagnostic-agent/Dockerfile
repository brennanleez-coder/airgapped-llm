FROM python:3.11-slim

WORKDIR /app

COPY requirements.txt /app/requirements.txt
RUN python -m pip install --no-cache-dir -r /app/requirements.txt

COPY server.py /app/server.py

ENV PROMETHEUS_URL=http://prometheus-kube-prometheus-prometheus.monitoring.svc:9090
ENV LLM_BASE_URL=http://llm-dev-llm-inference.llm.svc:8000/v1
ENV LLM_MODEL=qwen2.5-0.5b-instruct
ENV PORT=8080

CMD ["python", "/app/server.py"]
