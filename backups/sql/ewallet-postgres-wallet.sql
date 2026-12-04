--
-- PostgreSQL database cluster dump
--

\restrict NSvHZ61s29vjqeDBl15HeeIuePcwWA3fkaQErldNTm93JSj9YXOtN7bamCWLl8g

SET default_transaction_read_only = off;

SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;

--
-- Drop databases (except postgres and template1)
--

DROP DATABASE IF EXISTS ewallet_wallet_db;




--
-- Drop roles
--

DROP ROLE IF EXISTS wallet_db_user;


--
-- Roles
--

CREATE ROLE wallet_db_user;
ALTER ROLE wallet_db_user WITH SUPERUSER INHERIT CREATEROLE CREATEDB LOGIN REPLICATION BYPASSRLS PASSWORD 'SCRAM-SHA-256$4096:l327kNqOOCM8N63omehviA==$k/nxjHFTeT+hAGN8BQPq2ZH5ZM7weea001gsEZ+tm6E=:f8nHW3AxiGpsCeWf8oR+OHT0H2eWyj1F9vLI7p6nusg=';

--
-- User Configurations
--








\unrestrict NSvHZ61s29vjqeDBl15HeeIuePcwWA3fkaQErldNTm93JSj9YXOtN7bamCWLl8g

--
-- Databases
--

--
-- Database "template1" dump
--

--
-- PostgreSQL database dump
--

\restrict IFXWBqdM2MvmN1L4leBYJdnv0DvH56Cs1OGNDgMQRInlqnrzKGS8aNbh03JJ193

-- Dumped from database version 15.20
-- Dumped by pg_dump version 15.20

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

UPDATE pg_catalog.pg_database SET datistemplate = false WHERE datname = 'template1';
DROP DATABASE template1;
--
-- Name: template1; Type: DATABASE; Schema: -; Owner: wallet_db_user
--

CREATE DATABASE template1 WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE template1 OWNER TO wallet_db_user;

\unrestrict IFXWBqdM2MvmN1L4leBYJdnv0DvH56Cs1OGNDgMQRInlqnrzKGS8aNbh03JJ193
\connect template1
\restrict IFXWBqdM2MvmN1L4leBYJdnv0DvH56Cs1OGNDgMQRInlqnrzKGS8aNbh03JJ193

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: DATABASE template1; Type: COMMENT; Schema: -; Owner: wallet_db_user
--

COMMENT ON DATABASE template1 IS 'default template for new databases';


--
-- Name: template1; Type: DATABASE PROPERTIES; Schema: -; Owner: wallet_db_user
--

ALTER DATABASE template1 IS_TEMPLATE = true;


\unrestrict IFXWBqdM2MvmN1L4leBYJdnv0DvH56Cs1OGNDgMQRInlqnrzKGS8aNbh03JJ193
\connect template1
\restrict IFXWBqdM2MvmN1L4leBYJdnv0DvH56Cs1OGNDgMQRInlqnrzKGS8aNbh03JJ193

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: DATABASE template1; Type: ACL; Schema: -; Owner: wallet_db_user
--

REVOKE CONNECT,TEMPORARY ON DATABASE template1 FROM PUBLIC;
GRANT CONNECT ON DATABASE template1 TO PUBLIC;


--
-- PostgreSQL database dump complete
--

\unrestrict IFXWBqdM2MvmN1L4leBYJdnv0DvH56Cs1OGNDgMQRInlqnrzKGS8aNbh03JJ193

--
-- Database "ewallet_wallet_db" dump
--

--
-- PostgreSQL database dump
--

\restrict nm4JG3NrIIMm8y1kKnhO3ZblUZKeluSVMwjLpjaaOxuvZRdRn3I6gpYPhgle4N5

-- Dumped from database version 15.20
-- Dumped by pg_dump version 15.20

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: ewallet_wallet_db; Type: DATABASE; Schema: -; Owner: wallet_db_user
--

