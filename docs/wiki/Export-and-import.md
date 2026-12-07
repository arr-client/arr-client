# Export and import

Keep a copy of your setup, or move it to another phone. Nothing of the app is in Android's cloud
backup or phone transfer. This is not in v0.1.0-beta.1.

## Export

**More**, **Settings**, **Export and import**, **Export setup**. The file holds your profiles,
service names and addresses, accepted certificates and certificate authorities, settings and
notification choices.

- With **Include sign-in details** (API keys, passwords, custom headers), the file is encrypted with
  a passphrase of at least 10 characters. It cannot be recovered.
- Without them the file is not encrypted: anyone who gets it can read your addresses, and could
  change it before you import it.

## Import

Choose the file (it ends in `.arrclient.json`), enter the passphrase if it is encrypted, and read the
preview. It lists the profiles and services added or replaced, settings that change, and any change
of certificate trust or of where sign-in details are sent. Nothing changes until you confirm.
Profiles and services the file does not name are kept.

If a service is on the local network, the app asks for local network access when you next open it.
If it was refused, a service reports that local network access is not allowed; open it, test it, and
allow access (see
[connections](https://github.com/arr-client/arr-client/blob/main/docs/user/connections.md#keeping-your-setup)).

Back to [Home](Home).
