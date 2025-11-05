terraform {
  required_version = ">= 1.4.0"
  required_providers { aws = { source = "hashicorp/aws" version = ">= 5.0" } }
  # backend "s3" {}
}
provider "aws" { region = var.region }

# VPC
resource "aws_vpc" "main" { cidr_block = var.vpc_cidr enable_dns_support = true enable_dns_hostnames = true tags = { Name = "part3-vpc" } }
resource "aws_internet_gateway" "igw" { vpc_id = aws_vpc.main.id }
resource "aws_route_table" "public" { vpc_id = aws_vpc.main.id route { cidr_block = "0.0.0.0/0" gateway_id = aws_internet_gateway.igw.id } }
resource "aws_subnet" "public" {
  for_each = { for idx, cidr in var.public_subnet_cidrs : idx => cidr }
  vpc_id = aws_vpc.main.id
  cidr_block = each.value
  map_public_ip_on_launch = true
  availability_zone = data.aws_availability_zones.az.names[tonumber(each.key)]
  tags = { Name = "part3-public-${each.key}" }
}
data "aws_availability_zones" "az" {}
resource "aws_route_table_association" "public" { for_each = aws_subnet.public subnet_id = each.value.id route_table_id = aws_route_table.public.id }

# ECR
resource "aws_ecr_repository" "flask" { name = "flask-backend" image_tag_mutability = "MUTABLE" image_scanning_configuration { scan_on_push = true } }
resource "aws_ecr_repository" "express" { name = "express-frontend" image_tag_mutability = "MUTABLE" image_scanning_configuration { scan_on_push = true } }

# IAM roles for ECS tasks
data "aws_iam_policy_document" "ecs_task_assume" { statement { actions = ["sts:AssumeRole"] principals { type = "Service" identifiers = ["ecs-tasks.amazonaws.com"] } } }
resource "aws_iam_role" "ecs_task_exec_role" { name = "ecsTaskExecutionRole-part3" assume_role_policy = data.aws_iam_policy_document.ecs_task_assume.json }
resource "aws_iam_role_policy_attachment" "ecs_task_exec_attach" { role = aws_iam_role.ecs_task_exec_role.name policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy" }
resource "aws_iam_role" "ecs_task_role" { name = "ecsTaskRole-part3" assume_role_policy = data.aws_iam_policy_document.ecs_task_assume.json }

# CloudWatch Logs
resource "aws_cloudwatch_log_group" "ecs" { name = "/ecs/part3" retention_in_days = 7 }

# ECS cluster
resource "aws_ecs_cluster" "this" { name = "part3-cluster" }

# ALB
resource "aws_lb" "app_alb" { name = "part3-alb" load_balancer_type = "application" security_groups = [aws_security_group.alb.id] subnets = [for s in aws_subnet.public : s.id] }
resource "aws_security_group" "alb" {
  name   = "part3-alb-sg"
  vpc_id = aws_vpc.main.id
  ingress { from_port = 80 to_port = 80 protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  egress  { from_port = 0 to_port = 0 protocol = "-1" cidr_blocks = ["0.0.0.0/0"] }
}

# Target groups
resource "aws_lb_target_group" "flask" { name = "tg-flask" port = var.app_port_flask protocol = "HTTP" vpc_id = aws_vpc.main.id target_type = "ip" health_check { path = "/" matcher = "200" } }
resource "aws_lb_target_group" "express" { name = "tg-express" port = var.app_port_express protocol = "HTTP" vpc_id = aws_vpc.main.id target_type = "ip" health_check { path = "/" matcher = "200" } }
resource "aws_lb_listener" "http" { load_balancer_arn = aws_lb.app_alb.arn port = 80 protocol = "HTTP" default_action { type = "fixed-response" fixed_response { content_type = "text/plain" message_body = "Not Found" status_code = "404" } } }
resource "aws_lb_listener_rule" "to_flask" { listener_arn = aws_lb_listener.http.arn priority = 10 action { type = "forward" target_group_arn = aws_lb_target_group.flask.arn } condition { path_pattern { values = ["/api*"] } } }
resource "aws_lb_listener_rule" "to_express" { listener_arn = aws_lb_listener.http.arn priority = 20 action { type = "forward" target_group_arn = aws_lb_target_group.express.arn } condition { path_pattern { values = ["/*"] } } }

# Security group for services
resource "aws_security_group" "svc" {
  name   = "part3-svc-sg"
  vpc_id = aws_vpc.main.id
  ingress { from_port = var.app_port_flask to_port = var.app_port_flask protocol = "tcp" security_groups = [aws_security_group.alb.id] }
  ingress { from_port = var.app_port_express to_port = var.app_port_express protocol = "tcp" security_groups = [aws_security_group.alb.id] }
  egress  { from_port = 0 to_port = 0 protocol = "-1" cidr_blocks = ["0.0.0.0/0"] }
}

# Task definitions
resource "aws_ecs_task_definition" "flask" {
  family                   = "flask-task"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_task_exec_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn
  container_definitions = jsonencode([
    {
      name      = "flask"
      image     = var.flask_image != "" ? var.flask_image : "nginx:alpine" # placeholder if not provided
      essential = true
      portMappings = [{ containerPort = var.app_port_flask, protocol = "tcp" }]
      logConfiguration = { logDriver = "awslogs", options = { awslogs-group = aws_cloudwatch_log_group.ecs.name, awslogs-region = var.region, awslogs-stream-prefix = "flask" } }
    }
  ])
}
resource "aws_ecs_task_definition" "express" {
  family                   = "express-task"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_task_exec_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn
  container_definitions = jsonencode([
    {
      name      = "express"
      image     = var.express_image != "" ? var.express_image : "nginx:alpine" # placeholder if not provided
      essential = true
      portMappings = [{ containerPort = var.app_port_express, protocol = "tcp" }]
      logConfiguration = { logDriver = "awslogs", options = { awslogs-group = aws_cloudwatch_log_group.ecs.name, awslogs-region = var.region, awslogs-stream-prefix = "express" } }
    }
  ])
}

# Services
resource "aws_ecs_service" "flask" {
  name            = "flask-svc"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.flask.arn
  desired_count   = 1
  launch_type     = "FARGATE"
  network_configuration {
    subnets         = [for s in aws_subnet.public : s.id]
    assign_public_ip = true
    security_groups = [aws_security_group.svc.id]
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.flask.arn
    container_name   = "flask"
    container_port   = var.app_port_flask
  }
  depends_on = [aws_lb_listener_rule.to_flask]
}
resource "aws_ecs_service" "express" {
  name            = "express-svc"
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.express.arn
  desired_count   = 1
  launch_type     = "FARGATE"
  network_configuration {
    subnets         = [for s in aws_subnet.public : s.id]
    assign_public_ip = true
    security_groups = [aws_security_group.svc.id]
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.express.arn
    container_name   = "express"
    container_port   = var.app_port_express
  }
  depends_on = [aws_lb_listener_rule.to_express]
}