CREATE DATABASE ewallet_wallet_db WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE ewallet_wallet_db OWNER TO wallet_db_user;

\unrestrict nm4JG3NrIIMm8y1kKnhO3ZblUZKeluSVMwjLpjaaOxuvZRdRn3I6gpYPhgle4N5
\connect ewallet_wallet_db
\restrict nm4JG3NrIIMm8y1kKnhO3ZblUZKeluSVMwjLpjaaOxuvZRdRn3I6gpYPhgle4N5

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: uuid-ossp; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA public;


--
-- Name: EXTENSION "uuid-ossp"; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION "uuid-ossp" IS 'generate universally unique identifiers (UUIDs)';


--
-- Name: update_wallet_timestamp(); Type: FUNCTION; Schema: public; Owner: wallet_db_user
--

CREATE FUNCTION public.update_wallet_timestamp() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.update_wallet_timestamp() OWNER TO wallet_db_user;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: wallet_db_user
--

CREATE TABLE public.flyway_schema_history (
    installed_rank integer NOT NULL,
    version character varying(50),
    description character varying(200) NOT NULL,
    type character varying(20) NOT NULL,
    script character varying(1000) NOT NULL,
    checksum integer,
    installed_by character varying(100) NOT NULL,
    installed_on timestamp without time zone DEFAULT now() NOT NULL,
    execution_time integer NOT NULL,
    success boolean NOT NULL
);


ALTER TABLE public.flyway_schema_history OWNER TO wallet_db_user;

--
-- Name: outbox_events; Type: TABLE; Schema: public; Owner: wallet_db_user
--

CREATE TABLE public.outbox_events (
    id character varying(36) NOT NULL,
    aggregate_type character varying(50) NOT NULL,
    aggregate_id character varying(36) NOT NULL,
    event_type character varying(100) NOT NULL,
    payload jsonb NOT NULL,
    status character varying(20) DEFAULT 'PENDING'::character varying NOT NULL,
    retry_count integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    published_at timestamp with time zone
);


ALTER TABLE public.outbox_events OWNER TO wallet_db_user;

--
-- Name: wallets; Type: TABLE; Schema: public; Owner: wallet_db_user
--

CREATE TABLE public.wallets (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    balance bigint DEFAULT 0 NOT NULL,
    reserved_balance bigint DEFAULT 0 NOT NULL,
    currency character varying(10) DEFAULT 'VND'::character varying NOT NULL,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    daily_limit bigint DEFAULT 50000000 NOT NULL,
    daily_spent bigint DEFAULT 0 NOT NULL,
    last_reset_date date DEFAULT CURRENT_DATE,
    version bigint DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    overdraft_limit bigint DEFAULT 0 NOT NULL,
    max_per_transaction bigint DEFAULT 100000000 NOT NULL,
    ecom_daily_limit bigint DEFAULT 50000000 NOT NULL,
    atm_daily_limit bigint DEFAULT 50000000 NOT NULL,
    CONSTRAINT wallets_overdraft_limit_check CHECK ((overdraft_limit >= 0)),
    CONSTRAINT wallets_reserved_balance_check CHECK ((reserved_balance >= 0))
);


ALTER TABLE public.wallets OWNER TO wallet_db_user;

--
-- Name: COLUMN wallets.overdraft_limit; Type: COMMENT; Schema: public; Owner: wallet_db_user
--

COMMENT ON COLUMN public.wallets.overdraft_limit IS 'Hạn mức thấu chi cấp cho ví (VND). Số dư khả dụng = balance + overdraft_limit - reserved_balance. 0 = không thấu chi.';


--
-- Data for Name: flyway_schema_history; Type: TABLE DATA; Schema: public; Owner: wallet_db_user
--

