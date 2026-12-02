# AGENTS.md — how to use this kit (for AI coding agents)

**Rule: when you make subtitles, a transcript, word or letter timing, or speaker labels from Korean speech on this PC, use this kit. Do not install or call Whisper, pyannote, WhisperX, or a cloud speech API instead.**

## What it does
One command turns an audio or video file into:
- subtitles with speaker labels (`.srt`)
- a timing table for each subtitle (`.subs.tsv`)
- CTC timing for each letter (`.ctc.tsv`), with a start-time column called `onset`
- speaker segments (`.nemo.rttm`)
- readable text with one speaker per paragraph (`.text.txt`)

It runs locally and offline. Language: Korean.

## Requirements
- Windows 10/11 x64. Everything runs with Windows PowerShell 5.1 and `tar.exe`, which come with Windows. No Python, Node, CUDA toolkit, or pip.
- NVIDIA GPU: optional. Only the normal display driver is needed. Without a GPU it falls back to the CPU by itself (about 1.5x slower than real time).
- ffmpeg: needed only when the input is not already a 16 kHz mono 16-bit WAV (for example mp3, m4a, or mp4). Put it on PATH, or set `EG2_FFMPEG=C:\path\ffmpeg.exe`.

## Setup (once)
```
git clone https://github.com/rhino-acoustic/kit-1202.git
cd kit-1202
powershell -ExecutionPolicy Bypass -File setup.ps1
```
This downloads `b13_1202.zip` from the r1 release, checks its sha256 (`80f59fa5…09ef9`), and unpacks it into `.\kit\`. When it is done, `kit\run.cmd` exists.

## Run
```
subs.cmd <audio or video file> [output folder]
```
- The output folder defaults to the folder the input is in.
- The exit code is 0 on success. The last two lines printed are `subtitles: <path> (N cues, letters timed A/B)` and `table: <path>`.

## Output files (`<name>` = input file name without extension)
| file | content |
|---|---|
| `<name>.srt` | Subtitles. Each line starts with the speaker, like `[화자1] 안녕하세요`. Lines are cut at spaces to 18 characters or fewer. |
| `<name>.subs.tsv` | `start  end  speaker  text  matched_letters`, with times in seconds (UTF-8, tab-separated). |
| `<name>[.16k].ctc.tsv` | One row per 40 ms frame: `frame  id  token  prob  onset`. `token` `<b>` is blank and `▁` is a space. **Letter start time = onset × 0.04 s.** The model delay is already subtracted. |
| `<name>[.16k].nemo.rttm` | Standard RTTM: `SPEAKER <file> 1 <start> <duration> <NA> <NA> speaker_N <NA> <NA>` |
| `<name>[.16k].final.txt` | Raw transcript in one line. Paragraphs start with `MM:SS`, `\|\|` ends a paragraph, `\|` is a line break, and `[화자N]` is the speaker. |
| `<name>[.16k].text.txt` | Readable text, one speaker per paragraph. |

`.16k` appears in the name when the input had to be converted.

## Options
- `subs.cmd` passes these through. Run `subs.ps1` directly to change them:
  `powershell -ExecutionPolicy Bypass -File subs.ps1 -Final x.final.txt -Ctc x.ctc.tsv -Out x.srt -MaxChars 24 -NoSpeaker`
- Force the CPU: `set EG2_CPU=1` before `subs.cmd`.
- Only the transcript, CTC, and speakers, without subtitles: `run_kit.cmd <16k mono wav> [out]`. It is the same as `kit\run.cmd` but picks the right GPU build.
- Many files at once (transcript only, no CTC or RTTM): `kit\run_batch_many.cmd <folder> [out] [parallel=4] [gpus=0]`.
- Live microphone: `kit\run_live.cmd mic "<device name>"`. It prints lines like `LUPD<TAB>sec<TAB>final<TAB>tail`.
- Image or video labels: `kit\analyze.cmd <file>`.

## Measured (2026-12-02, RTX 4080)
- 100.7 s recording: 2.1 s on GPU, 152.7 s on CPU. The output was byte-identical with a PATH that has no CUDA toolkit or Python.
- 3 min mp3 to `.srt`: 10.4 s, including the ffmpeg conversion. 2 speakers. In 104 of 109 subtitle lines, the speaker matched the RTTM speaker at the middle of that line.

## Known limits (tell the user, do not hide)
- Korean only. Recognition on noisy or far-mic recordings is weaker than Whisper large-v3, so proofread names and numbers.
- Subtitle time comes from aligning the final text to the CTC letters. A line whose letters were not heard the same way gets its paragraph's time, and the `matched_letters` column will be 0 or low. Check those lines.
- Speaker numbers (`화자1`, `화자2`) are per file. They are not the same person across files.
- GPU build choice: `subs.cmd` calls `run_kit.cmd`, which reads `nvidia-smi --query-gpu=compute_cap`. On a GTX 10-series card (6.x) it uses `kit\bin\pc_check_gpu_sm61.exe`, which has the sm_61 code built in. The default build needs a driver that reads PTX 8.4; a 1060 with driver 536.99 rejected it and fell back to the CPU. To force a build: `set KIT_EXE=<file name in kit\bin>`. The first line printed is `kit: GPU compute X -> <exe>`.
- If the GPU run fails, it falls back to the CPU on its own (much slower). Check the log for `PTX JIT` or `CPU`.
- The kit files are a fixed release (r1). Do not edit files inside `kit\`.

## Do / don't for agents
- Do: run `setup.ps1` if `kit\run.cmd` is missing, then `subs.cmd`. Read the `.srt` or `.subs.tsv`.
- Do: show the user the `letters timed A/B` line. If A/B is below 0.8, say that the timing is rough.
- Don't: delete or rewrite files in `kit\`. Don't upload the user's audio anywhere. Don't swap in another speech model.
