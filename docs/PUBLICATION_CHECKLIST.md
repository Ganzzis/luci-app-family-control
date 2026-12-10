# Public repository preparation

The v0.2.1 working branch and its test builds are for private validation. Repository visibility, release publication and removal of historical data require separate approval.

## Audit record

At candidate checkpoint `63718dd`, a scan covered 136 reachable text blobs for common private-key, GitHub token, Telegram bot token and AWS key patterns. Those patterns had zero matches. The review also checked fixture address ranges and MACs. The 24 v0.2.1 prototype and LuCI screenshots use synthetic dashboard entries and passed checks for dimensions and absence of EXIF and embedded PNG text. The scan covers its listed formats and revision.

- The v0.2.0 sample dashboard uses synthetic device names, locally administered fixture MACs and IP ranges reserved for documentation. The v0.2.1 design and screenshots must use the same conventions. Inspect the final candidate source and each rendered screenshot [before public release](../CONTRIBUTING.md#publication-checklist).
- The repository was private at the start of this iteration. A preliminary check found non-GitHub-noreply author or committer email metadata in existing commits. File redaction does not remove that metadata from history. Review contributor consent and any required remediation before a visibility change. Keep addresses out of audit reports, issues and logs. Existing branches and the previous-version tags preserve the project history.
- Review all reachable remote branches, tags, PR commits, downloadable artifacts, issue text and attachments on the publication candidate. If personal data or a secret is found, record the type and scope privately. Revoke exposed credentials immediately through the provider. Obtain approval before rewriting shared history or changing visibility. History rewriting alone may leave copies in clones, forks or caches.
- Source code and original assets are under the project MIT license. Confirm the origin and license of each new asset before publication. OpenWrt packages remain independently licensed system dependencies. SDK, browsers and test runners are build/test tools that the APK does not contain. [License](../LICENSE) · [Packaging manifest](../Makefile)
- Verify the private vulnerability reporting channel and complete the physical hardware, upgrade, uninstall and rollback tests before advertising verified compatibility or publishing a beta. [Security policy](../SECURITY.md) · [Hardware checklist](TEST_PLAN.md)

A final candidate scan should cover locally stored and published content, including text, workflow logs, identifying screenshot pixels, EXIF/text metadata and Git author/committer fields. Existing fictional device IDs cannot prove the absence of private data in future commits.
