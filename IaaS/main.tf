terraform {
  backend "s3" {
    bucket         = "dev-tf-state-5975"   # MUST already exist
    key            = "dev/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    use_lockfile   = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# ---------------- VARIABLES ----------------
variable "environment" {
  type    = string
  default = "dev"
}

variable "project" {
  type    = string
  default = "tf-demo"
}

# ---------------- S3 BUCKET ----------------
resource "aws_s3_bucket" "stg_bucket" {
  bucket = "stg-bucket-tf-5975"

  tags = {
    Name        = "stg-bucket"
    Environment = var.environment
  }
}

# ---------------- VPC ----------------
resource "aws_vpc" "stg_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "${var.project}-vpc"
    Environment = var.environment
  }
}

# ---------------- INTERNET GATEWAY ----------------
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.stg_vpc.id

  tags = {
    Name        = "${var.project}-igw"
    Environment = var.environment
  }
}

# ---------------- PUBLIC SUBNET ----------------
resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.stg_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true

  tags = {
    Name        = "public-subnet"
    Environment = var.environment
  }
}

# ---------------- PRIVATE SUBNET ----------------
resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.stg_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"

  tags = {
    Name        = "private-subnet"
    Environment = var.environment
  }
}

# ---------------- ROUTE TABLE ----------------
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.stg_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name        = "public-rt"
    Environment = var.environment
  }
}

resource "aws_route_table_association" "public_rt_assoc" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

# ---------------- SECURITY GROUP ----------------
resource "aws_security_group" "ec2_sg" {
  name        = "ec2-sg"
  description = "Allow SSH"
  vpc_id      = aws_vpc.stg_vpc.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # change for production
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "ec2-sg"
    Environment = var.environment
  }
}

# ---------------- EC2 INSTANCE ----------------
resource "aws_instance" "test" {
  ami                         = "ami-0c02fb55956c7d316" # Amazon Linux 2 (us-east-1)
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_subnet.id
  vpc_security_group_ids      = [aws_security_group.ec2_sg.id]
  associate_public_ip_address = true

  tags = {
    Name        = "ec2-instance"
    Environment = var.environment
  }
}
