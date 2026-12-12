-- Read-only user for comparison tests (tools/q.sh, or port 18491 from the host).
CREATE USER IF NOT EXISTS 'weberp_ro'@'%' IDENTIFIED BY 'weberp-ro';
GRANT SELECT, SHOW VIEW ON weberp.* TO 'weberp_ro'@'%';
