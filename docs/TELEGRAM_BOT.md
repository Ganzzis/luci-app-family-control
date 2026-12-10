# Telegram bot design for v0.4.0

This document specifies an optional OpenWrt component. The v0.2.1 APKs contain no bot code, credentials or runtime dependency for Telegram.

## Components and trust boundary

A separate package runs an opt-in service under procd on the router. Its worker uses the Telegram Bot API over outbound HTTPS long polling. It can operate behind CGNAT and needs no inbound ports, public IP, VPS or companion service. Long-poll timeouts and retry backoff limit traffic and resource use. The main LuCI app and local enforcement continue to work if the service is disabled, uninstalled or disconnected.

A local authorization boundary grants the worker these Family Control backend operations. An implementation must demonstrate that the worker's service identity cannot reach broad root, ubus, UCI, network or filesystem operations. If the standard RPC integration cannot supply that isolation on the target, use a small local broker with a restricted socket, peer credential checks and a fixed operation schema.

| Operation | Worker access |
| --- | --- |
| Read managed devices | Get display aliases, an opaque device reference and current block state. |
| Restore access | Restore one enrolled device by validated reference. |
| Block internet | Request a validated preset, custom duration or indefinite block for an enrolled device. |
| Clear restrictions | Call the existing emergency unblock-all backend operation after confirmation. |
| Manage adapters, firewall or accounts | Reserved for the local administrator. |

The broker resolves each opaque reference against the current enrollment and calls the existing backend. Inputs are typed data. No user text or callback becomes a shell command, executable path, nftables fragment or UCI expression. Keep the existing backend as the only authority for timers, firewall transactions and authorization of privileged mutations. Read the resulting state after every action and report recovery or blocking only when the backend confirms it.

## Local setup and account binding

A future **Services → Family Control → Telegram** page requires a privileged LuCI session and normal LuCI request protections. The page configures the opt-in component and shows enabled state, connection status, pairing progress, authorized user IDs and notification settings. The token input is write-only. Token replacement invalidates pending buttons and pairing state. It preserves enrollments and local recovery.

1. The administrator enters a BotFather token locally and enables pairing. The worker verifies the bot identity over TLS. Remote actions remain locked during setup.
2. LuCI generates a single-use cryptographically random pairing code with a short deadline and displays it only to the local administrator. Store its digest and expiration in memory. Apply attempt limits, allow cancellation and clear the record on restart.
3. The administrator sends the code to the bot in a private one-to-one conversation. The worker records the Telegram `from.id` and private `chat.id` as a pending candidate and displays a separate confirmation code in that conversation.
4. The local administrator confirms the candidate by matching the confirmation code on the LuCI page. Commit the verified IDs to the allowlist. Successful submission of the pairing code alone never grants access.
5. The local administrator can revoke a pairing, revoke all users or stop the service. Invalidate callbacks for revoked identities before acknowledging revocation. Local emergency recovery stays available while the worker is disabled.

Use canonical decimal Telegram IDs with lossless parsing. Authorize the sender's numeric ID and configured private chat on every message, callback and read request. For callbacks check both `callback_query.from.id` and the originating private message; reject inline-mode callbacks and any update with missing or ambiguous identity. Usernames, group membership and possession of a button do not confer permission. During pairing the only unauthenticated operation is submission of the limited pairing code. Reject unpaired and unsupported events before rendering device information or touching the backend.

## Commands, buttons and notifications

Use English and Russian. A paired user selects the language using buttons. Display the devices by their saved aliases, current restriction and approximate time remaining for a temporary restriction. Offer buttons for restore and block, with the same validated choices as LuCI. Free text is accepted only in the specifically prompted custom-duration step. An explicit confirmation stage covers Unblock all. All actions use opaque, short-lived callback IDs bound to the user, chat, bot credential generation, intended action and current device or policy revision. Consume a mutation callback once. Offer a fresh state view if a user tries an old button or the policy has changed in LuCI.

Notify paired users about expiration of active timers when they opted in. Observe the shared backend state through a bounded refresh or a future read-only status event, then send a notification only if the timer's original deadline passed and access is available under the current Family Control policy. Suppress stale events after a user cancels or replaces that timer. Outbound delivery can be delayed by provider connectivity. Keep deferred notifications bounded and drop expired items. Never send MAC/IP addresses, router logs, tokens, credentials or discovery data. Telegram receives the display aliases and selected action/state in conversations the administrator enabled. Explain that exposure in LuCI first and offer opt-out.

## Transport, secrets and replay handling

- Use the router's trusted CA bundle and TLS hostname validation for `api.telegram.org`. Disable redirects for authenticated requests. Retry after network or certificate errors with backoff and jitter, and wait for correct router time when TLS requires it. Never weaken the verification policy. Respect Telegram's `retry_after` response.
- Store the token in a dedicated local file with mode `0600` and a restricted parent directory. Limit access to the worker identity and local root. Load it directly into the HTTPS client without a shell or command-line argument. Exclude the file from ordinary diagnostic exports, sysupgrade backups and repository artifacts. Redact URLs because the Bot API path embeds the token. Never print tokens in logs, shell history, UI, errors, traces or GitHub.
- Use one consumer per credential generation, with a bounded long-poll batch and a deadline. At initial activation discard updates predating local confirmation. Set the poll offset only as Telegram permits after processing. Account for Telegram's update ID gap behavior after long inactivity and reject commands or callbacks past their deadline.
- Persist a bounded idempotency record for mutations before dispatch using a key tied to the credential generation, update identity and callback. Mark it complete after reading the result and acknowledge only then. On restart after a durable claim with an unknown outcome, read current state and ask for fresh confirmation. Never reissue a timed block from an ambiguous claim, since that could extend an existing timer. A full, unavailable or unsafe replay store disables remote writes until it recovers. Use a storage design that bounds flash writes and still protects effects after reboot.
- Limit processing per authorized user and globally. Bound incoming JSON size, callback/message age, queued requests, failed pairing attempts, notifications and retry periods. Serialize state mutations through the same backend lock used by LuCI. A flood, a Telegram outage or a busy worker must leave existing blocking and local recovery operational.

[Telegram Bot API, including updates and callbacks](https://core.telegram.org/bots/api) · [OpenWrt procd service documentation](https://openwrt.org/docs/guide-developer/procd-init-scripts)

## Acceptance before enabling the component

- Verify install, disabled-by-default setup, token rotation, revoke, upgrade, removal and local emergency recovery on a supported OpenWrt test target. Confirm no listening sockets or inbound firewall changes.
- Test unrelated Telegram users, wrong/private and group chat IDs, malformed IDs, replayed and expired callbacks, forged pairing attempts, invalid TLS and ambiguous post-crash mutations. Validate that failed authorization never invokes the backend.
- Exercise all duration choices, locale switching, status, timer replacement, delayed notifications, dispatcher retries, restart and concurrent LuCI actions. Check deployed CPU, memory, flash-write and request rates with normal traffic and an event flood.
- Confirm the worker cannot issue arbitrary shell or ubus commands, escape the broker, or read files outside its scope. Inspect process arguments, diagnostics, backups and logs for any token or device identity leakage. Use an isolated bot account and synthetic fixtures for verification.
