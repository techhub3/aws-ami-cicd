data "aws_route53_zone" "public_domain" {

  count        = var.domain_name != "" ? 1 : 0
  name         = var.domain_name
  private_zone = false
}

data "aws_subnets" "default" {

  filter {
    name   = "vpc-id"
    values = [var.default_vpc_id]
  }
}

data "aws_ami" "application_ami" {

  most_recent = true

  owners = ["self"]

  filter {
    name   = "name"
    values = ["${var.project_name}-${var.project_environment}-*"]
  }

  filter {
    name   = "tag:Project"
    values = [var.project_name]
  }

  filter {
    name   = "tag:Environment"
    values = [var.project_environment]
  }
}