COPY public.flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, installed_on, execution_time, success) FROM stdin;
1	1	<< Flyway Baseline >>	BASELINE	<< Flyway Baseline >>	\N	wallet_db_user	2026-11-26 09:31:39.305792	0	t
2	2	add overdraft limit	SQL	V2__add_overdraft_limit.sql	553233357	wallet_db_user	2026-11-26 09:31:39.412743	21	t
3	3	wallet outbox events	SQL	V3__wallet_outbox_events.sql	628393006	wallet_db_user	2026-11-27 07:00:48.461416	34	t
4	4	add wallet limit config	SQL	V4__add_wallet_limit_config.sql	1771157208	wallet_db_user	2026-11-27 07:12:26.013898	24	t
\.


--
-- Data for Name: outbox_events; Type: TABLE DATA; Schema: public; Owner: wallet_db_user
--

COPY public.outbox_events (id, aggregate_type, aggregate_id, event_type, payload, status, retry_count, created_at, published_at) FROM stdin;
58b87021-3099-4c9c-9fa4-9582726e3215	WALLET	092f2a19-3a29-472f-a339-389553f8ab63	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "092f2a19-3a29-472f-a339-389553f8ab63", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -2100000.00, "transactionId": "cbb1c7a7-6d0b-3ed0-a01d-3ae109e43a03", "previousBalance": 2100000.00}	PUBLISHED	2	2026-11-27 07:10:05.723589+00	2026-11-27 07:24:50.450627+00
9a382f66-15a9-474c-81e5-3f5a54dfc05d	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -34900000.00, "transactionId": "349280a2-f657-394f-93f9-749215be7d78", "previousBalance": 34900000.00}	PUBLISHED	0	2026-11-27 07:38:06.74323+00	2026-11-27 07:38:07.689397+00
c3be00b8-2e51-4a03-9868-86423913e4a3	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -229703000.00, "transactionId": "9fee1168-31d5-38be-85da-5c84140edc24", "previousBalance": 229703000.00}	PUBLISHED	0	2026-11-28 02:43:41.499441+00	2026-11-28 02:43:41.600993+00
5ef8ffba-6df3-43b4-8994-5857470d984f	WALLET	67b93b63-179c-4a5e-8532-a7cfbbb4baab	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "67b93b63-179c-4a5e-8532-a7cfbbb4baab", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -200100000.00, "transactionId": "ead8c974-bf50-3bce-bcca-53cd81efc0f1", "previousBalance": 200100000.00}	PUBLISHED	0	2026-11-28 02:43:45.213799+00	2026-11-28 02:43:45.616643+00
5e44804e-4a33-4198-851d-e08b353d220e	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -188499995.00, "transactionId": "b9c0f755-cf4c-3386-8d40-93b36d5a4e3f", "previousBalance": 188499995.00}	PUBLISHED	0	2026-12-04 07:11:04.956589+00	2026-12-04 07:11:06.393368+00
822615ea-d11a-47a3-a02f-0e6f4d61a9cf	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -42000000.00, "transactionId": "b78dbd62-2e94-3015-8d1a-75618e393aef", "previousBalance": 42000000.00}	PUBLISHED	0	2026-12-04 07:11:13.025276+00	2026-12-04 07:11:13.428102+00
d0dc9a70-cc30-4262-affc-b7919bf9e501	WALLET	33333333-3333-3333-3333-333333333333	ACCOUNT_CLOSURE	{"currency": "VND", "walletId": "33333333-3333-3333-3333-333333333333", "changeType": "ACCOUNT_CLOSURE", "newBalance": 0, "changeAmount": -4695000.00, "transactionId": "169b2b22-fe91-340f-824f-4273cfedae2d", "previousBalance": 4695000.00}	PUBLISHED	0	2026-12-04 07:17:55.25526+00	2026-12-04 07:17:56.055957+00
\.


--
-- Data for Name: wallets; Type: TABLE DATA; Schema: public; Owner: wallet_db_user
--

