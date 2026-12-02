@echo off
rem run_kit.cmd <16k mono wav> [out dir]  - same as kit\run.cmd, but picks the GPU build that fits the card:
rem   GTX 10-series (compute 6.x, e.g. 1060)  -> kit\bin\pc_check_gpu_sm61.exe (built-in sm_61 code, no driver JIT)
rem   everything newer                         -> kit\bin\pc_check_gpu.exe
rem   no GPU / GPU start fails                 -> CPU (kit\bin\pc_check.exe)
rem Override: set KIT_EXE=pc_check_gpu_sm61.exe (file name inside kit\bin).
setlocal
set K=%~dp0kit\
set W=%~1
set O=%~2
if "%O%"=="" set O=%~dp1
set N=%~n1
set EXE=pc_check_gpu.exe
set CC=
for /f "usebackq delims=" %%c in (`nvidia-smi --query-gpu^=compute_cap --format^=csv^,noheader 2^>nul`) do if not defined CC set CC=%%c
if defined CC if "%CC:~0,2%"=="6." set EXE=pc_check_gpu_sm61.exe
if defined KIT_EXE set EXE=%KIT_EXE%
echo kit: GPU compute %CC% -^> %EXE%
set EG2_EXEC1=1& set EG2_STEP=12& set EG2_SCD=35& set EG2_AGC=1& set EG2_AGCT=1000& set EG2_VADT=400& set EG2_WORDCUT=1& set EG2_NOPART=1
set EG2_NEMO_BANK=%K%nemo\bank
set EG2_NEMO_RTTM_OUT=%O%\%N%.nemo.rttm
set EG2_NODFLY=1
set EG2_NOUPD=1
set EG2_CTCLOG=%O%\%N%.ctc.tsv
set CUDA_DEVICE_ORDER=PCI_BUS_ID
if "%EG2_GPU_NATIVE%"=="" set EG2_GPU_NATIVE=0
set EG2_GPU_MODEL=%K%model\10th
set EG2_GPU_LM=%K%model\10th\gpu\lm
if "%EG2_CPU%"=="1" goto cpu
"%K%bin\%EXE%" stream "%K%model\10th" 1600 ring nobatch "%W%" > "%O%\%N%.eg2.txt"
if not errorlevel 1 goto done
echo GPU run failed - falling back to CPU
:cpu
set EG2_GPU_NATIVE=
"%K%bin\pc_check.exe" stream "%K%model\10th" 1600 ring nobatch "%W%" > "%O%\%N%.eg2.txt"
:done
findstr /B "DISPN" "%O%\%N%.eg2.txt" > "%O%\%N%.final.txt"
"%K%bin\eg2_tidy.exe" --final "%K%model\10th\bank" "%O%\%N%.final.txt" "%O%\%N%.text.txt"
endlocal
