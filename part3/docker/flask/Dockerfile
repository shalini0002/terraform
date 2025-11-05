FROM public.ecr.aws/lambda/python:3.11 AS base
# Use a simple Flask app in a non-lambda image for ECS; choose python:3.11-slim
FROM python:3.11-slim
WORKDIR /app
COPY app.py requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
EXPOSE 5000
CMD ["python","/app/app.py"]
