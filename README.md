# Windows Server 2016 DISA STIG Image Hardening (Packer)

[![CI](https://github.com/hf-monteiro/packer-win-stigs/actions/workflows/ci.yml/badge.svg)](https://github.com/hf-monteiro/packer-win-stigs/actions/workflows/ci.yml)

Packer and Ansible pipeline for building a DISA STIG-compliant Windows Server 2016 AMI on AWS. Based on DISA STIG Version 2, Release 1 (November 2020). Applies CAT I, II and III controls with an Ansible role (based on MindPoint Group's) over WinRM.

## Architecture

```mermaid
flowchart LR
    SRC["Source\nWindows Server 2016 AMI\n(base_ami)"]

    subgraph Packer Build
        EC2["Temporary EC2\nInstance (Windows)"]
        UD["script.ps1 (user data)\nWinRM HTTP 5985 · ansible user\nConfigureRemotingForAnsible.ps1"]

        subgraph "Ansible provisioner (stig_playbook.yml)"
            PRE["prelim\nOS check + facts"]
            CAT1["CAT I\n(win2016stig_cat1_patch)"]
            CAT2["CAT II\n(win2016stig_cat2_patch)"]
            CAT3["CAT III\n(win2016stig_cat3_patch)"]
        end
    end

    AMI["Hardened AMI\nSTIG-compliant\nWindows Server 2016"]

    SRC --> EC2 --> UD --> PRE --> CAT1 --> CAT2 --> CAT3
    CAT3 --> AMI
```

How the build works:

1. **User data:** `packer/script.ps1` runs as EC2 user data. It configures a WinRM HTTP listener on 5985 with Basic auth and unencrypted traffic allowed (lab only), creates a local `ansible` admin with a random password, and downloads and runs Ansible's `ConfigureRemotingForAnsible.ps1`, which adds an HTTPS listener on 5986.
2. **Packer connection:** Packer connects as `Administrator` over WinRM HTTP.
3. **Hardening:** a single Ansible provisioner runs `ansible/stig_playbook.yml` over WinRM on port 5986, installing the collections in `ansible/requirements.yml` first. The playbook sets `ignore_errors: true`, so a control that fails to apply does not fail the build; check the Ansible output.

Known issue: `script.ps1` downloads `ConfigureRemotingForAnsible.ps1` from the `ansible/ansible` repository, where it no longer exists (it moved to `ansible/ansible-documentation`). The script stops on that error, so the 5986 listener is never created and the Ansible step cannot connect until the URL is updated.

## Repository Structure

```
├── packer/
│   ├── packer.pkr.hcl        # Packer version and required plugins (amazon, ansible)
│   ├── sources.pkr.hcl       # Source AMI definition (amazon-ebs, Windows, WinRM)
│   ├── builder.pkr.hcl       # Build block + Ansible provisioner
│   ├── variables.pkr.hcl     # Packer input variables
│   └── script.ps1            # User data: WinRM setup + ansible user
└── ansible/
    ├── stig_playbook.yml     # Playbook Packer runs (applies win-2k16-stig)
    ├── requirements.yml      # Collections: ansible.windows, community.windows
    ├── inventory             # Example WinRM inventory for runs outside Packer
    ├── group_vars/
    │   └── windows-server    # WinRM connection variables
    └── roles/
        └── win-2k16-stig/
            ├── site.yml        # Example playbook from the upstream role
            ├── tasks/
            │   ├── main.yml    # OS check, then prelim and CAT I/II/III by variable
            │   ├── prelim.yml  # Preliminary facts and checks
            │   ├── cat1.yml    # CAT I controls
            │   ├── cat2.yml    # CAT II controls
            │   └── cat3.yml    # CAT III controls
            ├── handlers/       # Reboot handler
            ├── meta/           # Role metadata and upstream authors
            └── defaults/
                └── main.yml    # Category and per-STIG-ID enable/disable flags
```

## STIG Severity Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `win2016stig_cat1_patch` | `yes` | Apply CAT I (critical) findings |
| `win2016stig_cat2_patch` | `yes` | Apply CAT II (significant) findings |
| `win2016stig_cat3_patch` | `yes` | Apply CAT III (low) findings |

Individual STIG controls can be toggled via `wn16_##_######` variables in `defaults/main.yml`.

## Packer Variables

All have placeholder defaults in `packer/variables.pkr.hcl`.

| Variable | Description |
|----------|-------------|
| `base_ami` | Windows Server 2016 source AMI ID |
| `ami_name` | AMI name prefix; a timestamp is appended |
| `subnet_id` | Subnet for the build instance (it gets a public IP) |
| `security_group_id` | Security group allowing WinRM (5985 and 5986) from the Packer host |
| `instance_type` | Build instance type (default `t3.micro`) |
| `builder_instance_name` | Name of the Packer build |
| `region` | AWS region (default `us-east-1`) |

## Prerequisites

- A Windows Server 2016 source AMI (the role asserts the OS and stops on anything else)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) configured with IAM credentials that can run Packer's `amazon-ebs` builder
- [Packer](https://developer.hashicorp.com/packer/install) 1.10 or later
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html) with `pywinrm` on the machine running Packer

## Usage

```shell
cd packer
packer init .
packer validate .
packer build .
```

To run the role against an existing Windows Server 2016 host, install the collections, fill in `ansible/inventory` (the password is a placeholder), and run the playbook:

```shell
ansible-galaxy collection install -r ansible/requirements.yml
ansible-playbook -i ansible/inventory ansible/stig_playbook.yml
```

## License

Released under the [MIT License](LICENSE). The `ansible/roles/win-2k16-stig` role is based on the Windows Server 2016 STIG role by MindPoint Group ([Ansible Lockdown](https://github.com/ansible-lockdown)), which is MIT licensed; its authors are credited in `meta/main.yml`.
