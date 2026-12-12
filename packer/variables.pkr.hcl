variable "region" {
  type    = string
  default = "us-east-1" #default region 
}

variable "instance_type" {
  type    = string
  default = "t3.medium" #EC2 size
}

variable "ami_name" {
  type    = string
  default = "windows-2022-stig"
}

variable "base_ami_name" {
  type        = string
  description = "Name filter for the Amazon-owned source AMI; the most recent match is used"
  default     = "Windows_Server-2022-English-Full-Base-*"
}

variable "subnet_id" {
  type    = string
  default = "subnet-0000w00000" #subnet ID information (you can find that information on your AWS account)
}

variable "security_group_id" {
  type    = string
  default = "sg-0000w00000" #SG ID information (you can find that information on your AWS account)
}

variable "builder_instance_name" {
  type    = string
  default = "windows-server-2022-builder" #default ec2 builder name
}

variable "stig_cat1" {
  type        = bool
  description = "Apply CAT I (high severity) controls"
  default     = true
}

variable "stig_cat2" {
  type        = bool
  description = "Apply CAT II (medium severity) controls"
  default     = true
}

variable "stig_cat3" {
  type        = bool
  description = "Apply CAT III (low severity) controls"
  default     = true
}
