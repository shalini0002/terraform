terraform {
  required_version = ">= 1.4.0"
  required_providers { aws = { source = "hashicorp/aws" version = ">= 5.0" } }
  # backend "s3" {}
}
provider "aws" { region = var.region }

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = { Name = "part2-vpc" }
}
resource "aws_internet_gateway" "igw" { vpc_id = aws_vpc.main.id }
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route { cidr_block = "0.0.0.0/0" gateway_id = aws_internet_gateway.igw.id }
}
resource "aws_subnet" "public" {
  for_each = { for idx, cidr in var.public_subnet_cidrs : idx => cidr }
  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value
  map_public_ip_on_launch = true
  availability_zone       = data.aws_availability_zones.available.names[tonumber(each.key)]
  tags = { Name = "part2-public-${each.key}" }
}
data "aws_availability_zones" "available" {}
resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# AMI
data "aws_ami" "al2023" {
  owners      = ["137112412989"]
  most_recent = true
  filter { name = "name" values = ["al2023-ami-2023.*-x86_64"] }
}

# Security groups
resource "aws_security_group" "flask_sg" {
  name   = "part2-flask-sg"
  vpc_id = aws_vpc.main.id
  ingress { from_port = 22 to_port = 22 protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  ingress { from_port = 5000 to_port = 5000 protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  egress  { from_port = 0 to_port = 0 protocol = "-1" cidr_blocks = ["0.0.0.0/0"] }
}
resource "aws_security_group" "express_sg" {
  name   = "part2-express-sg"
  vpc_id = aws_vpc.main.id
  ingress { from_port = 22 to_port = 22 protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  ingress { from_port = 3000 to_port = 3000 protocol = "tcp" cidr_blocks = ["0.0.0.0/0"] }
  egress  { from_port = 0 to_port = 0 protocol = "-1" cidr_blocks = ["0.0.0.0/0"] }
}

# EC2 instances
resource "aws_instance" "flask" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = values(aws_subnet.public)[0].id
  vpc_security_group_ids      = [aws_security_group.flask_sg.id]
  associate_public_ip_address = true
  user_data                   = file("${path.module}/user_data_flask.sh")
  tags = { Name = "part2-flask" }
}
resource "aws_instance" "express" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = values(aws_subnet.public)[1].id
  vpc_security_group_ids      = [aws_security_group.express_sg.id]
  associate_public_ip_address = true
  user_data                   = file("${path.module}/user_data_express.sh")
  tags = { Name = "part2-express" }
}
