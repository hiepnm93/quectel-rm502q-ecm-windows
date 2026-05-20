@echo off
certutil -addstore Root "C:\Users\HiepNM\Desktop\qcecm_patched\driversign.cer" > "%TEMP%\certimport.log" 2>&1
certutil -addstore TrustedPublisher "C:\Users\HiepNM\Desktop\qcecm_patched\driversign.cer" >> "%TEMP%\certimport.log" 2>&1
echo DONE >> "%TEMP%\certimport.log"
