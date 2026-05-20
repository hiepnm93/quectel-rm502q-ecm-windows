@echo off
pnputil /add-driver "C:\Users\HiepNM\Desktop\qcecm_patched\qcecm.inf" /install > "%TEMP%\pnputil_install.log" 2>&1
pnputil /scan-devices >> "%TEMP%\pnputil_install.log" 2>&1
