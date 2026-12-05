FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1

RUN rm -f /etc/apt/apt.conf.d/docker-clean \
    && echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' > /etc/apt/apt.conf.d/keep-cache
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        libgl1 libglib2.0-0

WORKDIR /app
RUN useradd --create-home --uid 10001 appuser && chown appuser:appuser /app

COPY backend/services/ai-inference-service/requirements.txt .
RUN --mount=type=cache,target=/root/.cache/pip \
    pip install -r requirements.txt \
        "nvidia-cuda-runtime-cu12>=12.3.0" \
        "nvidia-cuda-nvrtc-cu12>=12.3.0" \
        nvidia-cublas-cu12==12.3.4.1 \
        nvidia-cudnn-cu12==9.1.0.70 \
        nvidia-cufft-cu12==11.2.1.3 \
        nvidia-curand-cu12==10.3.5.147 \
        nvidia-cusolver-cu12==11.6.1.9 \
        nvidia-cusparse-cu12==12.5.1.3 \
        nvidia-nvjitlink-cu12==12.9.86

ENV LD_LIBRARY_PATH=/usr/local/lib/python3.12/site-packages/nvidia/cuda_runtime/lib:/usr/local/lib/python3.12/site-packages/nvidia/cuda_nvrtc/lib:/usr/local/lib/python3.12/site-packages/nvidia/cublas/lib:/usr/local/lib/python3.12/site-packages/nvidia/cudnn/lib:/usr/local/lib/python3.12/site-packages/nvidia/cufft/lib:/usr/local/lib/python3.12/site-packages/nvidia/curand/lib:/usr/local/lib/python3.12/site-packages/nvidia/cusolver/lib:/usr/local/lib/python3.12/site-packages/nvidia/cusparse/lib:/usr/local/lib/python3.12/site-packages/nvidia/nvjitlink/lib

# Compile proto stubs từ Single Source of Truth contracts/proto
COPY --chown=appuser:appuser contracts/proto/ /app/proto/
COPY --chown=appuser:appuser backend/services/ai-inference-service/app/ /app/app/
RUN mkdir -p /app/app/grpc_gen \
    && python3 -m grpc_tools.protoc \
        -I/app/proto \
        --python_out=/app/app/grpc_gen \
        --grpc_python_out=/app/app/grpc_gen \
        /app/proto/ekyc/v1/ekyc_inference.proto \
    && touch /app/app/grpc_gen/__init__.py /app/app/grpc_gen/ekyc/__init__.py /app/app/grpc_gen/ekyc/v1/__init__.py \
    && chown -R appuser:appuser /app/app/grpc_gen

# Models từ ekyc-ai-service hoặc mount qua volume khi chạy Docker Compose
COPY --chown=appuser:appuser backend/services/ekyc-ai-service/models/ /app/models/

USER appuser

EXPOSE 50051 8900
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8900", "--workers", "1"]
