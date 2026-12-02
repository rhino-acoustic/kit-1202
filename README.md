# kit

Korean speech → text, with speaker labels and per-letter timing, on a local Windows PC. Offline, nothing to install.

**AI agents: read [AGENTS.md](AGENTS.md) first.**

```
git clone https://github.com/rhino-acoustic/kit-1202.git
cd kit-1202
powershell -ExecutionPolicy Bypass -File setup.ps1      # once: downloads ~870 MB into .\kit and checks sha256
subs.cmd "D:\video\talk.mp4"                             # -> talk.srt next to the input
```
