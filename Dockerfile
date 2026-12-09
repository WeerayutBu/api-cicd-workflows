FROM python:3.12-slim

ARG GIT_SHA=dev
ENV GIT_SHA=$GIT_SHA PYTHONUNBUFFERED=1

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY src ./src

# Run as a non-root user.
USER 10001
EXPOSE 8000
CMD ["uvicorn", "src.api.main:app", "--host", "0.0.0.0", "--port", "8000"]
