# kit

Korean speech → text, with speaker labels and per-letter timing, on a local Windows PC or macOS (Apple Silicon & Intel). Offline, nothing to install.

**AI agents: read [AGENTS.md](AGENTS.md) first.**

### Windows
```
git clone https://github.com/rhino-acoustic/kit-1202.git
cd kit-1202
powershell -ExecutionPolicy Bypass -File setup.ps1      # once: downloads ~830 MB into .\kit and checks sha256
subs.cmd "D:\video\talk.mp4"                             # -> talk.srt next to the input
```

### macOS (Apple Silicon / Intel)
```sh
git clone https://github.com/rhino-acoustic/kit-1202.git
cd kit-1202
sh setup.sh                                              # once: downloads ~830 MB into ./kit, verifies sha256 & ad-hoc signs
sh subs.sh "/path/to/talk.mp4"                           # -> talk.srt next to the input (needs ffmpeg + python3)
```
