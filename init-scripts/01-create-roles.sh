#!/bin/bash
set -e

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD 'qwer1234';
    ALTER USER postgres WITH PASSWORD 'qwer1234';
    
    CREATE ROLE web_anon NOLOGIN;
    
    CREATE ROLE authenticator LOGIN NOINHERIT NOCREATEDB NOCREATEROLE NOSUPERUSER PASSWORD 'qwer1234';
    
    CREATE ROLE z5_user NOLOGIN;
    GRANT z5_user TO authenticator;
    
    CREATE ROLE z5_app_login NOLOGIN;
    GRANT z5_app_login TO authenticator;
    
    GRANT web_anon TO authenticator;
    
    CREATE USER "2z5_telegraf_user" WITH PASSWORD 'qwer1234';
    
    CREATE ROLE pgwatch;
    GRANT pgwatch TO authenticator;
    
    CREATE ROLE dashboard LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE admin LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE dashboard_read LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE dashboard_write LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE dashboard_admin LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE z5_read LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE z5_write LOGIN PASSWORD 'qwer1234';
    
    CREATE ROLE z5_admin LOGIN PASSWORD 'qwer1234';
EOSQL
