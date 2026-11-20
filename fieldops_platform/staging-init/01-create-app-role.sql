\getenv app_password CMRG_STAGING_POSTGRES_PASSWORD

CREATE ROLE cmrgdc_stage_app
    LOGIN
    PASSWORD :'app_password'
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    NOBYPASSRLS;

CREATE DATABASE cmrgdc_staging OWNER cmrgdc_stage_app;