COPY public.wallets (id, user_id, balance, reserved_balance, currency, status, daily_limit, daily_spent, last_reset_date, version, created_at, updated_at, overdraft_limit, max_per_transaction, ecom_daily_limit, atm_daily_limit) FROM stdin;
95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4	ec135151-6321-4731-b4b1-5abec178ad19	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 00:25:34.544225+00	2026-11-30 00:25:34.544233+00	0	100000000	50000000	50000000
b2222222-2222-2222-2222-222222222222	cb222222-2222-2222-2222-222222222222	1100000	0	VND	ACTIVE	500000000	0	2026-11-30	2	2026-11-30 06:17:47.38224+00	2026-11-30 06:17:49.001049+00	0	100000000	50000000	50000000
60209b45-8155-441e-b691-a88abc715fd4	50245a19-96b4-4b7b-8a96-51442aa4cc3e	0	0	VND	ACTIVE	50000000	0	2026-11-28	0	2026-11-28 13:16:09.21976+00	2026-11-28 13:16:09.219761+00	0	100000000	50000000	50000000
68d71a4e-e513-441b-8427-25a447ef12f1	b428a7b9-e2c5-4855-9e93-86757b01bfb7	0	0	VND	ACTIVE	50000000	0	2026-11-28	0	2026-11-28 13:16:09.763319+00	2026-11-28 13:16:09.763321+00	0	100000000	50000000	50000000
b0ab6c9c-349f-45d3-8fe9-c8a6c097e265	e588d868-7216-4666-baaf-cf09de8dd734	0	0	VND	ACTIVE	50000000	0	2026-11-28	0	2026-11-28 01:54:10.842253+00	2026-11-28 01:54:10.842254+00	0	100000000	50000000	50000000
8e5f868e-875c-4825-a0e3-38ffb84deaeb	aef115f2-7f96-4ff5-ab75-7364b448f805	0	0	VND	ACTIVE	50000000	0	2026-11-28	0	2026-11-28 01:54:11.626045+00	2026-11-28 01:54:11.626046+00	0	100000000	50000000	50000000
476c5fdf-f496-4d00-ad72-090e02570352	8c8e1cd9-6519-4bbb-b594-bb2c9580662a	0	0	VND	ACTIVE	50000000	0	2026-11-28	2	2026-11-28 13:01:42.986261+00	2026-12-01 18:09:21.167016+00	0	100000000	50000000	50000000
25ef68c3-c3a0-4295-9028-b70c951e937b	9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 00:28:43.235308+00	2026-11-30 00:28:43.235314+00	0	100000000	50000000	50000000
0c346e49-7085-4311-826f-6956144d471a	9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 00:28:43.562936+00	2026-11-30 00:28:43.562943+00	0	100000000	50000000	50000000
e135b718-d413-4bf1-806d-e10d13ec0265	4d59a962-fc85-487e-8af1-fcc37dbd631a	0	0	VND	ACTIVE	50000000	0	2026-11-28	0	2026-11-28 13:18:04.756552+00	2026-11-28 13:18:04.756555+00	0	100000000	50000000	50000000
f1c61588-fe48-4103-a550-d1b84b642777	962c4b9c-17fb-4265-838c-142bdc628d92	19000000	0	VND	ACTIVE	50000000	1000000	2026-11-28	2	2026-11-27 07:15:04.542108+00	2026-11-28 08:00:09.404408+00	0	100000000	50000000	50000000
eccdfb4d-4457-4404-ad47-ab50f2528ee3	21a7523f-cf39-4004-a555-76f1945dc218	0	0	VND	ACTIVE	50000000	0	2026-11-30	2	2026-11-30 00:25:32.752782+00	2026-12-01 18:32:18.774134+00	0	100000000	50000000	50000000
654db2ac-0796-44b0-9480-a10d194dc431	749cc6cd-82c0-4c4d-b3ad-8cf53220c939	0	0	VND	ACTIVE	50000000	0	2026-11-28	0	2026-11-28 13:18:04.982713+00	2026-11-28 13:18:04.982715+00	0	100000000	50000000	50000000
c2c75b0b-6f76-4def-b893-5790e2615793	c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 00:31:09.637611+00	2026-11-30 00:31:09.637618+00	0	100000000	50000000	50000000
578dbe94-608d-442e-95c6-2e65c6b464db	3c17841d-4128-4941-bff3-224e43f82845	0	0	VND	ACTIVE	50000000	0	2026-11-28	2	2026-11-28 13:01:42.635525+00	2026-11-30 06:40:45.088486+00	0	100000000	50000000	50000000
58975958-2614-438f-bd9d-a56778c02052	389f1324-b574-4542-80bd-5a736589060b	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 00:31:10.156307+00	2026-11-30 00:31:10.156319+00	0	100000000	50000000	50000000
44444444-4444-4444-4444-444444444444	d4444444-4444-4444-4444-444444444444	50000054	0	VND	ACTIVE	500000000	10000000	2026-12-04	151	2026-12-03 18:19:13.339833+00	2026-12-04 06:16:30.483031+00	0	100000000	50000000	50000000
5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d	d978916d-e67a-4309-bcc1-7b141cc14f2f	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 06:53:10.437311+00	2026-11-30 06:53:10.437315+00	0	100000000	50000000	50000000
e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54	155d4b64-bbd0-409b-94c6-661299ff624c	0	0	VND	ACTIVE	50000000	0	2026-11-30	0	2026-11-30 06:53:10.957428+00	2026-11-30 06:53:10.957431+00	0	100000000	50000000	50000000
ed710652-083d-4875-a2d2-3dba66960a04	071db3c5-1d9d-4837-9f7d-a5552b08c1c4	0	0	VND	ACTIVE	50000000	0	2026-12-02	0	2026-12-02 14:12:22.514717+00	2026-12-02 14:12:22.514721+00	0	100000000	50000000	50000000
59f8e4bb-3aab-401b-8389-0d138c970218	5e495757-bab1-48ad-86fc-d65e1e026d8a	0	0	VND	ACTIVE	50000000	0	2026-12-02	0	2026-12-02 14:12:24.20405+00	2026-12-02 14:12:24.204053+00	0	100000000	50000000	50000000
b5e9af2b-c6d0-41da-9044-ef4a79b8623b	3926c0f5-caf0-4e69-8a3e-85396e5a07be	0	0	VND	ACTIVE	50000000	0	2026-12-03	0	2026-12-03 12:46:24.362281+00	2026-12-03 12:46:24.362289+00	0	100000000	50000000	50000000
a1111111-1111-1111-1111-111111111111	ca111111-1111-1111-1111-111111111111	4900000	0	VND	ACTIVE	500000000	100000	2026-11-30	4	2026-11-30 06:17:47.372247+00	2026-12-01 18:25:50.270699+00	0	100000000	50000000	50000000
11111111-1111-1111-1111-111111111111	a11ce000-0000-0000-0000-000000000001	4500000	0	VND	ACTIVE	50000000	500000	2026-12-04	2	2026-12-04 06:15:57.892053+00	2026-12-04 06:15:58.036861+00	0	100000000	50000000	50000000
c99530fd-05e2-45c1-9546-b4b96d964e53	8171ce37-a8dc-401d-b19a-11dfdea74a98	0	0	VND	ACTIVE	50000000	0	2026-12-03	0	2026-12-03 12:46:24.664519+00	2026-12-03 12:46:24.664526+00	0	100000000	50000000	50000000
22222222-2222-2222-2222-222222222222	b0b00000-0000-0000-0000-000000000002	1500000	0	VND	ACTIVE	50000000	0	2026-12-04	2	2026-12-04 06:15:57.893169+00	2026-12-04 06:15:58.036861+00	0	100000000	50000000	50000000
55555555-5555-5555-5555-555555555555	e5555555-5555-5555-5555-555555555555	1150000	0	VND	ACTIVE	500000000	0	2026-12-04	4	2026-12-04 05:22:34.360907+00	2026-12-04 05:34:18.026426+00	0	100000000	50000000	50000000
70bfa254-2482-4536-bb22-27ade7be7690	a6a81609-fbc3-4f47-a060-ea377e164413	200000000	0	VND	ACTIVE	50000000	0	2026-12-04	1	2026-12-04 07:36:39.188767+00	2026-12-04 07:45:05.657351+00	0	100000000	50000000	50000000
\.


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: wallet_db_user
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: outbox_events outbox_events_pkey; Type: CONSTRAINT; Schema: public; Owner: wallet_db_user
--

