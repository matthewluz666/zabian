FROM python:3.11-slim

WORKDIR /app

# System deps
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Install cloud-optimized Python deps
COPY requirements_cloud.txt .
RUN pip install --no-cache-dir -r requirements_cloud.txt

# Copy backend source
COPY . .

# Data directories
RUN mkdir -p /data/memory /data/chroma /data/models

ENV ZABIAN_DATA_DIR=/data
ENV ZABIAN_MEMORY_DIR=/data/memory
ENV ZABIAN_CHROMA_DIR=/data/chroma

EXPOSE 8000

CMD ["uvicorn", "main_cloud:app", "--host", "0.0.0.0", "--port", "8000"]
