terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    key          = "apples-app.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-central-1"
}

variable "commit" {
  description = "Git commit to deploy"
  type        = string
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

data "aws_subnets" "default" {
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

resource "aws_security_group" "web" {
  name        = "apples-app"
  description = "Allow only the web page"

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# The network card and IP stay the same when the server is replaced
resource "aws_network_interface" "web" {
  subnet_id       = sort(data.aws_subnets.default.ids)[0]
  security_groups = [aws_security_group.web.id]
}

resource "aws_eip" "web" {
  domain            = "vpc"
  network_interface = aws_network_interface.web.id
}

resource "aws_instance" "web" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t3.small"
  user_data_replace_on_change = true
  depends_on                  = [aws_eip.web]

  user_data = <<-SCRIPT
    #!/bin/bash
    set -euxo pipefail
    export HOME=/root
    curl -fsSL https://get.docker.com | sh
    git clone https://github.com/randubnikov/apples-app.git /opt/apples-app
    cd /opt/apples-app
    git checkout ${var.commit}
    ./scripts/up.sh
  SCRIPT

  primary_network_interface {
    network_interface_id = aws_network_interface.web.id
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "apples-app"
  }
}

output "url" {
  value = "http://${aws_eip.web.public_ip}:8080"
}

output "instance_id" {
  value = aws_instance.web.id
}
