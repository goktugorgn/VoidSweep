# VoidSweep

Start with [the project dashboard](obsidian/Dashboard.md), then read [Status](obsidian/Status.md) and [Decisions](obsidian/Decisions.md). The vault is plain Markdown and the repository is the handoff. The request that brought you here can supersede the recorded roadmap.

## Working in this repository

- Use native macOS APIs and Swift 6 concurrency. The app is in `Sources/VoidSweep/`; the scan engine and review rules are in `Sources/VoidSweepCore/`.
- Build with `swift build`, test with `swift test --disable-xctest`, and package the local app with `./scripts/build-app.sh`. See [Development](obsidian/Development.md) for the workspace sandbox and local test procedure.
- Keep filesystem I/O off the UI actor. Keep navigation selection separate from review marks, and preserve at least one unmarked copy per group.
- The approved first milestone discovers and previews exact byte matches, then prepares selections for review. The product notes record the proposed file-moving workflow and its pending approval and verification.
- Use synthetic or explicitly selected fixtures when validating the scanner. Treat mounted SMB and NFS paths as filesystem inputs and document which were actually verified.
- After a meaningful change, update [Status](obsidian/Status.md) with results, remaining work and the next concrete action. Record lasting decisions in [Decisions](obsidian/Decisions.md), and keep the dashboard aligned with both.
