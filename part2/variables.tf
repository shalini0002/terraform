variable "region" { type = string  default = "ap-south-1" }
variable "instance_type" { type = string default = "t3.micro" }
variable "vpc_cidr" { type = string default = "10.20.0.0/16" }
variable "public_subnet_cidrs" { type = list(string) default = ["10.20.1.0/24", "10.20.2.0/24"] }
