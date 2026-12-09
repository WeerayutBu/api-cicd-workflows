FROM python:3.12-slim

# FOCUS: CI passes the commit SHA here; the app reports it at /api/version.
ARG GIT_SHA=dev
ENV GIT_SHA=$GIT_SHA PYTHONUNBUFFERED=1

WORKDIR /app
# Runtime packages only; pytest and ruff stay out of the image.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app ./app

# FOCUS: never run as root.
USER 10001
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
