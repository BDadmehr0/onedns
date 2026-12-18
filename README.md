# OneDNS

OneDNS is a small Bash DNS switcher for Linux. It keeps a backup of the original resolver configuration, preserves non-nameserver directives, and can restore the backup later.

## Features

- Interactive menu and command-line commands
- System-wide installation or live use without installation
- DNS providers including Google, Cloudflare, Quad9, OpenDNS, AdGuard, 403 Online, Electro, and Shecan
- Backup and restore of `/etc/resolv.conf`
- Installation through `install.sh` with `curl` or `wget`
- No package-manager-specific installation steps

## One-line installation

With `curl`:

```bash
curl -fsSL https://raw.githubusercontent.com/BDadmehr0/onedns/main/install.sh | bash
```

With `wget`:

```bash
wget -qO- https://raw.githubusercontent.com/BDadmehr0/onedns/main/install.sh | bash
```

The installer downloads `onedns.sh`, checks its Bash syntax, and installs it as `/usr/local/bin/onedns`. It uses `sudo` when the current user is not root. Bash and either `curl` or `wget` are required.

To install from a local checkout instead:

```bash
sudo bash install.sh ./onedns.sh
```

## Usage

Run the interactive menu:

```bash
sudo onedns
```

Or use a command directly:

```bash
onedns list
sudo onedns use google
sudo onedns reset
onedns current
sudo onedns restore
```

The interactive menu also provides installation and uninstallation options. Changing DNS or restoring the backup requires root privileges.

## DNS providers

| Name | Servers |
| --- | --- |
| Google (`google`) | `8.8.8.8`, `8.8.4.4` |
| Cloudflare (`cloudflare`) | `1.1.1.1`, `1.0.0.1` |
| Quad9 (`quad9`) | `9.9.9.9`, `149.112.112.112` |
| OpenDNS (`opendns`) | `208.67.222.222`, `208.67.220.220` |
| AdGuard (`adguard`) | `94.140.14.14`, `94.140.15.15` |
| 403 Online (`default`) | `10.202.10.202`, `10.202.10.102` |
| Electro (`electro`) | `78.157.42.101`, `78.157.42.100` |
| Shecan (`shecan`) | `178.22.122.100`, `185.51.200.2` |

DNS availability depends on the network and provider. The public resolver addresses were checked with A queries for `github.com`; the private `10.202.*` addresses from the original configuration require access to their local network. The original resolver file is saved as `/etc/resolv.conf.onedns.bak` the first time DNS is changed. Uninstallation removes the command but retains that backup so the original configuration can still be recovered.

## License

This project is licensed under the GNU General Public License v3.0. See [LICENSE](./LICENSE).

## Author

Made by [@BDadmehr0](https://github.com/BDadmehr0).
