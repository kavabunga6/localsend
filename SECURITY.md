# Security

This is an independent fork, not an official release of LocalSend. Use it on a trusted local network; do not expose its receiving port to the internet.

- Local file requests use HTTPS. A peer can be listed from local announcements, but an announcement or device name is not proof of identity.
- Automatic reception is intended for devices explicitly verified by comparing certificate fingerprints. Unknown requests need manual consent. Do not grant trust on the basis of an alias alone.
- The receiving listener is opened only for an active Receive window and is revoked when it closes. Old entries can remain in another device's local list briefly.
- The web-link listener is disabled here. Keep system network permissions narrow; do not disable the firewall, signature enforcement or sandboxing to get a transfer working.
- Downloaded files are not proof of trust, even if they came from the local network. Verify the publisher of any release; test builds are distinct from upstream-signed builds.

Report suspected vulnerabilities privately to this fork's maintainer (GitHub private vulnerability reporting, if enabled, or a normally used private channel). Do not include real file contents, keys, or network details in public issues. For an issue in unmodified upstream, use [LocalSend's upstream reporting policy](https://github.com/localsend/localsend/security/policy).
