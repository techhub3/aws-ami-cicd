output "alb_dns_name" {
  value = aws_lb.frontend.dns_name
}

output "website_url" {
  value = var.domain_name != "" ? "http://${var.hostname}.${var.domain_name}" : "http://${aws_lb.frontend.dns_name}"
}
