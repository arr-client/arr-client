# Certificates

How the app decides whether to trust an `https` server. Back to
[connecting your services](connections.md).

## The normal case

A certificate is accepted without questions if it is valid for the address: signed by an authority
that Android itself trusts, for the host name or IP address you entered, and in date. The server also
has to send any intermediate certificates.

**Certificate authorities that you installed in Android's settings are not used.** If you run your
own authority, import it in the app, as below.

A certificate that fails these checks is refused before anything is sent, so neither your key nor
your password reaches the server. You then have two choices.

## Accept one certificate

Suits a self-signed certificate. After a failed test, press **Review certificate**. The app shows the
certificate's SHA-256 fingerprint, whom it names, its dates, and what is wrong as far as it can
tell. Compare the fingerprint with the one on your server, for example:

```sh
openssl x509 -noout -fingerprint -sha256 -in certificate.crt
```

If it matches, confirm that, and press **Trust this certificate**.

- The acceptance applies to that one service, for the address you accepted it on.
- That exact certificate is then accepted whatever name and dates it has.
- It does not replace the normal checks: if the server later presents a different certificate that is
  valid for the address, it is used without asking.
- Any other different certificate is refused as **Certificate changed**, with the old and new
  fingerprints, until you accept it (**Review certificate** in the list of services opens the
  service, where you test it and review). Renewing a self-signed certificate does this. So does
  someone intercepting the connection: if you do not know why it changed, keep the accepted one and
  check the server.
- To stop trusting it, edit the service and choose **Stop trusting this certificate** under
  **Advanced**.

## Import your certificate authority

Suits a private authority: renewed certificates keep working without a new review. Under
**Advanced**, choose **Import certificate authority** (or **Import a certificate authority instead**
on the review screen), then choose a file or paste PEM text.

- Give the authority's certificate only, in PEM or DER form, up to 64 KiB. PEM may hold several.
- A file with a private key is refused, and so is a server certificate that another certificate
  signed.
- The authority is added for that service only. Android's own authorities still count.
- The server's certificate must still be for the address you entered, and in date.

## Certificates that cannot be used

For some certificates the connection fails before there is anything to review, and shows as **No
answer**: a certificate whose stated key usage forbids the key exchange, and key types or sizes that
the app's TLS library does not support, such as RSA 512, P-521 or Ed25519. Use another certificate
on the server.

## Export and import

An export of your setup holds accepted certificates and imported authorities. An import lists them in
its preview before anything changes. Accept them only from a file you know the origin of: a server
holding the matching key is then trusted as that service.

What has been checked on a device is listed under
[supported versions](supported-versions.md#what-has-been-checked).
