provider "aws" {
  region = "us-east-1"
}

# ============================================================
# VARIABLES
# ============================================================

variable "ami_id" {
  description = "AMI ID passed from Jenkins"
}

variable "key_name" {
  default = "poc1-key"
}

variable "subnets" {
  default = [
    "subnet-033d1d19170c748de",
    "subnet-0dfc8b07d2350cfbb"
  ]
}

variable "security_group" {
  default = "sg-0f273efbd37dbdd56"
}

# ============================================================
# COMMON TAGS
# ============================================================

locals {
  common_tags = {
    Project     = "aswin-app"
    Environment = "poc"
    Owner       = "aswin"
    ManagedBy   = "terraform"
  }
}

# ============================================================
# LAUNCH TEMPLATE
# ============================================================

resource "aws_launch_template" "app" {

  name_prefix   = "aswin-template-final-"
  image_id      = var.ami_id
  instance_type = "t2.micro"
  key_name      = var.key_name

  vpc_security_group_ids = [var.security_group]

  user_data = base64encode(<<EOF
#!/bin/bash
yum update -y
yum install -y nginx
systemctl enable nginx
systemctl start nginx
EOF
  )

  update_default_version = true

  tag_specifications {
    resource_type = "instance"

    tags = merge(
      local.common_tags,
      {
        Name = "aswin-instance"
      }
    )
  }
}

# ============================================================
# AUTO SCALING GROUP
# ============================================================

resource "aws_autoscaling_group" "app" {

  name = "aswin-asg-final"

  desired_capacity = 2
  max_size         = 3
  min_size         = 1

  vpc_zone_identifier = var.subnets

  # Existing Target Group ARN
  target_group_arns = [
    "arn:aws:elasticloadbalancing:us-east-1:861276123789:targetgroup/aswin-tg-final/4abb5a57673d7f90"
  ]

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  health_check_type         = "ELB"
  health_check_grace_period = 120

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  tag {
    key                 = "Name"
    value               = "aswin-asg-instance"
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = "poc"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = "aswin-app"
    propagate_at_launch = true
  }
}