ALTER TABLE ONLY public.outbox_events
    ADD CONSTRAINT outbox_events_pkey PRIMARY KEY (id);


--
-- Name: wallets wallets_pkey; Type: CONSTRAINT; Schema: public; Owner: wallet_db_user
--

ALTER TABLE ONLY public.wallets
    ADD CONSTRAINT wallets_pkey PRIMARY KEY (id);


--
-- Name: wallets wallets_user_id_key; Type: CONSTRAINT; Schema: public; Owner: wallet_db_user
--

ALTER TABLE ONLY public.wallets
    ADD CONSTRAINT wallets_user_id_key UNIQUE (user_id);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: wallet_db_user
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: idx_wallet_outbox_status_created; Type: INDEX; Schema: public; Owner: wallet_db_user
--

CREATE INDEX idx_wallet_outbox_status_created ON public.outbox_events USING btree (status, created_at);


--
-- Name: idx_wallets_status; Type: INDEX; Schema: public; Owner: wallet_db_user
--

CREATE INDEX idx_wallets_status ON public.wallets USING btree (status);


--
-- Name: idx_wallets_user_id; Type: INDEX; Schema: public; Owner: wallet_db_user
--

CREATE UNIQUE INDEX idx_wallets_user_id ON public.wallets USING btree (user_id);


