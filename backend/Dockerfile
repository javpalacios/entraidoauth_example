# =============================================================
# Dockerfile — Entra ID OAuth2 PoC Backend
# =============================================================
# Multi-purpose slim image for a lightweight FastAPI container.
# =============================================================

FROM python:3.11-alpine

# Prevent Python from writing .pyc files & enable unbuffered output
ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

WORKDIR /app

# Install dependencies first (layer caching optimisation)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application source
COPY . .

# Expose the API port
EXPOSE 1212

# Run the FastAPI app with uvicorn
# --host 0.0.0.0 makes it reachable from outside the container
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "1212"]
