# Floorp + Firefox Nightly + Cookie Crash Safety Fix

A patched Firefox Nightly build optimized for use with [Floorp](https://floorp.app) profiles, featuring a critical cookie database crash safety fix.

## The Problem

Firefox (and Floorp, which is based on Firefox) uses SQLite with `PRAGMA synchronous = OFF` for cookie storage. This maximizes performance but causes **cookie data loss when the browser is killed with SIGKILL** (force quit, system crash, OOM killer).

The WAL (Write-Ahead Log) isn't flushed to disk before termination, losing recent cookie writes including session data, login states, and preferences.

**Bug Reference**: [Mozilla Bugzilla #1158387](https://bugzilla.mozilla.org/show_bug.cgi?id=1158387)

## The Fix

Single-line change in `netwerk/cookie/CookiePersistentStorage.cpp`:

```cpp
// Before (unsafe):
mDBConn->ExecuteSimpleSQL("PRAGMA synchronous = OFF"_ns);

// After (crash-safe):
mDBConn->ExecuteSimpleSQL("PRAGMA synchronous = NORMAL"_ns);
```

With `synchronous = NORMAL`, SQLite properly fsyncs the WAL at critical moments. WAL mode is retained for performance - only the sync behavior changes.

## Repositories

| Repo | Purpose |
|------|---------|
| **This repo** | Patches, mozconfig, and build instructions for Floorp users |
| [johnzfitch/firefox](https://github.com/johnzfitch/firefox/tree/cookie-crash-safety-fix) | Full Firefox source with patch (for Mozilla PR) |
| [Mozilla Firefox](https://github.com/mozilla-firefox/firefox) | Upstream Firefox source |

## Quick Start

### 1. Clone Firefox Source

```bash
git clone https://github.com/mozilla-firefox/firefox ~/dev/firefox
cd ~/dev/firefox
```

### 2. Apply Patch

```bash
# Either apply the patch file
git apply /path/to/patches/0001-fix-cookies-change-SQLite-synchronous-mode-from-OFF-.patch

# Or use our pre-patched branch
git remote add patched https://github.com/johnzfitch/firefox.git
git fetch patched cookie-crash-safety-fix
git checkout patched/cookie-crash-safety-fix
```

### 3. Copy mozconfig

```bash
cp /path/to/mozconfig ~/dev/firefox/mozconfig
```

### 4. Bootstrap & Build

```bash
./mach bootstrap
./mach build
```

Build takes 30-60 minutes depending on your system.

### 5. Run with Floorp Profile

```bash
./mach run --profile ~/.floorp/<your-profile-name>

# Or run the binary directly
./obj-ff-nightly/dist/bin/firefox --profile ~/.floorp/<your-profile-name>
```

Find your Floorp profile name:
```bash
ls ~/.floorp/
```

## mozconfig

The included `mozconfig` is optimized for Linux desktop with Wayland:

- Nightly channel (allows unsigned extensions)
- Wayland-native GTK3/Cairo
- Release optimization with debug symbols
- LLD linker + Rust SIMD
- 16 parallel compile jobs

Adjust `mk_add_options MOZ_PARALLEL_BUILD=16` based on your CPU cores.

## Benchmarking

Use `benchmark-cookies.sh` to compare cookie performance between Floorp and the patched build:

```bash
./benchmark-cookies.sh
```

This measures fsync calls and cookie read/write performance to verify the fix has minimal performance impact.

## Why Use This Instead of Floorp?

- **Crash safety**: Your cookies survive SIGKILL, system crashes, and OOM kills
- **Nightly features**: Latest Firefox features before they hit stable Floorp
- **Profile compatibility**: Uses your existing Floorp profile seamlessly
- **Minimal change**: Single PRAGMA change, no other modifications

## Contributing

The main fix is tracked in the [cookie-crash-safety-fix](https://github.com/johnzfitch/firefox/tree/cookie-crash-safety-fix) branch. Once Mozilla merges the upstream fix, this will flow down to Floorp automatically.

## License

Same license as Firefox (MPL 2.0).
