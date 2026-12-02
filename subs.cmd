@echo off
rem subs.cmd <audio or video file> [out dir]
rem  -> <name>.srt (subtitles with speaker), <name>.subs.tsv, <name>.ctc.tsv (CTC timing), <name>.nemo.rttm (speakers), <name>.text.txt
rem  needs: setup.ps1 done once (kit\ folder). ffmpeg only if the input is not already 16 kHz mono 16-bit wav.
setlocal
set R=%~dp0
set PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe
set K=%R%kit
if not exist "%K%\run.cmd" (
  echo kit\ not found - run once: powershell -ExecutionPolicy Bypass -File "%R%setup.ps1"
  exit /b 2
)
if "%~1"=="" (
  echo usage: subs.cmd ^<audio or video^> [out dir]
  exit /b 2
)
set IN=%~f1
set O=%~2
if "%O%"=="" set O=%~dp1
if not exist "%O%" mkdir "%O%"
for %%A in ("%O%") do set O=%%~fA
set N=%~n1
set W=%IN%
"%PS%" -NoProfile -ExecutionPolicy Bypass -Command "$b=[IO.File]::ReadAllBytes('%IN%')[0..43]; if([Text.Encoding]::ASCII.GetString($b,0,4) -eq 'RIFF' -and [BitConverter]::ToUInt16($b,20) -eq 1 -and [BitConverter]::ToUInt16($b,22) -eq 1 -and [BitConverter]::ToUInt32($b,24) -eq 16000 -and [BitConverter]::ToUInt16($b,34) -eq 16){exit 0}else{exit 1}" 2>nul
if errorlevel 1 (
  if "%EG2_FFMPEG%"=="" set EG2_FFMPEG=ffmpeg
  set W=%O%\%N%.16k.wav
)
if not "%W%"=="%IN%" (
  "%EG2_FFMPEG%" -v error -y -i "%IN%" -vn -ac 1 -ar 16000 -c:a pcm_s16le "%W%"
  if errorlevel 1 (
    echo input is not 16 kHz mono wav and ffmpeg failed or is missing. Install ffmpeg or convert first.
    exit /b 3
  )
)
for %%A in ("%W%") do set WN=%%~nA
call "%R%run_kit.cmd" "%W%" "%O%"
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%R%subs.ps1" -Final "%O%\%WN%.final.txt" -Ctc "%O%\%WN%.ctc.tsv" -Out "%O%\%N%.srt"
endlocal
