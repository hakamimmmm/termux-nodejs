# Cloud Mining Toolkit

A Bash utility for Linux/cloud host diagnostics and safe preparation of administration tools.

## What it does

- Detects Linux distribution, package manager, architecture, kernel and common virtualization/container hints.
- Identifies common cloud providers using short, read-only metadata probes.
- Reports CPU, memory, root filesystem and visible GPU information.
- Validates the configured Bitcoin mainnet Bech32/Bech32m receiving address checksum.
- Can install a curated set of diagnostic/development packages from the distribution's configured repositories.
- Can write a local diagnostic report.

## What it does not do

- It does **not** install or run a cryptocurrency miner.
- It does not scan public IP ranges or connect to third-party devices.
- It does not weaken SSH/firewall settings, create hidden persistence, or collect credentials.
- Mining on a cloud provider is only appropriate where the provider explicitly permits it. Google Cloud requires prior written approval for cryptocurrency mining. Check your provider's current terms before any mining activity.
- Bitcoin SHA-256 mining generally requires dedicated ASIC hardware; general-purpose cloud CPU/GPU instances are not competitive.

## Requirements

- Bash 4+ recommended.
- Linux.
- For package installation: root access or sudo, a supported package manager (APT, DNF, YUM, Zypper, Pacman or APK), and access to the configured OS repositories.
- Some hardware details require optional tools such as `lscpu`, `lspci` or `nvidia-smi`.

## Quick start

From the repository root:

```bash
git clone https://github.com/hakamimmmm/termux-nodejs.git
cd termux-nodejs/cloud-mining-toolkit
chmod +x cloud-mining-toolkit.sh
./cloud-mining-toolkit.sh --doctor
```

Install the toolkit's diagnostic packages (review package changes first):

```bash
sudo ./cloud-mining-toolkit.sh --install-tools
```

For a non-interactive package installation, explicitly pass `--yes`:

```bash
sudo ./cloud-mining-toolkit.sh --install-tools --yes
```

Save a report:

```bash
./cloud-mining-toolkit.sh --doctor --report ./cloud-report.txt
```

Check a command and optionally install its mapped package:

```bash
./cloud-mining-toolkit.sh --check-cmd jq
sudo ./cloud-mining-toolkit.sh --install-tools --check-cmd jq
```

Show the configured receiving address:

```bash
./cloud-mining-toolkit.sh --wallet
```

See all options:

```bash
./cloud-mining-toolkit.sh --help
```

## Configured receiving address

`bc1qdrks9zlmzx0vgf4qvwkw3xha62c46f66g6l44d`

The script validates the address encoding and checksum; this does not prove wallet ownership or guarantee that funds can be recovered. Confirm the address in your own wallet before sending funds.

## Notes

- The `--install-tools` option changes the host by installing packages. Run it only on a machine you administer.
- Package names and availability vary by distribution and repository configuration.
- The toolkit does not use third-party install scripts or download arbitrary executables.
- A diagnostic report may expose host configuration details. Keep it private before sharing.

## License

No license has been specified yet. All rights reserved by default; ask the repository owner before redistributing or modifying it outside the repository.
