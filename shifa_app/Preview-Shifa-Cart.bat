@echo off
setlocal

set "SDK_ROOT=C:\Users\2026\Tools\flutter-sdk\flutter"
set "APP_ROOT=%~dp0"

if not exist "%SDK_ROOT%\bin\cache\dart-sdk\bin\dart.exe" (
  echo Flutter SDK Dart executable was not found at "%SDK_ROOT%".
  exit /b 1
)
if not exist "%SDK_ROOT%\packages\flutter_tools\.dart_tool\package_config.json" (
  echo Flutter tool package configuration was not found in "%SDK_ROOT%".
  exit /b 1
)
if not exist "%SDK_ROOT%\bin\cache\flutter_tools.snapshot" (
  echo Flutter tool snapshot was not found in "%SDK_ROOT%".
  exit /b 1
)

set "FLUTTER_ROOT=%SDK_ROOT%"
set "GIT_CONFIG_COUNT=1"
set "GIT_CONFIG_KEY_0=safe.directory"
set "GIT_CONFIG_VALUE_0=C:/Users/2026/Tools/flutter-sdk/flutter"
set "FLUTTER_SUPPRESS_ANALYTICS=true"

pushd "%APP_ROOT%" || exit /b 1
"%SDK_ROOT%\bin\cache\dart-sdk\bin\dart.exe" --packages="%SDK_ROOT%\packages\flutter_tools\.dart_tool\package_config.json" "%SDK_ROOT%\bin\cache\flutter_tools.snapshot" run -d chrome --no-pub --dart-define=SHIFA_CART_PREVIEW=true
set "RUN_RESULT=%ERRORLEVEL%"
popd
exit /b %RUN_RESULT%
