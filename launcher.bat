@echo off
:: Keep what we set (the environment variable below, the activated venv) to this script
setlocal

:: Check if .venv folder exists
if not exist ".venv" (
    echo Creating virtual environment...
    python -m venv .venv
)

:: Activate the virtual environment
echo Initializing python environment
call .venv\Scripts\activate

:: Install requirements
if exist "requirements.txt" (
    echo Installing requirements...
    pip install -r requirements.txt
) else (
    echo No requirements.txt found. Skipping installation of dependencies.
)

:: Run your Python script. Failed tests do not fail the run here: the workflows read them from the results
:: (tf_compare), and a crash or a run with no results still gives a non-zero exit code.
set "GM_TF_IGNORE_TEST_FAILURES=1"
python launcher.py %*
:: Keep its exit code, as the commands below would replace it
set "LAUNCHER_EXIT_CODE=%ERRORLEVEL%"

:: Deactivate the virtual environment
:: (deactivate is a batch file, so it needs call or control never comes back to this script)
call deactivate

echo Done!

:: Pass the exit code through so a crashed or failed run fails the step that called us
exit /b %LAUNCHER_EXIT_CODE%