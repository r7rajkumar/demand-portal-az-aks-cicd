FROM python:3.12-slim-bookworm AS builder

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --user -r requirements.txt

FROM python:3.12-slim-bookworm

# Patch OS packages (zlib, libxml2, etc.) before app layers — keeps Trivy clean
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

# Run as non-root — numeric UID required when Pod securityContext has runAsNonRoot: true
RUN groupadd -g 10001 appuser && useradd -u 10001 -g appuser -d /home/appuser -m appuser

WORKDIR /app
COPY --chown=10001:10001 --from=builder /root/.local /home/appuser/.local
COPY --chown=10001:10001 main.py .

ENV PATH=/home/appuser/.local/bin:$PATH
ENV PYTHONUNBUFFERED=1

USER 10001

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=3s CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health/live')" || exit 1

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
