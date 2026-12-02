# ---------- Security group for the load balancer ----------
resource "aws_security_group" "alb" {

  name        = "${var.project_name}-${var.project_environment}-alb"
  description = "${var.project_name}-${var.project_environment}-alb"
  vpc_id      = var.default_vpc_id

  tags = {
    Name = "${var.project_name}-${var.project_environment}-alb"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_ipv4" {

  for_each = toset(var.frontend_ports)

  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = tonumber(each.key)
  to_port           = tonumber(each.key)
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "alb_ipv6" {

  for_each = toset(var.frontend_ports)

  security_group_id = aws_security_group.alb.id
  cidr_ipv6         = "::/0"
  from_port         = tonumber(each.key)
  to_port           = tonumber(each.key)
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_all" {

  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------- Security group for the web servers ----------
resource "aws_security_group" "frontend" {

  name        = "${var.project_name}-${var.project_environment}-frontend"
  description = "${var.project_name}-${var.project_environment}-frontend"
  vpc_id      = var.default_vpc_id

  tags = {
    Name = "${var.project_name}-${var.project_environment}-frontend"
  }
}

# Web servers accept HTTP only from the load balancer
resource "aws_vpc_security_group_ingress_rule" "frontend_http" {

  security_group_id            = aws_security_group.frontend.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 80
  to_port                      = 80
  ip_protocol                  = "tcp"
}

# SSH only from your own IP, and only when a key pair is given
resource "aws_vpc_security_group_ingress_rule" "frontend_ssh" {

  count = var.key_name != "" ? 1 : 0

  security_group_id = aws_security_group.frontend.id
  cidr_ipv4         = var.ssh_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "frontend_all" {

  security_group_id = aws_security_group.frontend.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------- Launch Template: how each server is built ----------
resource "aws_launch_template" "frontend" {

  name_prefix            = "${var.project_name}-${var.project_environment}-"
  image_id               = data.aws_ami.application_ami.id
  instance_type          = var.ec2_type
  key_name               = var.key_name != "" ? var.key_name : null
  vpc_security_group_ids = [aws_security_group.frontend.id]
  update_default_version = true

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_type = "gp3"
      encrypted   = true
    }
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name        = "${var.project_name}-${var.project_environment}-frontend"
      Project     = var.project_name
      Environment = var.project_environment
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ---------- Application Load Balancer ----------
resource "aws_lb" "frontend" {

  name               = "${var.project_name}-${var.project_environment}"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = data.aws_subnets.default.ids
}

resource "aws_lb_target_group" "frontend" {

  name                 = "${var.project_name}-${var.project_environment}"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = var.default_vpc_id
  deregistration_delay = 30

  health_check {
    path                = "/"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "http" {

  load_balancer_arn = aws_lb.frontend.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}

# ---------- Auto Scaling Group ----------
resource "aws_autoscaling_group" "frontend" {

  name                      = "${var.project_name}-${var.project_environment}"
  min_size                  = var.min_size
  max_size                  = var.max_size
  desired_capacity          = var.desired_capacity
  vpc_zone_identifier       = data.aws_subnets.default.ids
  target_group_arns         = [aws_lb_target_group.frontend.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.frontend.id
    version = aws_launch_template.frontend.latest_version
  }

  # A new AMI creates a new template version, which triggers a rolling replacement
  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.project_environment}-frontend"
    propagate_at_launch = true
  }

  # The scaling policy changes the count at run time, so Terraform should not reset it
  lifecycle {
    ignore_changes = [desired_capacity]
  }
}

# Add instances when average CPU stays above 50 percent, remove them when it drops
resource "aws_autoscaling_policy" "cpu" {

  name                   = "${var.project_name}-${var.project_environment}-cpu"
  autoscaling_group_name = aws_autoscaling_group.frontend.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 50
  }
}

# ---------- Optional DNS record pointing at the load balancer ----------
resource "aws_route53_record" "frontend" {

  count   = var.domain_name != "" ? 1 : 0
  zone_id = data.aws_route53_zone.public_domain[0].id
  name    = "${var.hostname}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = aws_lb.frontend.dns_name
    zone_id                = aws_lb.frontend.zone_id
    evaluate_target_health = true
  }
}
