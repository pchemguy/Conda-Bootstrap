@echo off

echo:
echo %INFO% ==============================================================================
echo %INFO%      EXECUTING "%~0"
echo %INFO% ------------------------------------------------------------------------------
echo:

:: --- Hugging Face ---

set "HF_HOME=%USERPROFILE%\Downloads\.cache\huggingface"
set "HF_HUB_DISABLE_TELEMETRY=1"
set "HF_HUB_DISABLE_UPDATE_CHECK=1"
set "HF_XET_RECONSTRUCT_WRITE_SEQUENTIALLY=1"
echo %OKOK% Hugging Face is set.
