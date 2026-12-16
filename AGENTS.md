# VoidSweep

Start with the [Obsidian dashboard](obsidian/Dashboard.md) and [current status](obsidian/Status.md). Read [Product](obsidian/Product.md) for current behavior, [Architecture](obsidian/Architecture.md) for the code and state boundaries, and [Decisions](obsidian/Decisions.md) for the reasons behind them. Use the [project memory](obsidian/MemoryBank.md) to trace behavior to source and tests. Check `git status --short --branch` and the latest commits before changing files. The user's current request can supersede the recorded roadmap.

## Working in this repository

- Use native macOS APIs and Swift 6 concurrency. SwiftUI and the application model live in `Sources/VoidSweep/`. Scanning, similarity, review marks, and recovery live in `Sources/VoidSweepCore/`.
- Run `swift test --disable-xctest --no-parallel` for the automated suite. Package a local release with `./scripts/build-app.sh -c release`. The app package is `dist/VoidSweep.app`. Use the exact managed-workspace commands in [Development](obsidian/Development.md) if compiler caches, testing macros, or release symbol generation cause problems.
- Keep filesystem I/O off the UI actor. Keep UI selection separate from review marks. Keep at least one unmarked copy per group. The 100% threshold is reserved for byte-level matches. Lower thresholds group stills separately from animated GIFs, animated WebP files and videos. Keep similar motion groups under manual review. Any threshold change clears review marks.
- Rediscover sources on every scan. Reuse only validated, completed analysis records. Version fingerprint keys when the algorithm or sampling changes. Keep the local SQLite index separate from undo journals and keep both out of Git.
- File moves start after explicit review and confirmation. Preserve the per-file undo journal and original-path collision handling. Keep NAS moves on the same share. Use synthetic or explicitly selected fixtures and distinguish simulated storage tests from real SMB/NFS checks.

## Updating the project memory

Update [Status](obsidian/Status.md) when the current release, open work, or handoff changes. Record what actually ran in [Validation](obsidian/Validation.md), including the release or commit, environment, and test scope. Record lasting choices in [Decisions](obsidian/Decisions.md). Update [Product](obsidian/Product.md), [Architecture](obsidian/Architecture.md), and [Development](obsidian/Development.md) when their documented behavior changes. Update the [source and test map](obsidian/MemoryBank.md) when responsibilities change. Keep the [Dashboard](obsidian/Dashboard.md) and [README](README.md) aligned with the project entry points.
