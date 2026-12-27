@echo off

:: installation path can be passed as argument
if [%1]==[] (
   set "installpath=%ProgramFiles%\Environment Modules"
) else (
   set "installpath=%~1"
)

:: initialize Modules if not already done
if not defined MODULES_CMD (
   call "%installpath%\init\cmd.cmd"
)

set FIND=%SYSTEMROOT%\system32\find

:: check commands exist
where /Q module.cmd
if errorlevel 1 (
    echo "'module' command not found"
    exit /b 1
)
where /Q ml.cmd
if errorlevel 1 (
    echo "'ml' command not found"
    exit /b 1
)
where /Q envml.cmd
if errorlevel 1 (
    echo "'envml' command not found"
    exit /b 1
)

module -V 2>&1 | %FIND% "Modules Release"
if errorlevel 1 (
    echo "'module -V' test failed"
    exit /b 1
)
module list 2>&1 | %FIND% "No Modulefiles Currently Loaded."
if errorlevel 1 (
    echo "'module list' test failed"
    exit /b 1
)
ml 2>&1 | %FIND% "No Modulefiles Currently Loaded."
if errorlevel 1 (
    echo "'ml' test failed"
    exit /b 1
)

call module load null

module list -t 2>&1 | %FIND% "null"
if errorlevel 1 (
    echo "'module list -t' test failed"
    exit /b 1
)
ml -t 2>&1 | %FIND% "null"
if errorlevel 1 (
    echo "'ml -t' test failed"
    exit /b 1
)

call ml -null

module list 2>&1 | %FIND% "No Modulefiles Currently Loaded."
if errorlevel 1 (
    echo "'module list' test failed"
    exit /b 1
)
ml 2>&1 | %FIND% "No Modulefiles Currently Loaded."
if errorlevel 1 (
    echo "'ml' test failed"
    exit /b 1
)

:: check environment set by envml and command it runs
call envml -h 2>&1 | %FIND% "Usage:"
if errorlevel 1 (
    echo "'envml -h' test failed"
    exit /b 1
)
call envml load=null -- module list -t 2>&1 | %FIND% "null"
if errorlevel 1 (
    echo "'envml load=null' test failed"
    exit /b 1
)
call envml load=null unload=null -- module list 2>&1 | %FIND% "No Modulefiles Currently Loaded."
if errorlevel 1 (
    echo "'envml load=null unload=null' test failed"
    exit /b 1
)

:: check command is not run by envml if a module action fails
call envml load=unknown -- module -V >nul 2>&1
if not errorlevel 1 (
    echo "'envml load=unknown' exit code test failed"
    exit /b 1
)
call envml load=unknown load=null -- module -V 2>&1 | %FIND% "Modules Release"
if not errorlevel 1 (
    echo "'envml load=unknown load=null' test failed"
    exit /b 1
)

:: check verbosity options of envml
call envml -v -h 2>&1 | %FIND% "Usage:"
if errorlevel 1 (
    echo "'envml -v -h' test failed"
    exit /b 1
)
for %%O in (-v -vv --verbose) do (
    call envml %%O load=null -- module list -t 2>&1 | %FIND% "Loading null"
    if errorlevel 1 (
        echo "'envml %%O load=null' test failed"
        exit /b 1
    )
)
for %%O in (-D -DD --debug) do (
    call envml %%O load=null -- module list -t 2>&1 | %FIND% "DEBUG"
    if errorlevel 1 (
        echo "'envml %%O load=null' test failed"
        exit /b 1
    )
)
for %%O in (-T --trace) do (
    call envml %%O load=null -- module list -t 2>&1 | %FIND% "Select module:"
    if errorlevel 1 (
        echo "'envml %%O load=null' test failed"
        exit /b 1
    )
)
call envml load=unknown -- module list -t 2>&1 | %FIND% "unknown"
if errorlevel 1 (
    echo "'envml load=unknown' test failed"
    exit /b 1
)
for %%O in (-s --silent) do (
    call envml %%O load=unknown -- module list -t 2>&1 | %FIND% "unknown"
    if not errorlevel 1 (
        echo "'envml %%O load=unknown' test failed"
        exit /b 1
    )
)
module list 2>&1 | %FIND% "No Modulefiles Currently Loaded."
if errorlevel 1 (
    echo "'module list' after envml test failed"
    exit /b 1
)

:: cmd extra specifier is not supported on Windows platform
module avail cmd:xprobe 2>&1 | %FIND% "not supported on Windows platform"
if errorlevel 1 (
    echo "'module avail cmd:xprobe' test failed"
    exit /b 1
)

:: exec-cmd sub-command is not supported on cmd shell
module exec-cmd xprobe 2>&1 | %FIND% "not supported on cmd shell"
if errorlevel 1 (
    echo "'module exec-cmd' test failed"
    exit /b 1
)
