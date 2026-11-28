FROM python:3.11-slim

WORKDIR /app

# Cài đặt curl để healthcheck
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Torch CUDA từ PyPI mặc định (build Linux đã bundle CUDA 12.x, tải qua CDN pypi.org
# nhanh hơn nhiều so với download.pytorch.org). GTX 1650 (sm_75) được hỗ trợ.
# Không mount GPU → torch tự fallback CPU (torch.cuda.is_available()=False),
# service vẫn chạy bình thường, chỉ image nặng hơn (~4GB).
RUN pip install --no-cache-dir torch

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

# Tạo thư mục data và cấp quyền
RUN mkdir -p data

EXPOSE 8000

HEALTHCHECK --interval=15s --timeout=5s --retries=3 \
  CMD curl -f http://localhost:8000/health || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

