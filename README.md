# Terraform AWS Deployment: Flask + Express

This repository contains three deployment approaches using AWS and Terraform:

- Part 1: Single EC2 instance running both Flask (port 5000) and Express (port 3000)
- Part 2: Separate EC2 instances for Flask and Express in a VPC
- Part 3: Dockerized Flask and Express on ECS Fargate behind an ALB with images in ECR

Follow the per-part instructions below. A separate bootstrap is recommended for Terraform remote state.

## Prerequisites
- AWS account and credentials configured (e.g., via `aws configure`)
- Terraform >= 1.4
- For Part 3 local image builds/pushes: Docker, AWS CLI logged in to ECR

## Remote State (recommended)
Create an S3 bucket and DynamoDB table manually or via a separate bootstrap, then configure `backend.tf` in each part (examples are commented in each `main.tf`). Example backend:

```
terraform {
  backend "s3" {
    bucket         = "YOUR_TF_STATE_BUCKET"
    key            = "terraform-assignment/part1/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "YOUR_TF_LOCK_TABLE"
    encrypt        = true
  }
}
```

## Part 1: Single EC2 (Flask + Express)
- Directory: `part1/`
- Deploy:
```
cd part1
terraform init
terraform apply -auto-approve
```
- Outputs:
  - `instance_public_ip`
- Test in browser:
  - Flask: `http://<PUBLIC_IP>:5000/`
  - Express: `http://<PUBLIC_IP>:3000/`

## Part 2: Separate EC2s
- Directory: `part2/`
- Deploy:
```
cd part2
terraform init
terraform apply -auto-approve
```
- Outputs:
  - `flask_public_ip`
  - `express_public_ip`

## Part 3: ECS + ECR + ALB (Docker)
- Directory: `part3/`
- Steps:
  1) Create ECR repos via Terraform
  2) Build and push images:
```
# Flask
cd part3/docker/flask
aws ecr get-login-password --region <REGION> | docker login --username AWS --password-stdin <ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com
IMAGE_URI=<ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com/flask-backend:latest
docker build -t $IMAGE_URI .
docker push $IMAGE_URI

# Express
cd ../express
IMAGE_URI=<ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com/express-frontend:latest
docker build -t $IMAGE_URI .
docker push $IMAGE_URI
```
  3) Update `part3/variables.tf` with the image URIs or pass via `-var`.
  4) Deploy ECS + ALB:
```
cd part3
terraform init
terraform apply -auto-approve
```
- Outputs:
  - `alb_dns_name`
  - Routes:
    - `/api` -> Flask service
    - `/` -> Express service

## Cleanup
Run `terraform destroy` in each part’s directory when done.
