# Release signing and installer trust

The installer accepts only the project’s HTTPS GitHub Releases endpoints. It resolves GitHub’s latest stable release by default and supports an explicit package version and tag. v0.2.1 requires a manifest for OpenWrt 25.12 and the exact device target and APK architecture. An incompatible latest release is refused. Automatic selection among several platform-specific older releases is future work.

## Prepare a signed release

1. Confirm the exact approved source and its CI checks. Obtain its two APKs, `SHA256SUMS`, `install.sh` and `INSTALLER.sha256`. Compare the installer with the approved tagged source and check both sets of digests. Audit the candidate and Git metadata before making files public.
2. Keep the durable release signing key on a maintainer-controlled machine or approved signing system. Use usign. Distribute the corresponding public key and its fingerprint via an independent trusted channel. Keep the secret key out of repositories, artifacts, chats and logs. A key distributed only alongside the packages cannot establish trust on first use.
3. On the trusted signing machine, run the following against the approved APKs. Pass an absolute key path or one relative to the starting directory.

   ```sh
   scripts/sign-install-manifest.sh candidate 0.2.1-r1 mediatek/mt7622 aarch64_cortex-a53 family-control /secure/family-control.sec
   scripts/sign-install-manifest.sh baseline 0.2.0-r1 mediatek/mt7622 aarch64_cortex-a53 family-control-0.2.0-r1 /secure/family-control.sec
   ```

4. Embed the independently trusted public key with `scripts/bundle-installer-key.sh family-control.pub candidate`. This replaces the development bootstrap and emits the final `INSTALLER.sha256`. Authenticate that digest out of band so first use trusts the reviewed bootstrap and its embedded key. Verify both detached signatures against the independently trusted public key. Include the two v0.2.1 APKs, primary manifest and signature, both signed v0.2.0 recovery APKs and their versioned manifest/signature, the installer and its separate digest. Keep the main `SHA256SUMS` for the two v0.2.1 APKs. Sign a recovery pair from the preserved v0.2.0 CI checkpoint, not a reconstruction from an arbitrary installed router.
5. Include the full `LICENSE` with the release. Publish the exact bootstrap SHA-256 through a maintainer channel independent of the release page, or publish a detached `usign` signature for a checksum record that users verify with a previously trusted public key. Verify the downloadable bytes before advertising installation.

## Verify the v0.2.1 bootstrap independently

Obtain the exact `install.sh` SHA-256 and the full release public key from a maintainer channel you already trust and that uses separate credentials from GitHub Releases. The expected fingerprint is `ac6081f1e2a7f7ab`. Use it as a cross-check on the independently received key. A checksum or public key obtained only from the same release page as the installer does not establish trust.

From a private download directory on a trusted machine, verify the published installer against the independently received digest. Use the exact value received in place of `EXPECTED_SHA256`. Compare the displayed fingerprint with the one received from the maintainer.

```sh
printf '%s  install.sh\n' 'EXPECTED_SHA256' | sha256sum -c -
usign -F -p /path/to/trusted-release.pub
```

When both checks pass, copy the verified script and independently received key to the router over a trusted connection and run `sh ./install.sh install --version 0.2.1-r1 --key /path/to/trusted-release.pub`. The explicit key pins subsequent operations to the same trust anchor. Keep the full [MIT notice](../LICENSE) with any copies of the installer and packages.

For maintainers, [`BOOTSTRAP.sha256`](../release/v0.2.1/BOOTSTRAP.sha256) is the prepared record for the original installer, public key and full MIT license. It has no production signature yet. Compare the three entries with the verified v0.2.1 files, then sign the exact record on the signing machine with `usign -S -s /secure/family-control.sec -m BOOTSTRAP.sha256 -x BOOTSTRAP.sha256.sig`. Once the approved record and detached signature are available, users with an independently authenticated copy of the verifier and an already trusted copy of the key can run `sh scripts/verify-release-trust.sh DOWNLOAD_DIR /path/to/trusted-release.pub`. The verifier authenticates the record, compares the downloaded and trusted keys, checks all three files and confirms the installer embeds the trusted key.

## Router operations

After reviewing the downloaded installer file and verifying its independently supplied digest, call it with `install`. For the development bootstrap without an embedded key, use `install --key /path/to/trusted-release.pub`. Use `--version 0.2.1-r1` for an explicit version. The script requires the stock `wget`, `usign`, APK and SHA-256 tools. It is noninteractive and accepts `--lang ru` or `--lang en`. Subsequent `update` and `rollback` use the locally pinned public key. `status`, `uninstall` and `help` do not need a release signature to run.

The installer fetches and verifies both package files before changing the app. Dependencies are resolved from the router’s configured signed repositories. The separate offline APK operation allows local unsigned APK archives only after the release signature and both file digests pass. The local cache, lock and config backup are stored below `/etc/family-control-installer`. Removal retains dependencies and the backup. If a power cut leaves a lock, inspect the installed versions and config backup from local SSH and confirm no install process remains before removing the empty lock directory.

The release manifest and verification path are intended to be reused by the LuCI updater. Key rotation and revocation require an authenticated out-of-band key update. v0.2.1 does not implement a public update catalog, a trust-on-first-use bootstrap, OPKG or key rotation.
