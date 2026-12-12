build {
  name = var.builder_instance_name
  source "source.amazon-ebs.vm" {
    winrm_username = "Administrator"
  }

  # Runs from the Packer host over WinRM HTTPS (5986, created by script.ps1).
  # galaxy_file installs the mindpointgroup.windows_2022_stig role and its
  # collections on the Packer host.
  provisioner "ansible" {
    user          = "Administrator"
    use_proxy     = false
    playbook_file = "../ansible/stig_playbook.yml"
    galaxy_file   = "../ansible/requirements.yml"
    extra_arguments = [
      "-e", "ansible_connection=winrm ansible_port=5986 ansible_winrm_server_cert_validation=ignore ansible_shell_type=powershell",
      "-e", "win22stig_cat1_controls=${var.stig_cat1} win22stig_cat2_controls=${var.stig_cat2} win22stig_cat3_controls=${var.stig_cat3}",
    ]
  }

  # The role defers reboots (skip_reboot: true); restart once so pending
  # settings apply before the AMI is created.
  provisioner "windows-restart" {}
}
