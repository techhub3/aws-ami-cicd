variable "project_name" {
  type        = string
  description = "The name of the project for which resources are being created."
}

variable "project_environment" {
  type        = string
  description = "The environment for the project, such as development, staging, or production."
}

variable "ec2_type" {
  type        = string
  description = "The type of EC2 instance to be launched (e.g., t3.micro)."
}

variable "default_vpc_id" {
  type        = string
  description = "The ID of the default Virtual Private Cloud (VPC) in which resources will be provisioned."
}

variable "frontend_ports" {
  type        = list(string)
  description = "A list of ports to be opened on the load balancer for incoming traffic."
}

variable "domain_name" {
  type        = string
  default     = ""
  description = "Public domain in Route 53. Leave empty to skip the DNS record."
}

variable "hostname" {
  type        = string
  default     = ""
  description = "The hostname for the DNS record, used only when domain_name is set."
}

variable "key_name" {
  type        = string
  default     = ""
  description = "Name of an existing EC2 key pair for SSH. Leave empty for no SSH access."
}

variable "ssh_cidr" {
  type        = string
  default     = ""
  description = "Your public IP in CIDR form (for example 203.0.113.10/32) allowed to SSH. Used only when key_name is set."
}

variable "min_size" {
  type        = number
  description = "Minimum number of instances in the Auto Scaling Group."
}

variable "max_size" {
  type        = number
  description = "Maximum number of instances in the Auto Scaling Group."
}

variable "desired_capacity" {
  type        = number
  description = "Number of instances to start with."
}
