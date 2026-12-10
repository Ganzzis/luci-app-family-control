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
5. Verify the downloadable bytes and script digest before advertising installation. Keep the installer command unpublished until the signed release and the bootstrap trust path have been verified.

## Router operations

After reviewing the downloaded installer file and verifying its independently supplied digest, call it with `install`. For the development bootstrap without an embedded key, use `install --key /path/to/trusted-release.pub`. Use `--version 0.2.1-r1` for an explicit version. The script requires the stock `wget`, `usign`, APK and SHA-256 tools. It is noninteractive and accepts `--lang ru` or `--lang en`. Subsequent `update` and `rollback` use the locally pinned public key. `status`, `uninstall` and `help` do not need a release signature to run.

The installer fetches and verifies both package files before changing the app. Dependencies are resolved from the router’s configured signed repositories. The separate offline APK operation allows local unsigned APK archives only after the release signature and both file digests pass. The local cache, lock and config backup are stored below `/etc/family-control-installer`. Removal retains dependencies and the backup. If a power cut leaves a lock, inspect the installed versions and config backup from local SSH and confirm no install process remains before removing the empty lock directory.

The release manifest and verification path are intended to be reused by the LuCI updater. Key rotation and revocation require an authenticated out-of-band key update. v0.2.1 does not implement a public update catalog, a trust-on-first-use bootstrap, OPKG or key rotation.
