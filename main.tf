provider "aws" {
  region = "us-east-1"
}

# 🔹 VARIABLES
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

variable "vpc_id" {
  default = "vpc-0af4d857c5b1651cf"
}

# 🔹 COMMON TAGS
locals {
  common_tags = {
    Project     = "aswin-app"
    Environment = "poc"
    Owner       = "aswin"
    ManagedBy   = "terraform"
  }
}

# 🔹 LOAD BALANCER (ALB)
resource "aws_lb" "app" {
  name               = "aswin-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.security_group]
  subnets            = var.subnets

  tags = merge(local.common_tags, {
    Name = "aswin-alb"
  })
}

# 🔹 TARGET GROUP
resource "aws_lb_target_group" "app" {
  name     = "aswin-tg-final"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = merge(local.common_tags, {
    Name = "aswin-target-group"
  })
}

# 🔹 LISTENER
resource "aws_lb_listener" "app" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }

  tags = merge(local.common_tags, {
    Name = "aswin-listener"
  })
}

# 🔹 LAUNCH TEMPLATE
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
systemctl start nginx
systemctl enable nginx
EOF
  )

  tag_specifications {
    resource_type = "instance"

    tags = merge(local.common_tags, {
      Name = "aswin-instance"
    })
  }

  update_default_version = true
}

# 🔹 AUTO SCALING GROUP
resource "aws_autoscaling_group" "app" {
  name = "aswin-asg-final"

  desired_capacity = 2
  max_size         = 3
  min_size         = 1

  vpc_zone_identifier = var.subnets

  target_group_arns = [aws_lb_target_group.app.arn]

  launch_template {
    id      = aws_launch_template.app.id
    version = "$Latest"
  }

  health_check_type         = "ELB"
  health_check_grace_period = 120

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
