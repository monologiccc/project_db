\getenv app_password APP_DB_PASSWORD
\getenv analyst_password ANALYST_DB_PASSWORD

CREATE ROLE bike_app     LOGIN PASSWORD :'app_password';
CREATE ROLE bike_analyst LOGIN PASSWORD :'analyst_password';

REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL ROUTINES IN SCHEMA shop FROM PUBLIC;
GRANT USAGE ON SCHEMA shop TO bike_app, bike_analyst;

GRANT SELECT ON ALL TABLES IN SCHEMA shop TO bike_app;
GRANT INSERT, UPDATE, DELETE ON shop.customers TO bike_app;
GRANT EXECUTE ON PROCEDURE
    shop.create_order(integer, integer, date, jsonb, integer),
    shop.set_order_status(integer, smallint)
TO bike_app;
ALTER ROLE bike_app SET statement_timeout = '5s';

GRANT SELECT ON ALL TABLES IN SCHEMA shop TO bike_analyst;
REVOKE SELECT ON shop.customers FROM bike_analyst;
GRANT SELECT (customer_id, city, state) ON shop.customers TO bike_analyst;
ALTER ROLE bike_analyst SET default_transaction_read_only = on;