--
-- Name: wallets trg_wallets_updated_at; Type: TRIGGER; Schema: public; Owner: wallet_db_user
--

CREATE TRIGGER trg_wallets_updated_at BEFORE UPDATE ON public.wallets FOR EACH ROW EXECUTE FUNCTION public.update_wallet_timestamp();


--
-- PostgreSQL database dump complete
--

\unrestrict nm4JG3NrIIMm8y1kKnhO3ZblUZKeluSVMwjLpjaaOxuvZRdRn3I6gpYPhgle4N5

--
-- Database "postgres" dump
--

--
-- PostgreSQL database dump
--

\restrict byuvePyHAvgqiYazoq6LmcUBvJAD3ywIgbQdBbEosUng1tRMXhXxrE0wkRSOViX

-- Dumped from database version 15.20
-- Dumped by pg_dump version 15.20

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

DROP DATABASE postgres;
--
-- Name: postgres; Type: DATABASE; Schema: -; Owner: wallet_db_user
--

CREATE DATABASE postgres WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE postgres OWNER TO wallet_db_user;

\unrestrict byuvePyHAvgqiYazoq6LmcUBvJAD3ywIgbQdBbEosUng1tRMXhXxrE0wkRSOViX
\connect postgres
\restrict byuvePyHAvgqiYazoq6LmcUBvJAD3ywIgbQdBbEosUng1tRMXhXxrE0wkRSOViX

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: DATABASE postgres; Type: COMMENT; Schema: -; Owner: wallet_db_user
--

COMMENT ON DATABASE postgres IS 'default administrative connection database';


--
-- PostgreSQL database dump complete
--

\unrestrict byuvePyHAvgqiYazoq6LmcUBvJAD3ywIgbQdBbEosUng1tRMXhXxrE0wkRSOViX

--
-- PostgreSQL database cluster dump complete
--

