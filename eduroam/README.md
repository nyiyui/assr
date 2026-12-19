# GT Eduroam

## Setup

1. Follow [Connecting to Eduroam using GT's New Certificate-based Authentication](https://kiyuri.ca/2025/eduroam-cert.html) to make sure the device can connect.
2. On the target host, encrypt the P12 file and its passphrase with `systemd-creds`, using the hostname in the credential names:
```sh
systemd-creds encrypt --name=eduroam-client-cert-$(hostname) client-cert.p12 eduroam-client-cert-$(hostname).cred
printf '%s' '<the passphrase>' | systemd-creds encrypt --name=eduroam-private-key-password-$(hostname) - eduroam-private-key-password-$(hostname).cred
```
The hostname is in the credential name to ensure the client certs are used with the proper device.
3. Set `assr.eduroam.client-cert-cred` and `assr.eduroam.private-key-password-cred` to the two `.cred` files.
