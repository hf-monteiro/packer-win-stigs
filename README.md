# Windows Server 2022 DISA STIG Image Hardening (Packer)

[![CI](https://github.com/hf-monteiro/packer-win-stigs/actions/workflows/ci.yml/badge.svg)](https://github.com/hf-monteiro/packer-win-stigs/actions/workflows/ci.yml)

Packer and Ansible pipeline for building a DISA STIG-hardened Windows Server 2022 AMI on AWS. Applies CAT I, II and III controls over WinRM with Ansible Lockdown's `mindpointgroup.windows_2022_stig` role (2.10.0, based on DISA STIG V2R10).

## Architecture

```mermaid
flowchart LR
    SRC["Source\nAmazon Windows Server 2022 AMI\n(latest match of base_ami_name)"]

    subgraph Packer Build
        EC2["Temporary EC2\nInstance (Windows)"]
        UD["script.ps1 (user data)\nWinRM HTTP 5985 · ansible user\nConfigureRemotingForAnsible.ps1 → HTTPS 5986"]

        subgraph "Ansible provisioner (from the Packer host)"
            GAL["galaxy_file\nwindows_2022_stig 2.10.0\n+ collections"]
            STIG["CAT I · II · III\n(stig_cat1/2/3)"]
        end
        RB["windows-restart"]
    end

    AMI["Hardened AMI\nWindows Server 2022"]

    SRC --> EC2 --> UD --> GAL --> STIG --> RB --> AMI
```

How the build works:

1. **Source AMI:** Packer picks the most recent Amazon-owned AMI matching `base_ami_name` (default `Windows_Server-2022-English-Full-Base-*`).
2. **User data:** `packer/script.ps1` configures a WinRM HTTP listener on 5985 with Basic auth and unencrypted traffic allowed (build only), creates a local `ansible` admin with a random password, and runs Ansible's `ConfigureRemotingForAnsible.ps1`, which adds an HTTPS listener on 5986 with a self-signed certificate.
3. **Packer connection:** Packer connects as `Administrator` over WinRM HTTP.
4. **Hardening:** one Ansible provisioner installs the role and collections from `ansible/requirements.yml` and runs `ansible/stig_playbook.yml` over WinRM HTTPS on 5986.
5. **Restart:** the role defers reboots (`skip_reboot: true`), so Packer restarts the instance once before creating the AMI.

### Controls not applied during the build

`stig_playbook.yml` turns off three controls, because applying them would cut Packer off before it finishes:

| Control | Requirement |
|---------|-------------|
| `WN22-CC-000500` | WinRM service must not use Basic authentication |
| `WN22-CC-000510` | WinRM service must not allow unencrypted traffic |
| `WN22-SO-000030` | Built-in administrator account must be renamed |

Enforce them on instances launched from the AMI, for example through Group Policy or launch-time user data.

## Repository Structure

```
├── packer/
│   ├── packer.pkr.hcl        # Packer version and required plugins (amazon, ansible)
│   ├── sources.pkr.hcl       # Source AMI filter (amazon-ebs, Windows, WinRM)
│   ├── builder.pkr.hcl       # Build block: Ansible provisioner + restart
│   ├── variables.pkr.hcl     # Packer input variables
│   └── script.ps1            # User data: WinRM setup + ansible user
└── ansible/
    ├── stig_playbook.yml     # Playbook Packer runs (windows_2022_stig + build overrides)
    ├── requirements.yml      # Role mindpointgroup.windows_2022_stig + ansible.windows, community.windows
    ├── inventory             # Example WinRM inventory for runs outside Packer
    └── group_vars/
        └── windows-server    # WinRM connection variables
```

## STIG Category Variables

| Packer variable | Role variable | Default | Description |
|-----------------|---------------|---------|-------------|
| `stig_cat1` | `win22stig_cat1_controls` | `true` | Apply CAT I (critical) findings |
| `stig_cat2` | `win22stig_cat2_controls` | `true` | Apply CAT II (significant) findings |
| `stig_cat3` | `win22stig_cat3_controls` | `true` | Apply CAT III (low) findings |

Individual controls are toggled with `wn22_##_######` variables (see the role's `defaults/main/main.yml`); set them under `vars:` in `stig_playbook.yml`.

## Packer Variables

| Variable | Description |
|----------|-------------|
| `base_ami_name` | Name filter for the Amazon-owned source AMI (default Windows Server 2022 English Full Base) |
| `ami_name` | AMI name prefix; a timestamp is appended |
| `subnet_id` | Subnet for the build instance (it gets a public IP) |
| `security_group_id` | Security group allowing WinRM (5985 and 5986) from the Packer host |
| `instance_type` | Build instance type (default `t3.medium`) |
| `stig_cat1`, `stig_cat2`, `stig_cat3` | Which categories to apply (default all) |
| `builder_instance_name` | Name of the Packer build |
| `region` | AWS region (default `us-east-1`) |

## Prerequisites

- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) configured with IAM credentials that can run Packer's `amazon-ebs` builder
- [Packer](https://developer.hashicorp.com/packer/install) 1.10 or later
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html) (`ansible-core` 2.16.1 or later) with `pywinrm` on the machine running Packer

## Usage

```shell
cd packer
packer init .
packer validate .
packer build .
```

To run the role against an existing Windows Server 2022 host, install the requirements, fill in `ansible/inventory` (the password is a placeholder), and run the playbook:

```shell
cd ansible
ansible-galaxy role install -r requirements.yml
ansible-galaxy collection install -r requirements.yml
ansible-playbook -i inventory stig_playbook.yml
```

## License

Released under the [MIT License](LICENSE). The `mindpointgroup.windows_2022_stig` role is not stored in this repository; it is installed from Ansible Galaxy and is MIT licensed by MindPoint Group ([Ansible Lockdown](https://github.com/ansible-lockdown/Windows-2022-STIG)).
