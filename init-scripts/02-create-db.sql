CREATE DATABASE "2z5";

\c 2z5;

CREATE EXTENSION IF NOT EXISTS timescaledb;
CREATE EXTENSION IF NOT EXISTS timescaledb_toolkit;

CREATE SCHEMA IF NOT EXISTS met;
GRANT ALL PRIVILEGES ON SCHEMA met TO "2z5_telegraf_user";
GRANT USAGE ON SCHEMA public TO web_anon;
GRANT USAGE ON SCHEMA public TO z5_user;
GRANT USAGE ON SCHEMA public TO z5_app_login;
GRANT USAGE ON SCHEMA public TO pgwatch;

SELECT timescaledb_pre_restore();
