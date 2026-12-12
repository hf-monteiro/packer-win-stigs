locals { timestamp = regex_replace(timestamp(), "[- TZ:]", "") }

source "amazon-ebs" "vm" {
  region            = var.region
  subnet_id         = var.subnet_id
  security_group_id = var.security_group_id
  ami_name          = "${var.ami_name}-${local.timestamp}"
  source_ami_filter {
    filters = {
      name                = var.base_ami_name
      virtualization-type = "hvm"
    }
    owners      = ["amazon"]
    most_recent = true
  }
  instance_type               = var.instance_type
  force_deregister            = true
  communicator                = "winrm"
  winrm_insecure              = true
  winrm_use_ssl               = "false"
  associate_public_ip_address = true
  user_data_file              = "./script.ps1"
}