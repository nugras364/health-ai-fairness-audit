@echo off
REM Health AI Fairness Audit - Makefile for Windows

setlocal enabledelayedexpansion

if "%1"=="" goto help
if "%1"=="help" goto help
if "%1"=="install" goto install
if "%1"=="data" goto data
if "%1"=="train" goto train
if "%1"=="audit" goto audit
if "%1"=="figures" goto figures
if "%1"=="all" goto all
if "%1"=="clean" goto clean
if "%1"=="clean-all" goto clean-all

:help
echo Health AI Fairness Audit - Available Targets
echo ===============================================
echo.
echo make install         - Install dependencies
echo make data            - Prepare and process data
echo make train           - Train models
echo make audit           - Run fairness audit
echo make figures         - Generate visualizations
echo make all             - Run complete pipeline
echo make clean           - Remove outputs
echo make clean-all       - Remove all outputs including models
echo.
goto end

:install
echo Installing dependencies...
python -m pip install --upgrade pip
pip install -r requirements.txt
pre-commit install
echo. & echo [OK] Dependencies installed & echo.
goto end

:data
echo Preparing data...
if not exist "data\raw" mkdir "data\raw"
if not exist "data\processed" mkdir "data\processed"
if not exist "outputs\models" mkdir "outputs\models"
if not exist "outputs\shap_values" mkdir "outputs\shap_values"
if not exist "outputs\figures" mkdir "outputs\figures"
python -c "from src.data_loader import prepare_data; prepare_data()"
echo. & echo [OK] Data preparation complete & echo.
goto end

:train
call :data
echo Training models...
python -c "from src.model_trainer import train_models; train_models()"
echo. & echo [OK] Model training complete & echo.
goto end

:audit
call :train
echo Running fairness audit...
python -c "from src.fairness_auditor import audit_models; audit_models()"
echo. & echo [OK] Fairness audit complete & echo.
goto end

:figures
call :audit
echo Generating visualizations...
python -c "from src.visualizer import generate_figures; generate_figures()"
echo. & echo [OK] Figures generated & echo.
goto end

:all
call :figures
echo. & echo [OK] Complete pipeline finished successfully & echo.
goto end

:clean
echo Cleaning outputs...
if exist "outputs\shap_values" (
  for /d %%i in (outputs\shap_values\*) do rmdir /s /q "%%i" 2>nul
  del /q "outputs\shap_values\*" 2>nul
)
if exist "outputs\figures" (
  for /d %%i in (outputs\figures\*) do rmdir /s /q "%%i" 2>nul
  del /q "outputs\figures\*" 2>nul
)
if exist "outputs\reports" (
  for /d %%i in (outputs\reports\*) do rmdir /s /q "%%i" 2>nul
  del /q "outputs\reports\*" 2>nul
)
echo. & echo [OK] Outputs cleaned ^(models preserved^) & echo.
goto end

:clean-all
call :clean
echo Removing all outputs including models...
if exist "outputs\models" (
  for /d %%i in (outputs\models\*) do rmdir /s /q "%%i" 2>nul
  del /q "outputs\models\*" 2>nul
)
echo. & echo [OK] All outputs removed & echo.
goto end

:end
endlocal
