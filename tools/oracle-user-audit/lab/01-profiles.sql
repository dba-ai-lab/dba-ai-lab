-- Profiles of a "ten-year-old" company database (FREEPDB1). Run as SYSDBA.
alter session set container = FREEPDB1;
create profile end_user limit failed_login_attempts 5 password_life_time 90 password_grace_time 7
  password_lock_time 1 password_reuse_time 365 password_reuse_max 10 password_verify_function ora12c_verify_function;
create profile app_service limit failed_login_attempts unlimited password_life_time unlimited
  password_lock_time unlimited password_reuse_time unlimited password_reuse_max unlimited;
create profile priv_admin limit failed_login_attempts 3 password_life_time 60 password_grace_time 5
  password_lock_time 1 password_reuse_max 12 password_reuse_time 365 inactive_account_time 35
  password_verify_function ora12c_strong_verify_function;
create profile contractor limit failed_login_attempts 3 password_life_time 30 password_grace_time 3
  password_lock_time 1 inactive_account_time 30 password_verify_function ora12c_verify_function;
create profile reporting limit failed_login_attempts 10 password_life_time 180 password_grace_time 7;
create profile legacy_noexpire limit failed_login_attempts unlimited password_life_time unlimited
  password_lock_time unlimited password_grace_time unlimited;
-- audit failed logons (predefined policy, not enabled in this PDB before)
audit policy ora_logon_failures;
exit
