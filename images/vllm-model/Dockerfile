FROM python:3.11-slim

ARG MODEL_ID=Qwen/Qwen2.5-0.5B-Instruct
ARG MODEL_DIR=/models/model

WORKDIR /app

# CPU-only PyTorch first: unpinned `torch` on PyPI now pulls CUDA wheels on Linux (huge / fails in slim images).
COPY requirements.txt /app/requirements.txt
RUN python -m pip install --upgrade pip setuptools wheel \
  && python -m pip install --no-cache-dir \
    torch --index-url https://download.pytorch.org/whl/cpu \
  && python -m pip install --upgrade-strategy only-if-needed --no-cache-dir \
    -r /app/requirements.txt

COPY server.py /app/server.py

RUN python - <<PY
from huggingface_hub import snapshot_download

snapshot_download(
    repo_id="${MODEL_ID}",
    local_dir="${MODEL_DIR}",
    local_dir_use_symlinks=False,
)
PY

ENV HF_HUB_OFFLINE=1
ENV TRANSFORMERS_OFFLINE=1
ENV MODEL_PATH=/models/model
ENV MODEL_SERVED_NAME=local-model
ENV PORT=8000

CMD ["python", "/app/server.py"]
