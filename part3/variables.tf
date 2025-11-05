variable "region" { type = string default = "ap-south-1" }
variable "vpc_cidr" { type = string default = "10.30.0.0/16" }
variable "public_subnet_cidrs" { type = list(string) default = ["10.30.1.0/24", "10.30.2.0/24"] }
variable "flask_image" { type = string description = "ECR image URI for Flask" default = "" }
variable "express_image" { type = string description = "ECR image URI for Express" default = "" }
variable "app_port_flask" { type = number default = 5000 }
variable "app_port_express" { type = number default = 3000 }
