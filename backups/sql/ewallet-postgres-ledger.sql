--
-- PostgreSQL database cluster dump
--

\restrict Nh5Ki0k7dgeFpkikqnbhAkEcr8djmA4d4fVFlUpgyRyjz4kihnCgnGKrm4Zj6sG

SET default_transaction_read_only = off;

SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;

--
-- Drop databases (except postgres and template1)
--

DROP DATABASE IF EXISTS ewallet_ledger_db;




--
-- Drop roles
--

DROP ROLE IF EXISTS ledger_app_user;


--
-- Roles
--

CREATE ROLE ledger_app_user;
ALTER ROLE ledger_app_user WITH SUPERUSER INHERIT CREATEROLE CREATEDB LOGIN REPLICATION BYPASSRLS PASSWORD 'SCRAM-SHA-256$4096:+3rvDdtnjXgLZ5AiOQEoJA==$f6qr1elNEaeV4Dk9mbNV8iQJEczimfCc69I+SerxoP4=:X29WUBajUyurf1s5KG1i0lbx3uIetkL1kCIoj096RBQ=';

--
-- User Configurations
--








\unrestrict Nh5Ki0k7dgeFpkikqnbhAkEcr8djmA4d4fVFlUpgyRyjz4kihnCgnGKrm4Zj6sG

--
-- Databases
--

--
-- Database "template1" dump
--

--
-- PostgreSQL database dump
--

\restrict Kwars54hfCL756AJBhKWfTccxbaOUlzdM6vhnekSMJdOcBdhUv9ArBgFcQiQ9bL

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
-- Name: template1; Type: DATABASE; Schema: -; Owner: ledger_app_user
--

CREATE DATABASE template1 WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE template1 OWNER TO ledger_app_user;

\unrestrict Kwars54hfCL756AJBhKWfTccxbaOUlzdM6vhnekSMJdOcBdhUv9ArBgFcQiQ9bL
\connect template1
\restrict Kwars54hfCL756AJBhKWfTccxbaOUlzdM6vhnekSMJdOcBdhUv9ArBgFcQiQ9bL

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
-- Name: DATABASE template1; Type: COMMENT; Schema: -; Owner: ledger_app_user
--

COMMENT ON DATABASE template1 IS 'default template for new databases';


--
-- Name: template1; Type: DATABASE PROPERTIES; Schema: -; Owner: ledger_app_user
--

ALTER DATABASE template1 IS_TEMPLATE = true;


\unrestrict Kwars54hfCL756AJBhKWfTccxbaOUlzdM6vhnekSMJdOcBdhUv9ArBgFcQiQ9bL
\connect template1
\restrict Kwars54hfCL756AJBhKWfTccxbaOUlzdM6vhnekSMJdOcBdhUv9ArBgFcQiQ9bL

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
-- Name: DATABASE template1; Type: ACL; Schema: -; Owner: ledger_app_user
--

REVOKE CONNECT,TEMPORARY ON DATABASE template1 FROM PUBLIC;
GRANT CONNECT ON DATABASE template1 TO PUBLIC;


--
-- PostgreSQL database dump complete
--

\unrestrict Kwars54hfCL756AJBhKWfTccxbaOUlzdM6vhnekSMJdOcBdhUv9ArBgFcQiQ9bL

--
-- Database "ewallet_ledger_db" dump
--

--
-- PostgreSQL database dump
--

\restrict qykyTGzxzuCWQLs6Rd7bHJJ7mI4vMPqJXN4hMKgl6HvT04WvPKnUhnVKUsd3Kn8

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
-- Name: ewallet_ledger_db; Type: DATABASE; Schema: -; Owner: ledger_app_user
--

CREATE DATABASE ewallet_ledger_db WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE ewallet_ledger_db OWNER TO ledger_app_user;

\unrestrict qykyTGzxzuCWQLs6Rd7bHJJ7mI4vMPqJXN4hMKgl6HvT04WvPKnUhnVKUsd3Kn8
\connect ewallet_ledger_db
\restrict qykyTGzxzuCWQLs6Rd7bHJJ7mI4vMPqJXN4hMKgl6HvT04WvPKnUhnVKUsd3Kn8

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
-- Name: recalculate_account_balance(); Type: FUNCTION; Schema: public; Owner: ledger_app_user
--

CREATE FUNCTION public.recalculate_account_balance() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
    account_type VARCHAR;
BEGIN
    SELECT type INTO account_type FROM ledger_accounts WHERE id = NEW.account_id;
    IF account_type IS NULL THEN
        RAISE EXCEPTION 'Ledger account % not found', NEW.account_id;
    END IF;

    IF account_type IN ('ASSET', 'EXPENSE') THEN
        UPDATE ledger_accounts
        SET balance = balance + (CASE WHEN NEW.side = 'DEBIT' THEN NEW.amount ELSE -NEW.amount END)
        WHERE id = NEW.account_id;
    ELSE
        UPDATE ledger_accounts
        SET balance = balance + (CASE WHEN NEW.side = 'CREDIT' THEN NEW.amount ELSE -NEW.amount END)
        WHERE id = NEW.account_id;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.recalculate_account_balance() OWNER TO ledger_app_user;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: ledger_app_user
--

CREATE TABLE public.audit_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    event_type character varying(50) NOT NULL,
    entity_type character varying(50) NOT NULL,
    entity_id character varying(36) NOT NULL,
    description text,
    performed_by character varying(36) DEFAULT 'LEDGER_SERVICE'::character varying,
    performed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    detail_json jsonb DEFAULT '{}'::jsonb,
    service_name character varying(80) DEFAULT 'ledger-service'::character varying NOT NULL,
    actor_role character varying(80),
    branch_id character varying(80),
    correlation_id character varying(120),
    client_ip character varying(64),
    device_id character varying(160),
    reason text
);


ALTER TABLE public.audit_logs OWNER TO ledger_app_user;

--
-- Name: eod_batches; Type: TABLE; Schema: public; Owner: ledger_app_user
--

CREATE TABLE public.eod_batches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    batch_id character varying(64) NOT NULL,
    value_date date NOT NULL,
    next_value_date date NOT NULL,
    total_debit numeric(19,2) NOT NULL,
    total_credit numeric(19,2) NOT NULL,
    delta numeric(19,2) DEFAULT 0 NOT NULL,
    is_balanced boolean NOT NULL,
    total_entries bigint NOT NULL,
    total_postings bigint NOT NULL,
    checksum_passed boolean DEFAULT true NOT NULL,
    corrupted_accounts integer DEFAULT 0 NOT NULL,
    maker_checker_pending integer DEFAULT 0 NOT NULL,
    outbox_pending integer DEFAULT 0 NOT NULL,
    status character varying(30) NOT NULL,
    executed_by character varying(64) NOT NULL,
    notes text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.eod_batches OWNER TO ledger_app_user;

--
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: ledger_app_user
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


ALTER TABLE public.flyway_schema_history OWNER TO ledger_app_user;

--
-- Name: journal_entries; Type: TABLE; Schema: public; Owner: ledger_app_user
--

CREATE TABLE public.journal_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    transaction_id character varying(36) NOT NULL,
    entry_number bigint NOT NULL,
    entry_date date DEFAULT CURRENT_DATE NOT NULL,
    description text NOT NULL,
    reference_number character varying(64),
    status character varying(20) DEFAULT 'POSTED'::character varying NOT NULL,
    reversal_of uuid,
    metadata_json jsonb DEFAULT '{}'::jsonb,
    posted_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT journal_entries_status_check CHECK (((status)::text = ANY ((ARRAY['POSTED'::character varying, 'REVERSAL'::character varying])::text[])))
);


ALTER TABLE public.journal_entries OWNER TO ledger_app_user;

--
-- Name: journal_entries_entry_number_seq; Type: SEQUENCE; Schema: public; Owner: ledger_app_user
--

CREATE SEQUENCE public.journal_entries_entry_number_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.journal_entries_entry_number_seq OWNER TO ledger_app_user;

--
-- Name: journal_entries_entry_number_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: ledger_app_user
--

ALTER SEQUENCE public.journal_entries_entry_number_seq OWNED BY public.journal_entries.entry_number;


--
-- Name: ledger_accounts; Type: TABLE; Schema: public; Owner: ledger_app_user
--

CREATE TABLE public.ledger_accounts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code character varying(100) NOT NULL,
    name character varying(255) NOT NULL,
    type character varying(20) NOT NULL,
    parent_id uuid,
    balance numeric(19,2) DEFAULT 0 NOT NULL,
    currency character varying(3) DEFAULT 'VND'::character varying NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    description text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT ledger_accounts_currency_check CHECK (((currency)::text ~ '^[A-Z]{3}$'::text)),
    CONSTRAINT ledger_accounts_type_check CHECK (((type)::text = ANY ((ARRAY['ASSET'::character varying, 'LIABILITY'::character varying, 'EQUITY'::character varying, 'REVENUE'::character varying, 'EXPENSE'::character varying])::text[])))
);


ALTER TABLE public.ledger_accounts OWNER TO ledger_app_user;

--
-- Name: ledger_postings; Type: TABLE; Schema: public; Owner: ledger_app_user
--

CREATE TABLE public.ledger_postings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    journal_entry_id uuid NOT NULL,
    account_id uuid NOT NULL,
    side character varying(10) NOT NULL,
    amount numeric(19,2) NOT NULL,
    currency character varying(3) DEFAULT 'VND'::character varying NOT NULL,
    description text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT ledger_postings_amount_check CHECK ((amount > (0)::numeric)),
    CONSTRAINT ledger_postings_currency_check CHECK (((currency)::text ~ '^[A-Z]{3}$'::text)),
    CONSTRAINT ledger_postings_side_check CHECK (((side)::text = ANY ((ARRAY['DEBIT'::character varying, 'CREDIT'::character varying])::text[])))
);


ALTER TABLE public.ledger_postings OWNER TO ledger_app_user;

--
-- Name: journal_entries entry_number; Type: DEFAULT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.journal_entries ALTER COLUMN entry_number SET DEFAULT nextval('public.journal_entries_entry_number_seq'::regclass);


--
-- Data for Name: audit_logs; Type: TABLE DATA; Schema: public; Owner: ledger_app_user
--

COPY public.audit_logs (id, event_type, entity_type, entity_id, description, performed_by, performed_at, detail_json, service_name, actor_role, branch_id, correlation_id, client_ip, device_id, reason) FROM stdin;
1f2d9a08-5721-4388-9a89-81e48f26566b	USER_REGISTERED	USER	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	identity-service: USER_REGISTERED	\N	2026-11-26 10:34:48.488197	{}	identity-service	\N	\N	\N	\N	\N	\N
e601604f-648b-4b5c-b68f-6fe6748303b0	WALLET_BALANCE_CHANGED	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-26 10:40:08.334648	{}	wallet-service	\N	\N	DEP-1795689607005-649	\N	\N	\N
686c2c8f-6373-4597-8de7-46286a1e10a3	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795689607005-649	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-26 10:40:08.557977	{}	payment-service	\N	\N	\N	\N	\N	\N
c0d15ac4-77e0-4d36-b488-b1790d4058b6	NOTIFICATION_CREATED	NOTIFICATION	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	notification-service: NOTIFICATION_CREATED	\N	2026-11-26 10:40:08.604085	{}	notification-service	\N	\N	DEP-1795689607005-649	\N	\N	\N
1e456cf0-116d-4105-9e16-0d6821965657	TransactionCompletedEvent	PAYMENT	DEP-1795689607005-649	payment-service: TransactionCompletedEvent	\N	2026-11-26 10:40:08.767704	{}	payment-service	\N	\N	\N	\N	\N	\N
a9a2324d-5b0c-4763-80d4-a67d197181f4	WALLET_BALANCE_CHANGED	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-26 10:41:36.972612	{}	wallet-service	\N	\N	DEP-1795689696953-985	\N	\N	\N
8346e65a-ccb2-4a74-b8cc-375af46d862f	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795689696953-985	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-26 10:41:36.983492	{}	payment-service	\N	\N	\N	\N	\N	\N
99525a71-a9b5-4eb8-90bb-879cbfcb1117	NOTIFICATION_CREATED	NOTIFICATION	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	notification-service: NOTIFICATION_CREATED	\N	2026-11-26 10:41:36.997822	{}	notification-service	\N	\N	DEP-1795689696953-985	\N	\N	\N
3e3280db-40f4-4412-8f83-b4f89d10071a	TransactionCompletedEvent	PAYMENT	DEP-1795689696953-985	payment-service: TransactionCompletedEvent	\N	2026-11-26 10:41:37.003568	{}	payment-service	\N	\N	\N	\N	\N	\N
3cf25bd4-23ef-4b0a-b3e2-42607b0e32a4	WALLET_BALANCE_CHANGED	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 04:14:33.694545	{}	wallet-service	\N	\N	LN_DISB_LN-1795689535727	\N	\N	\N
fe5e2127-c25e-41a6-8854-bd61764269dc	NOTIFICATION_CREATED	NOTIFICATION	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 04:14:35.008719	{}	notification-service	\N	\N	LN_DISB_LN-1795689535727	\N	\N	\N
81afd8d9-b052-4d2d-8d0f-a1a75c5400da	USER_REGISTERED	USER	d0367cbe-17f2-4eea-9f3c-44ceb384318b	identity-service: USER_REGISTERED	\N	2026-11-27 04:21:54.465407	{}	identity-service	\N	\N	\N	\N	\N	\N
16d3d5a4-c9c6-4406-a23b-74114deb07cb	TransactionInitiatedEvent	PAYMENT	f316d6c4-df91-47a0-b657-d058fab27092	payment-service: TransactionInitiatedEvent	\N	2026-11-27 05:28:11.809704	{}	payment-service	\N	\N	\N	\N	\N	\N
6e62a465-4062-49d9-907e-760883239d6a	WALLET_BALANCE_CHANGED	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 05:28:12.700464	{}	wallet-service	\N	\N	f316d6c4-df91-47a0-b657-d058fab27092	\N	\N	\N
53cee200-3f71-4112-8eaf-6c33f6ba757b	WALLET_BALANCE_CHANGED	WALLET	092f2a19-3a29-472f-a339-389553f8ab63	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 05:28:12.820579	{}	wallet-service	\N	\N	f316d6c4-df91-47a0-b657-d058fab27092	\N	\N	\N
1bb4b8d3-a0df-440e-b140-2a7ca94242c3	TransactionCompletedEvent	PAYMENT	f316d6c4-df91-47a0-b657-d058fab27092	payment-service: TransactionCompletedEvent	\N	2026-11-27 05:28:12.940536	{}	payment-service	\N	\N	\N	\N	\N	\N
d0fb667a-6396-4ff4-be6f-7521e372730d	NOTIFICATION_CREATED	NOTIFICATION	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 05:28:12.921156	{}	notification-service	\N	\N	f316d6c4-df91-47a0-b657-d058fab27092	\N	\N	\N
bcd6ad3b-31bf-429b-8875-8f66d38cb164	NOTIFICATION_CREATED	NOTIFICATION	d0367cbe-17f2-4eea-9f3c-44ceb384318b	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 05:28:13.812136	{}	notification-service	\N	\N	f316d6c4-df91-47a0-b657-d058fab27092	\N	\N	\N
ecb6b5d8-1d11-4101-8eb2-bd9ff1b18f12	TransactionInitiatedEvent	PAYMENT	c253a04d-522f-4f74-8fd4-e2d33f85144d	payment-service: TransactionInitiatedEvent	\N	2026-11-27 05:52:56.822992	{}	payment-service	\N	\N	\N	\N	\N	\N
67ed620d-b9a1-4815-8eaf-dbff7d56778c	WALLET_BALANCE_CHANGED	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 05:52:57.341058	{}	wallet-service	\N	\N	c253a04d-522f-4f74-8fd4-e2d33f85144d	\N	\N	\N
26b58542-76e7-4f6a-acad-dda895cd18dc	WALLET_BALANCE_CHANGED	WALLET	092f2a19-3a29-472f-a339-389553f8ab63	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 05:52:57.450655	{}	wallet-service	\N	\N	c253a04d-522f-4f74-8fd4-e2d33f85144d	\N	\N	\N
6382cdbb-3577-4a03-9721-123323632788	NOTIFICATION_CREATED	NOTIFICATION	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 05:52:57.55603	{}	notification-service	\N	\N	c253a04d-522f-4f74-8fd4-e2d33f85144d	\N	\N	\N
d1ebc21a-9660-48c6-9075-31a97c048cb6	TransactionCompletedEvent	PAYMENT	c253a04d-522f-4f74-8fd4-e2d33f85144d	payment-service: TransactionCompletedEvent	\N	2026-11-27 05:52:57.956709	{}	payment-service	\N	\N	\N	\N	\N	\N
634f9e57-39a1-4fc0-a06f-62158b8e83f2	NOTIFICATION_CREATED	NOTIFICATION	d0367cbe-17f2-4eea-9f3c-44ceb384318b	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 05:52:58.47914	{}	notification-service	\N	\N	c253a04d-522f-4f74-8fd4-e2d33f85144d	\N	\N	\N
dc2e5e28-a874-401a-b4ce-29b6593b1f26	WALLET_BALANCE_CHANGED	WALLET	092f2a19-3a29-472f-a339-389553f8ab63	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:10:06.979908	{}	wallet-service	\N	\N	CLOSE-092f2a19-3a29-472f-a339-389553f8ab63	\N	\N	\N
ef834f81-c758-4708-88eb-2d55efc4364b	USER_REGISTERED	USER	53c900f0-45e0-4207-967e-767ad993c8d8	identity-service: USER_REGISTERED	\N	2026-11-27 07:14:57.489871	{}	identity-service	\N	\N	\N	\N	\N	\N
1e23156a-d822-49c1-ba9a-7c515637698f	USER_REGISTERED	USER	962c4b9c-17fb-4265-838c-142bdc628d92	identity-service: USER_REGISTERED	\N	2026-11-27 07:15:04.316962	{}	identity-service	\N	\N	\N	\N	\N	\N
a87d70f1-04dc-4c4f-877c-742650711171	USER_REGISTERED	USER	1892d11a-adb8-4bee-b3a1-a9dfab0a7f03	identity-service: USER_REGISTERED	\N	2026-11-27 07:17:42.990261	{}	identity-service	\N	\N	\N	\N	\N	\N
2141a23b-ed52-40ca-a0c5-aaf7d0496a9c	WALLET_BALANCE_CHANGED	WALLET	092f2a19-3a29-472f-a339-389553f8ab63	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:23:00.046426	{}	wallet-service	\N	\N	cbb1c7a7-6d0b-3ed0-a01d-3ae109e43a03	\N	\N	\N
caf5fefa-2bbe-4b34-9604-2223e065a025	WALLET_BALANCE_CHANGED	WALLET	092f2a19-3a29-472f-a339-389553f8ab63	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:24:50.448692	{}	wallet-service	\N	\N	cbb1c7a7-6d0b-3ed0-a01d-3ae109e43a03	\N	\N	\N
f21ba0ad-2de1-4b38-ab57-4081d1a547b1	USER_REGISTERED	USER	61a84f97-e488-489b-94fb-5729d44ba2a7	identity-service: USER_REGISTERED	\N	2026-11-27 07:28:12.433763	{}	identity-service	\N	\N	\N	\N	\N	\N
40016560-de26-4464-949b-3dba7b866d28	WALLET_BALANCE_CHANGED	WALLET	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:38:07.68668	{}	wallet-service	\N	\N	349280a2-f657-394f-93f9-749215be7d78	\N	\N	\N
868d2a97-74fb-4946-aae5-a33fb58110b9	USER_REGISTERED	USER	7854faf9-eb1c-4a85-b283-fba5ef49927c	identity-service: USER_REGISTERED	\N	2026-11-27 07:43:45.277295	{}	identity-service	\N	\N	\N	\N	\N	\N
75c6cf3b-d6f6-48e1-a09e-a2e6ff4c772a	USER_REGISTERED	USER	4c593659-5b96-470e-9198-35b39e60cf07	identity-service: USER_REGISTERED	\N	2026-11-27 07:56:22.851912	{}	identity-service	\N	\N	\N	\N	\N	\N
1a76aea4-58c8-45dc-9bbb-18b5f8a8b3bf	WALLET_BALANCE_CHANGED	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:58:10.39455	{}	wallet-service	\N	\N	DEP-1795766290264-448	\N	\N	\N
6ca1eda4-07a6-4f5f-9f71-73fc8f94ab79	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795766290264-448	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-27 07:58:10.560689	{}	payment-service	\N	\N	\N	\N	\N	\N
1abd2535-a860-4f2d-93db-441443679ec5	NOTIFICATION_CREATED	NOTIFICATION	4c593659-5b96-470e-9198-35b39e60cf07	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 07:58:10.552394	{}	notification-service	\N	\N	DEP-1795766290264-448	\N	\N	\N
6905378e-b526-420e-8740-770a82404492	TransactionCompletedEvent	PAYMENT	DEP-1795766290264-448	payment-service: TransactionCompletedEvent	\N	2026-11-27 07:58:11.094567	{}	payment-service	\N	\N	\N	\N	\N	\N
f8f0611e-8c2b-4cd1-bbfe-6b7c6dbd89c3	WALLET_BALANCE_CHANGED	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:58:59.484875	{}	wallet-service	\N	\N	DEP-1795766328783-978	\N	\N	\N
e4b291c2-151b-404d-becb-b16aa0fe431b	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795766328783-978	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-27 07:58:59.493749	{}	payment-service	\N	\N	\N	\N	\N	\N
83a75209-1e5b-4c87-a840-94820ec4e8d4	NOTIFICATION_CREATED	NOTIFICATION	4c593659-5b96-470e-9198-35b39e60cf07	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 07:58:59.495499	{}	notification-service	\N	\N	DEP-1795766328783-978	\N	\N	\N
0bd14f9a-efa2-4e99-bef4-27686792a9dd	TransactionCompletedEvent	PAYMENT	DEP-1795766328783-978	payment-service: TransactionCompletedEvent	\N	2026-11-27 07:58:59.707493	{}	payment-service	\N	\N	\N	\N	\N	\N
8b3f36be-6dbb-493b-bd02-c0a60e3047ea	WALLET_BALANCE_CHANGED	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 07:59:06.446107	{}	wallet-service	\N	\N	8518292f-b598-4644-a82e-c80388ae5d39	\N	\N	\N
08a920b6-d7a4-42f5-aee0-fd2680a5c423	NOTIFICATION_CREATED	NOTIFICATION	4c593659-5b96-470e-9198-35b39e60cf07	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 07:59:06.458535	{}	notification-service	\N	\N	8518292f-b598-4644-a82e-c80388ae5d39	\N	\N	\N
d702be4e-c94a-4d88-b9c8-456d0003ab40	WALLET_BALANCE_CHANGED	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 08:06:47.147201	{}	wallet-service	\N	\N	8e518981-bf72-47ac-ac81-676d517017af	\N	\N	\N
4bda0f94-fe96-400c-8034-ed98ec7c66e2	NOTIFICATION_CREATED	NOTIFICATION	4c593659-5b96-470e-9198-35b39e60cf07	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 08:06:47.169875	{}	notification-service	\N	\N	8e518981-bf72-47ac-ac81-676d517017af	\N	\N	\N
f7f62692-f288-4c58-a71d-4d928729ba80	WALLET_BALANCE_CHANGED	WALLET	67b93b63-179c-4a5e-8532-a7cfbbb4baab	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 08:06:47.176826	{}	wallet-service	\N	\N	8e518981-bf72-47ac-ac81-676d517017af	\N	\N	\N
9cb956ec-729f-4cad-8419-122398d5b990	NOTIFICATION_CREATED	NOTIFICATION	7854faf9-eb1c-4a85-b283-fba5ef49927c	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 08:06:47.530927	{}	notification-service	\N	\N	8e518981-bf72-47ac-ac81-676d517017af	\N	\N	\N
feccb115-80ac-404f-a6b2-856606a0d5cf	TransactionInitiatedEvent	PAYMENT	8e518981-bf72-47ac-ac81-676d517017af	payment-service: TransactionInitiatedEvent	\N	2026-11-27 08:06:47.560285	{}	payment-service	\N	\N	\N	\N	\N	\N
1b78e5bb-9e25-4575-bd57-4914b1247b21	TransactionCompletedEvent	PAYMENT	8e518981-bf72-47ac-ac81-676d517017af	payment-service: TransactionCompletedEvent	\N	2026-11-27 08:06:47.565936	{}	payment-service	\N	\N	\N	\N	\N	\N
20308040-3e55-4a39-9d93-110fc1e35ec9	TransactionInitiatedEvent	PAYMENT	c2f85e7c-a555-4b11-a9a7-819aacff075a	payment-service: TransactionInitiatedEvent	\N	2026-11-27 08:12:18.327356	{}	payment-service	\N	\N	\N	\N	\N	\N
a34cd220-08c7-4377-80b2-70d3a8f27400	WALLET_BALANCE_CHANGED	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 08:12:18.63409	{}	wallet-service	\N	\N	c2f85e7c-a555-4b11-a9a7-819aacff075a	\N	\N	\N
a8301e28-e080-416d-b300-4a1dc7f1eaf4	NOTIFICATION_CREATED	NOTIFICATION	4c593659-5b96-470e-9198-35b39e60cf07	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 08:12:18.683778	{}	notification-service	\N	\N	c2f85e7c-a555-4b11-a9a7-819aacff075a	\N	\N	\N
b72dcb62-4d25-458a-add9-da08727f8c71	WALLET_BALANCE_CHANGED	WALLET	f1c61588-fe48-4103-a550-d1b84b642777	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-27 08:12:18.726083	{}	wallet-service	\N	\N	c2f85e7c-a555-4b11-a9a7-819aacff075a	\N	\N	\N
c175b473-ac08-4c6f-a57d-88dd7a48ec39	TransactionCompletedEvent	PAYMENT	c2f85e7c-a555-4b11-a9a7-819aacff075a	payment-service: TransactionCompletedEvent	\N	2026-11-27 08:12:18.864541	{}	payment-service	\N	\N	\N	\N	\N	\N
cad763cb-f1b7-463c-ab12-1e6d50578bf0	NOTIFICATION_CREATED	NOTIFICATION	962c4b9c-17fb-4265-838c-142bdc628d92	notification-service: NOTIFICATION_CREATED	\N	2026-11-27 08:12:19.180183	{}	notification-service	\N	\N	c2f85e7c-a555-4b11-a9a7-819aacff075a	\N	\N	\N
b2d1a651-1a91-4045-ab75-8525647bcaf7	USER_REGISTERED	USER	e588d868-7216-4666-baaf-cf09de8dd734	identity-service: USER_REGISTERED	\N	2026-11-28 01:54:10.736375	{}	identity-service	\N	\N	\N	\N	\N	\N
c2c6347d-568b-486d-9e38-f2aa6ea6b98c	USER_REGISTERED	USER	aef115f2-7f96-4ff5-ab75-7364b448f805	identity-service: USER_REGISTERED	\N	2026-11-28 01:54:11.620589	{}	identity-service	\N	\N	\N	\N	\N	\N
c7b4f4a0-dc1e-4a36-96a9-d3f725c22ce2	TransactionInitiatedEvent	PAYMENT	b0c86631-cbcc-4325-b14f-1458f7f64e34	payment-service: TransactionInitiatedEvent	\N	2026-11-28 01:54:13.681185	{}	payment-service	\N	\N	\N	\N	\N	\N
771b7a75-faa2-4edd-8c84-49c0ec4a2066	TransactionFailedEvent	PAYMENT	b0c86631-cbcc-4325-b14f-1458f7f64e34	payment-service: TransactionFailedEvent	\N	2026-11-28 01:54:14.213891	{}	payment-service	\N	\N	\N	\N	\N	\N
9c42fb24-9084-48b2-a49c-10e08cced35f	TransactionInitiatedEvent	PAYMENT	c0e9b0f2-72d9-494e-b000-eda778e1c3ac	payment-service: TransactionInitiatedEvent	\N	2026-11-28 01:54:14.221572	{}	payment-service	\N	\N	\N	\N	\N	\N
e6ba0919-389e-44c2-87c0-4b70a562f1c3	TransactionFailedEvent	PAYMENT	c0e9b0f2-72d9-494e-b000-eda778e1c3ac	payment-service: TransactionFailedEvent	\N	2026-11-28 01:54:14.229486	{}	payment-service	\N	\N	\N	\N	\N	\N
f008a6b6-fddc-43dc-b766-a60024ce10a8	TransactionInitiatedEvent	PAYMENT	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	payment-service: TransactionInitiatedEvent	\N	2026-11-28 01:55:07.839615	{}	payment-service	\N	\N	\N	\N	\N	\N
f781b15c-6700-4c5d-a3fe-ecf870b57ad3	WALLET_BALANCE_CHANGED	WALLET	67b93b63-179c-4a5e-8532-a7cfbbb4baab	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 01:55:08.075248	{}	wallet-service	\N	\N	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	\N	\N	\N
d33f8bdf-e342-49da-b562-47253bada9d9	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 01:55:08.150746	{}	wallet-service	\N	\N	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	\N	\N	\N
b2a6fe6d-3f34-4680-9553-2f16b6e58ee1	TransactionCompletedEvent	PAYMENT	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	payment-service: TransactionCompletedEvent	\N	2026-11-28 01:55:08.347273	{}	payment-service	\N	\N	\N	\N	\N	\N
2b722cfa-0796-49e2-98e2-b54e7f2a3256	NOTIFICATION_CREATED	NOTIFICATION	7854faf9-eb1c-4a85-b283-fba5ef49927c	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 01:55:08.347477	{}	notification-service	\N	\N	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	\N	\N	\N
1a8105cb-9254-4db2-9451-cee5b8d1f7cd	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 01:55:09.647614	{}	notification-service	\N	\N	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	\N	\N	\N
923d0b13-797b-47e6-a942-f4d817fe5c3f	WALLET_BALANCE_CHANGED	WALLET	67b93b63-179c-4a5e-8532-a7cfbbb4baab	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 02:19:14.333894	{}	wallet-service	\N	\N	DEP-1795832346740-482	\N	\N	\N
9e4360b4-7700-456a-b391-498677bc131a	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795832346740-482	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-28 02:19:14.36458	{}	payment-service	\N	\N	\N	\N	\N	\N
9ded3b1c-6206-4dbe-b231-91d54c24ddc6	NOTIFICATION_CREATED	NOTIFICATION	7854faf9-eb1c-4a85-b283-fba5ef49927c	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 02:19:14.391776	{}	notification-service	\N	\N	DEP-1795832346740-482	\N	\N	\N
63cc4c38-9763-45ba-a1d3-929eb44de876	TransactionCompletedEvent	PAYMENT	DEP-1795832346740-482	payment-service: TransactionCompletedEvent	\N	2026-11-28 02:19:14.813043	{}	payment-service	\N	\N	\N	\N	\N	\N
0876dc49-11e0-4d46-aeed-2ef4422a7e41	WALLET_BALANCE_CHANGED	WALLET	9bb51c1e-6a50-4a82-a2fe-b8383937974c	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 02:43:41.598581	{}	wallet-service	\N	\N	9fee1168-31d5-38be-85da-5c84140edc24	\N	\N	\N
6a19c7a5-101d-44be-a8df-817333025103	WALLET_BALANCE_CHANGED	WALLET	67b93b63-179c-4a5e-8532-a7cfbbb4baab	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 02:43:45.61413	{}	wallet-service	\N	\N	ead8c974-bf50-3bce-bcca-53cd81efc0f1	\N	\N	\N
3c99d6f9-fb8d-4246-9e0f-8fc68ec4244c	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 07:30:40.796431	{}	wallet-service	\N	\N	DEP-1795851038709-580	\N	\N	\N
73acebc0-6f11-4135-b124-022f1a005815	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795851038709-580	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-28 07:30:41.146299	{}	payment-service	\N	\N	\N	\N	\N	\N
d73a96d7-40a0-4a33-a45e-7317a11360a1	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 07:30:41.301811	{}	notification-service	\N	\N	DEP-1795851038709-580	\N	\N	\N
6efcf202-5e7d-4d97-bcf1-5fb297189e96	TransactionCompletedEvent	PAYMENT	DEP-1795851038709-580	payment-service: TransactionCompletedEvent	\N	2026-11-28 07:30:41.566516	{}	payment-service	\N	\N	\N	\N	\N	\N
1eaadd92-b00e-4aea-8661-6b95668d00c9	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 07:38:02.764764	{}	wallet-service	\N	\N	DEP-1795851458182-122	\N	\N	\N
459e8789-c4a5-4ad5-a0a3-3af22f1e4f3a	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795851458182-122	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-28 07:38:02.790303	{}	payment-service	\N	\N	\N	\N	\N	\N
3723a5b0-0d57-4b98-bee2-c824104faaa4	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 07:38:02.788267	{}	notification-service	\N	\N	DEP-1795851458182-122	\N	\N	\N
49e3c4ff-66df-4df7-b02f-5a18ec509781	TransactionCompletedEvent	PAYMENT	DEP-1795851458182-122	payment-service: TransactionCompletedEvent	\N	2026-11-28 07:38:03.210084	{}	payment-service	\N	\N	\N	\N	\N	\N
538d2341-6177-4604-85cf-6d8c5778ffef	WALLET_BALANCE_CHANGED	WALLET	f1c61588-fe48-4103-a550-d1b84b642777	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 08:00:09.409682	{}	wallet-service	\N	\N	2a820ccd-db17-4f70-a163-48f78455d014	\N	\N	\N
c0e308d8-15ce-45b9-ba4b-6e827e7093f3	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 08:00:09.456986	{}	wallet-service	\N	\N	2a820ccd-db17-4f70-a163-48f78455d014	\N	\N	\N
fe3aad79-7d5f-4985-9005-efacd0de79b5	NOTIFICATION_CREATED	NOTIFICATION	962c4b9c-17fb-4265-838c-142bdc628d92	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 08:00:09.464165	{}	notification-service	\N	\N	2a820ccd-db17-4f70-a163-48f78455d014	\N	\N	\N
c8f101ef-976e-4632-aaf9-8c2c46378b4a	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 08:00:09.514021	{}	notification-service	\N	\N	2a820ccd-db17-4f70-a163-48f78455d014	\N	\N	\N
fbd839e5-5dd7-47c6-be5d-79e21ad87837	TransactionInitiatedEvent	PAYMENT	2a820ccd-db17-4f70-a163-48f78455d014	payment-service: TransactionInitiatedEvent	\N	2026-11-28 08:00:09.589693	{}	payment-service	\N	\N	\N	\N	\N	\N
4c99b00e-5f68-4f95-8dbf-0d9c68206da6	TransactionCompletedEvent	PAYMENT	2a820ccd-db17-4f70-a163-48f78455d014	payment-service: TransactionCompletedEvent	\N	2026-11-28 08:00:09.600706	{}	payment-service	\N	\N	\N	\N	\N	\N
bdf9eee9-0a69-4c4d-83d6-e214a3d81b68	USER_REGISTERED	USER	48e206f3-9b4a-492b-9afe-b089b27ee83c	identity-service: USER_REGISTERED	\N	2026-11-28 12:32:48.256565	{}	identity-service	\N	\N	\N	\N	\N	\N
f1fc13cc-f4ed-4a8c-834c-7d4213daa082	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 12:37:42.770573	{}	wallet-service	\N	\N	DEP-1795869459297-568	\N	\N	\N
d903325b-ee8c-401c-8981-92c6e83b6da1	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795869459297-568	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-28 12:37:43.060764	{}	payment-service	\N	\N	\N	\N	\N	\N
2e5de3a1-6443-4315-9aae-5c9cda86f910	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 12:37:43.210803	{}	notification-service	\N	\N	DEP-1795869459297-568	\N	\N	\N
9194a4cf-718c-4add-ae9d-398a55f00f1d	TransactionCompletedEvent	PAYMENT	DEP-1795869459297-568	payment-service: TransactionCompletedEvent	\N	2026-11-28 12:37:43.419001	{}	payment-service	\N	\N	\N	\N	\N	\N
872e028c-03fd-4dee-814d-de4fa432b5b7	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 12:37:59.231886	{}	wallet-service	\N	\N	DEP-1795869479208-639	\N	\N	\N
3e6762b6-2c94-4d6c-9650-0518ca606501	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 12:37:59.253031	{}	notification-service	\N	\N	DEP-1795869479208-639	\N	\N	\N
d557075c-28bf-4ed4-b168-9c9d47456441	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1795869479208-639	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-28 12:37:59.250861	{}	payment-service	\N	\N	\N	\N	\N	\N
8df1ba6b-1dc1-49be-9c36-d60011212505	TransactionCompletedEvent	PAYMENT	DEP-1795869479208-639	payment-service: TransactionCompletedEvent	\N	2026-11-28 12:37:59.524929	{}	payment-service	\N	\N	\N	\N	\N	\N
ed79088d-ae5f-44f9-9d88-8953134c1d5e	USER_REGISTERED	USER	3c17841d-4128-4941-bff3-224e43f82845	identity-service: USER_REGISTERED	\N	2026-11-28 13:01:42.620722	{}	identity-service	\N	\N	\N	\N	\N	\N
22601e73-1e63-4fff-b9df-25aad9413bb1	USER_REGISTERED	USER	8c8e1cd9-6519-4bbb-b594-bb2c9580662a	identity-service: USER_REGISTERED	\N	2026-11-28 13:01:42.969443	{}	identity-service	\N	\N	\N	\N	\N	\N
7e00bd09-8af0-4535-ada0-cba92f1ad9cc	TransactionInitiatedEvent	PAYMENT	734b4849-4ca7-45a2-8f2d-50a60b13393e	payment-service: TransactionInitiatedEvent	\N	2026-11-28 13:01:44.194547	{}	payment-service	\N	\N	\N	\N	\N	\N
0a1a5fe9-33f9-4bc5-83bf-7903831357ca	TransactionFailedEvent	PAYMENT	734b4849-4ca7-45a2-8f2d-50a60b13393e	payment-service: TransactionFailedEvent	\N	2026-11-28 13:01:44.428122	{}	payment-service	\N	\N	\N	\N	\N	\N
92cd48bf-0d6e-4988-a2fa-0f2e67166fbb	TransactionInitiatedEvent	PAYMENT	ed7eb434-b605-4b5c-bd37-a5443fec6355	payment-service: TransactionInitiatedEvent	\N	2026-11-28 13:01:45.11064	{}	payment-service	\N	\N	\N	\N	\N	\N
77fd4ce4-8db0-4cf8-acf5-dcdb9c620aa3	TransactionFailedEvent	PAYMENT	ed7eb434-b605-4b5c-bd37-a5443fec6355	payment-service: TransactionFailedEvent	\N	2026-11-28 13:01:45.285679	{}	payment-service	\N	\N	\N	\N	\N	\N
f342ac0f-1374-46d0-89d8-6dc831c3bc82	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:01:56.590538	{}	wallet-service	\N	\N	6dfe1400-1e91-4179-863b-04838f16b226	\N	\N	\N
55d9504c-ba80-4fb7-bfd3-63e56976b41f	TransactionCompletedEvent	PAYMENT	6dfe1400-1e91-4179-863b-04838f16b226	payment-service: TransactionCompletedEvent	\N	2026-11-28 13:01:56.726214	{}	payment-service	\N	\N	\N	\N	\N	\N
a2e6fa02-07b8-4878-b321-bb96b4c191e1	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:01:56.721823	{}	notification-service	\N	\N	6dfe1400-1e91-4179-863b-04838f16b226	\N	\N	\N
e772ac7a-7ea0-49ea-951d-dcdbe5ec01a8	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:01:57.700901	{}	wallet-service	\N	\N	56bb8359-752d-404e-b5cb-02f281c83b21	\N	\N	\N
e324d6d7-36ed-4d33-a0a0-7ade508dcc08	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:01:57.732396	{}	notification-service	\N	\N	56bb8359-752d-404e-b5cb-02f281c83b21	\N	\N	\N
773b843a-6c4e-4005-9869-71517c9c70a3	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:01:57.85096	{}	wallet-service	\N	\N	9e45d5e4-5eba-4860-baf0-0bc941b28416	\N	\N	\N
29d6eadd-f91d-4319-b4b1-155a8887d9fe	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:01:57.934714	{}	notification-service	\N	\N	9e45d5e4-5eba-4860-baf0-0bc941b28416	\N	\N	\N
296175ae-25b8-41c9-aaad-fd5427da95d8	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:01:59.801108	{}	wallet-service	\N	\N	SAV_OPN_4cbfd2051d254066bf91	\N	\N	\N
f2c24193-1259-44e7-8eb9-6ed70c9d6859	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:01:59.872335	{}	notification-service	\N	\N	SAV_OPN_4cbfd2051d254066bf91	\N	\N	\N
95350713-adb8-481f-ac0d-a285b299fd04	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:02:00.493559	{}	wallet-service	\N	\N	SAV_SET_33be64eccd2f4a06ba6b	\N	\N	\N
0668f323-316f-403b-9085-a47c45b5d80f	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:02:00.529167	{}	notification-service	\N	\N	SAV_SET_33be64eccd2f4a06ba6b	\N	\N	\N
bfdd949f-4908-46a9-99ff-38a4911337a5	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:02:10.961308	{}	wallet-service	\N	\N	TXN_LOTTERY_44635F1A	\N	\N	\N
05b88d04-40ef-41d7-b0e6-fb490794c2b0	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:02:11.033816	{}	notification-service	\N	\N	TXN_LOTTERY_44635F1A	\N	\N	\N
0c071b3c-278f-4d9b-8ee2-0324162b19a1	USER_REGISTERED	USER	50245a19-96b4-4b7b-8a96-51442aa4cc3e	identity-service: USER_REGISTERED	\N	2026-11-28 13:16:09.211502	{}	identity-service	\N	\N	\N	\N	\N	\N
bdf417ad-a1a5-44e2-8922-eda546b2c28e	USER_REGISTERED	USER	b428a7b9-e2c5-4855-9e93-86757b01bfb7	identity-service: USER_REGISTERED	\N	2026-11-28 13:16:09.755974	{}	identity-service	\N	\N	\N	\N	\N	\N
408770fd-fbf6-4941-95e8-0f5eb49608a3	TransactionInitiatedEvent	PAYMENT	864ba74c-186b-43c0-aa4a-4bf070b09d32	payment-service: TransactionInitiatedEvent	\N	2026-11-28 13:16:10.728302	{}	payment-service	\N	\N	\N	\N	\N	\N
46011195-df13-40fb-be46-5b4651339c4e	TransactionFailedEvent	PAYMENT	864ba74c-186b-43c0-aa4a-4bf070b09d32	payment-service: TransactionFailedEvent	\N	2026-11-28 13:16:10.817582	{}	payment-service	\N	\N	\N	\N	\N	\N
51b17033-a217-4ff6-b494-eba811599824	TransactionInitiatedEvent	PAYMENT	cdccdcd6-0eb9-488b-8859-972946906bb2	payment-service: TransactionInitiatedEvent	\N	2026-11-28 13:16:11.377876	{}	payment-service	\N	\N	\N	\N	\N	\N
a5a8b671-b62d-4b7f-9a66-a2daa308b24f	TransactionFailedEvent	PAYMENT	cdccdcd6-0eb9-488b-8859-972946906bb2	payment-service: TransactionFailedEvent	\N	2026-11-28 13:16:11.43451	{}	payment-service	\N	\N	\N	\N	\N	\N
23b58af9-d8e1-47c0-8a6a-fecac44d40b8	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:16:27.997991	{}	wallet-service	\N	\N	83929610-bfd0-4d80-9185-eac3f140a52d	\N	\N	\N
50a49d0f-620e-4958-8657-aba8a6da8998	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:16:28.482533	{}	notification-service	\N	\N	83929610-bfd0-4d80-9185-eac3f140a52d	\N	\N	\N
c4f90486-7555-4683-8396-0caf8ad9e29b	TransactionCompletedEvent	PAYMENT	83929610-bfd0-4d80-9185-eac3f140a52d	payment-service: TransactionCompletedEvent	\N	2026-11-28 13:16:28.5203	{}	payment-service	\N	\N	\N	\N	\N	\N
fa13d528-1b6d-4cce-98b3-7d5710ebbba1	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:16:29.343901	{}	wallet-service	\N	\N	9b1e530d-b066-4463-b057-ecb6d2e6e511	\N	\N	\N
3e012a06-8ae0-48a1-8d7f-84303451f4f3	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:16:29.401768	{}	notification-service	\N	\N	9b1e530d-b066-4463-b057-ecb6d2e6e511	\N	\N	\N
64d38c15-2674-4466-a164-c46a3f0f687d	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:16:29.680913	{}	wallet-service	\N	\N	cbf1816e-70f8-4e9f-a9fe-25fb65b92cd4	\N	\N	\N
ea331006-8712-4b52-8eba-d4db39a6d413	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:16:29.803534	{}	notification-service	\N	\N	cbf1816e-70f8-4e9f-a9fe-25fb65b92cd4	\N	\N	\N
e6ee073a-a894-4f90-82a2-46652a212760	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:16:29.982578	{}	wallet-service	\N	\N	SAV_OPN_b2afa36832c649269351	\N	\N	\N
2883e88e-7a19-4706-9df8-775ae6ebbc73	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:16:30.010633	{}	notification-service	\N	\N	SAV_OPN_b2afa36832c649269351	\N	\N	\N
7653b384-f07c-45d7-8758-28721974e3e2	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:16:30.071169	{}	wallet-service	\N	\N	SAV_SET_20dcb96df3bb432f80bb	\N	\N	\N
45e72a3b-1f63-4217-9f6f-e895c95cd503	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:16:30.376603	{}	notification-service	\N	\N	SAV_SET_20dcb96df3bb432f80bb	\N	\N	\N
af9457bc-ad52-4370-96eb-0d65b242617c	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:16:33.344129	{}	wallet-service	\N	\N	TXN_LOTTERY_FD449829	\N	\N	\N
e0001fa4-1ffd-4d52-9281-9ac7cd356db9	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:16:33.417746	{}	notification-service	\N	\N	TXN_LOTTERY_FD449829	\N	\N	\N
4dbad84b-5b93-4c34-b928-e6aaa4f8865e	USER_REGISTERED	USER	4d59a962-fc85-487e-8af1-fcc37dbd631a	identity-service: USER_REGISTERED	\N	2026-11-28 13:18:04.67044	{}	identity-service	\N	\N	\N	\N	\N	\N
0d9bd7da-740b-4c98-8587-2e510ba5edac	USER_REGISTERED	USER	749cc6cd-82c0-4c4d-b3ad-8cf53220c939	identity-service: USER_REGISTERED	\N	2026-11-28 13:18:04.977671	{}	identity-service	\N	\N	\N	\N	\N	\N
c34b6f08-1c8b-41dd-9b30-816f5c1a1cdc	TransactionInitiatedEvent	PAYMENT	52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a	payment-service: TransactionInitiatedEvent	\N	2026-11-28 13:18:05.64313	{}	payment-service	\N	\N	\N	\N	\N	\N
9585413b-37ed-4966-a3b1-c05cd7681aa1	TransactionFailedEvent	PAYMENT	52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a	payment-service: TransactionFailedEvent	\N	2026-11-28 13:18:06.178835	{}	payment-service	\N	\N	\N	\N	\N	\N
4da30310-6819-41ec-ba3a-43ee41a43ac7	TransactionInitiatedEvent	PAYMENT	bb3bf364-5ad2-4a6a-af24-db2280dc042f	payment-service: TransactionInitiatedEvent	\N	2026-11-28 13:18:06.491628	{}	payment-service	\N	\N	\N	\N	\N	\N
77e9f8c2-a96c-4629-88d4-2e8fcc44088d	TransactionFailedEvent	PAYMENT	bb3bf364-5ad2-4a6a-af24-db2280dc042f	payment-service: TransactionFailedEvent	\N	2026-11-28 13:18:07.235491	{}	payment-service	\N	\N	\N	\N	\N	\N
0f52ffb0-6ba7-4fff-984d-e52e0be2e6a8	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:18:23.508183	{}	wallet-service	\N	\N	fb6b04eb-595f-4f2f-8079-db7ab7198e42	\N	\N	\N
866a3224-f733-4fd4-b68d-bc54aca5acb5	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:18:24.363192	{}	notification-service	\N	\N	fb6b04eb-595f-4f2f-8079-db7ab7198e42	\N	\N	\N
75600739-b9f5-46c4-a255-ffb5dc41a314	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:18:24.408132	{}	wallet-service	\N	\N	fab37282-ff34-41ac-a5f3-86604b0bc709	\N	\N	\N
713c64ca-48e5-410e-b996-5b5c63df3b93	TransactionCompletedEvent	PAYMENT	fb6b04eb-595f-4f2f-8079-db7ab7198e42	payment-service: TransactionCompletedEvent	\N	2026-11-28 13:18:24.446816	{}	payment-service	\N	\N	\N	\N	\N	\N
2ccf8c8e-96c2-416b-941d-1a1312ec838c	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:18:25.023867	{}	notification-service	\N	\N	fab37282-ff34-41ac-a5f3-86604b0bc709	\N	\N	\N
8d32a2c3-3006-4340-92ac-2cfe8da2038b	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:18:25.335637	{}	wallet-service	\N	\N	f749429b-0cb5-4ccb-9f4f-20ada089beaa	\N	\N	\N
477b08f5-3be3-49ea-9cd3-f05cb07af015	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:18:25.363088	{}	notification-service	\N	\N	f749429b-0cb5-4ccb-9f4f-20ada089beaa	\N	\N	\N
deb665ff-6e6f-4c66-a4ac-7b43eacc2435	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:18:25.498164	{}	wallet-service	\N	\N	SAV_OPN_68dce14f1fb944e4b8d7	\N	\N	\N
98072d9c-a5b4-440b-bc3a-2c5fea8ba352	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:18:25.543061	{}	notification-service	\N	\N	SAV_OPN_68dce14f1fb944e4b8d7	\N	\N	\N
b2a9038c-9d37-432c-88bc-29607058d9dc	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:18:25.613874	{}	wallet-service	\N	\N	SAV_SET_7b6011310c3f422ca9b3	\N	\N	\N
e211aa3a-f766-4a66-bca3-cce0a6bb432a	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:18:26.041717	{}	notification-service	\N	\N	SAV_SET_7b6011310c3f422ca9b3	\N	\N	\N
3d0dde88-7aa8-4d27-bbb2-43cde0170128	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 13:18:29.708823	{}	wallet-service	\N	\N	TXN_LOTTERY_1F7255A6	\N	\N	\N
df2e9ffb-e912-4d1d-9ef3-2a9da74dfd7b	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 13:18:29.733172	{}	notification-service	\N	\N	TXN_LOTTERY_1F7255A6	\N	\N	\N
02d903d6-d89b-4b8b-9544-26c33bebae7c	TransactionInitiatedEvent	PAYMENT	7a07d380-a27f-4613-bafa-ca1869715fd5	payment-service: TransactionInitiatedEvent	\N	2026-11-28 18:24:37.880512	{}	payment-service	\N	\N	\N	\N	\N	\N
1c84ae20-092e-4b16-83b3-9ef6a32f9f36	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 18:24:39.470414	{}	wallet-service	\N	\N	7a07d380-a27f-4613-bafa-ca1869715fd5	\N	\N	\N
b70be940-83af-4396-b5a1-c83e8bfcf853	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 18:24:39.676852	{}	wallet-service	\N	\N	7a07d380-a27f-4613-bafa-ca1869715fd5	\N	\N	\N
8d82b97d-eb34-4078-a995-e4263a33503f	TransactionCompletedEvent	PAYMENT	7a07d380-a27f-4613-bafa-ca1869715fd5	payment-service: TransactionCompletedEvent	\N	2026-11-28 18:24:40.054358	{}	payment-service	\N	\N	\N	\N	\N	\N
5d3dd0d7-6c90-4f50-9654-65c78327fd8b	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 18:24:39.945399	{}	notification-service	\N	\N	7a07d380-a27f-4613-bafa-ca1869715fd5	\N	\N	\N
d59cc102-4dff-4fb7-a706-bca9ecd9c7a7	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 18:24:41.734561	{}	notification-service	\N	\N	7a07d380-a27f-4613-bafa-ca1869715fd5	\N	\N	\N
2c0a8c5c-3737-4132-8c8d-a3a7f5422677	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 19:08:53.004689	{}	wallet-service	\N	\N	41867422-c4cd-43e9-a55e-2a4bc0844da0	\N	\N	\N
c504f6f2-1728-468f-bac7-752c602306f8	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-28 19:08:53.027336	{}	wallet-service	\N	\N	41867422-c4cd-43e9-a55e-2a4bc0844da0	\N	\N	\N
25c2c3f0-d506-41d6-b9b0-5e29ac312a59	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 19:08:53.042808	{}	notification-service	\N	\N	41867422-c4cd-43e9-a55e-2a4bc0844da0	\N	\N	\N
6a81d9c9-761f-4231-bc6b-759e60234857	TransactionInitiatedEvent	PAYMENT	41867422-c4cd-43e9-a55e-2a4bc0844da0	payment-service: TransactionInitiatedEvent	\N	2026-11-28 19:08:53.312564	{}	payment-service	\N	\N	\N	\N	\N	\N
0d51db93-cab5-4547-aae8-843d12d77146	TransactionCompletedEvent	PAYMENT	41867422-c4cd-43e9-a55e-2a4bc0844da0	payment-service: TransactionCompletedEvent	\N	2026-11-28 19:08:53.322514	{}	payment-service	\N	\N	\N	\N	\N	\N
0bc91206-c8fe-4403-b4ac-1644b9fa59af	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-11-28 19:08:53.483352	{}	notification-service	\N	\N	41867422-c4cd-43e9-a55e-2a4bc0844da0	\N	\N	\N
735f4a73-0117-4ceb-b064-cdb48486a1c6	USER_REGISTERED	USER	21a7523f-cf39-4004-a555-76f1945dc218	identity-service: USER_REGISTERED	\N	2026-11-30 00:25:31.853175	{}	identity-service	\N	\N	\N	\N	\N	\N
9c95b8a2-c178-4ddc-b410-651f66285f89	USER_REGISTERED	USER	ec135151-6321-4731-b4b1-5abec178ad19	identity-service: USER_REGISTERED	\N	2026-11-30 00:25:34.519264	{}	identity-service	\N	\N	\N	\N	\N	\N
1373e910-4098-4866-9e86-0f07c64da5dd	TransactionInitiatedEvent	PAYMENT	aac9411e-e5ec-4d01-95b2-ccd2d00e1e97	payment-service: TransactionInitiatedEvent	\N	2026-11-30 00:25:39.580202	{}	payment-service	\N	\N	\N	\N	\N	\N
ae359882-1af7-45fb-9345-d734908ff583	TransactionFailedEvent	PAYMENT	aac9411e-e5ec-4d01-95b2-ccd2d00e1e97	payment-service: TransactionFailedEvent	\N	2026-11-30 00:25:41.337285	{}	payment-service	\N	\N	\N	\N	\N	\N
7bdbc08d-a35a-43c0-b33f-9a92fb2145ad	TransactionInitiatedEvent	PAYMENT	41a85338-f5f0-480b-a274-20985245e423	payment-service: TransactionInitiatedEvent	\N	2026-11-30 00:25:41.365312	{}	payment-service	\N	\N	\N	\N	\N	\N
a8c4e594-f93d-40c4-bced-07a5c2f4f44f	TransactionFailedEvent	PAYMENT	41a85338-f5f0-480b-a274-20985245e423	payment-service: TransactionFailedEvent	\N	2026-11-30 00:25:41.914918	{}	payment-service	\N	\N	\N	\N	\N	\N
c09f53e0-a2f9-4396-b1ff-2331cca30e61	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:25:43.259302	{}	wallet-service	\N	\N	26d563b1-9c5d-4e2e-9065-497e9f526c58	\N	\N	\N
17762248-932f-4a37-8f1a-55b230468e6c	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:25:44.798083	{}	wallet-service	\N	\N	1f0da903-9840-4f3b-bfac-b1a58c391f0d	\N	\N	\N
e55acc21-16ca-4591-a885-d8b53b638d78	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:25:44.360363	{}	notification-service	\N	\N	26d563b1-9c5d-4e2e-9065-497e9f526c58	\N	\N	\N
5d75ba17-99b9-4015-a057-a479742c357b	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:25:45.005818	{}	notification-service	\N	\N	1f0da903-9840-4f3b-bfac-b1a58c391f0d	\N	\N	\N
2a4a0036-4a85-44b8-957c-d5bdb50c3ff8	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:25:45.018729	{}	wallet-service	\N	\N	de8dfb79-fa75-46dd-aa8f-85be8931001d	\N	\N	\N
99fe7551-185a-4770-8d46-dd1b4ebf76b0	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:25:45.060271	{}	notification-service	\N	\N	de8dfb79-fa75-46dd-aa8f-85be8931001d	\N	\N	\N
81daa5a8-b02f-46d5-b00f-f97b3024751e	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:25:45.457747	{}	wallet-service	\N	\N	SAV_OPN_11795810328c440fb056	\N	\N	\N
413d61bf-9936-4216-8409-63937c16531d	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:25:45.50916	{}	notification-service	\N	\N	SAV_OPN_11795810328c440fb056	\N	\N	\N
af24cc43-9b69-4329-a42d-d339248db103	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:25:45.700817	{}	wallet-service	\N	\N	SAV_SET_fd34de8506b741868443	\N	\N	\N
03006b2b-3708-4bfd-abd0-f96c26a9da96	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:25:45.759783	{}	notification-service	\N	\N	SAV_SET_fd34de8506b741868443	\N	\N	\N
f9d4de3b-e479-4668-90bd-2be374f11771	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:25:48.483209	{}	wallet-service	\N	\N	TXN_LOTTERY_2D618708	\N	\N	\N
463c4982-ce35-4377-8762-175ba8a1586a	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:25:48.513203	{}	notification-service	\N	\N	TXN_LOTTERY_2D618708	\N	\N	\N
0d7146d9-13a4-4144-a89d-54a471cbefc4	USER_REGISTERED	USER	9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83	identity-service: USER_REGISTERED	\N	2026-11-30 00:28:43.21474	{}	identity-service	\N	\N	\N	\N	\N	\N
82e6d5b2-1eb8-4ef9-b8f7-13897789cd7f	USER_REGISTERED	USER	9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56	identity-service: USER_REGISTERED	\N	2026-11-30 00:28:43.546071	{}	identity-service	\N	\N	\N	\N	\N	\N
66a1b622-acd5-481f-9b60-71589517d8b7	TransactionInitiatedEvent	PAYMENT	3d7622e1-5748-4c02-bf7f-f0f5d99c8a12	payment-service: TransactionInitiatedEvent	\N	2026-11-30 00:28:44.316556	{}	payment-service	\N	\N	\N	\N	\N	\N
2de8a803-ebf2-4c3e-98f1-b8ea04fdb132	TransactionFailedEvent	PAYMENT	3d7622e1-5748-4c02-bf7f-f0f5d99c8a12	payment-service: TransactionFailedEvent	\N	2026-11-30 00:28:44.329666	{}	payment-service	\N	\N	\N	\N	\N	\N
b19cfb6c-6e49-480e-8e16-9677bdc58175	TransactionInitiatedEvent	PAYMENT	c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a	payment-service: TransactionInitiatedEvent	\N	2026-11-30 00:28:44.346039	{}	payment-service	\N	\N	\N	\N	\N	\N
0ba05568-0767-4206-a685-20cd65bf368c	TransactionFailedEvent	PAYMENT	c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a	payment-service: TransactionFailedEvent	\N	2026-11-30 00:28:44.370467	{}	payment-service	\N	\N	\N	\N	\N	\N
33925923-fe2e-42fd-94bb-d515fa349f01	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:28:47.416506	{}	wallet-service	\N	\N	ab2a0f74-bf9d-4593-ba52-526d821a7661	\N	\N	\N
caa84dde-7f1f-452b-995c-1e7d8e96d85d	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:28:47.482944	{}	notification-service	\N	\N	ab2a0f74-bf9d-4593-ba52-526d821a7661	\N	\N	\N
15d61878-e329-4cb9-b712-50ac1dd0871b	TransactionCompletedEvent	PAYMENT	ab2a0f74-bf9d-4593-ba52-526d821a7661	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:28:47.903149	{}	payment-service	\N	\N	\N	\N	\N	\N
dab6aeec-aab9-469d-bb50-eb1a7fe16b9c	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:28:47.971154	{}	wallet-service	\N	\N	06d43f12-de02-40ef-9e89-f0ea6d96d5d2	\N	\N	\N
2bfb52cd-47fd-4feb-a73c-4ec963dca20f	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:28:48.057161	{}	notification-service	\N	\N	06d43f12-de02-40ef-9e89-f0ea6d96d5d2	\N	\N	\N
71d3ebe2-79c0-424b-85d0-225e4fffa591	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:28:48.146138	{}	wallet-service	\N	\N	a9455423-8839-475d-b53d-7ff3a4fa05fb	\N	\N	\N
808b96f2-3c59-4b21-8e14-7efd3013f854	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:28:48.191491	{}	notification-service	\N	\N	a9455423-8839-475d-b53d-7ff3a4fa05fb	\N	\N	\N
d074a22d-98a0-4b42-b110-6c953c6f8088	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:28:48.572767	{}	wallet-service	\N	\N	SAV_OPN_58a7118e6fc3419daa5b	\N	\N	\N
543c4398-afee-4796-81c6-81c060f8b209	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:28:48.617648	{}	notification-service	\N	\N	SAV_OPN_58a7118e6fc3419daa5b	\N	\N	\N
185ff3b6-2d8f-41dc-98fc-fcc0e4b48947	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:28:48.74402	{}	wallet-service	\N	\N	SAV_SET_1da16520f2fa49849987	\N	\N	\N
66c1a388-6bb7-4b9d-9a85-275a2df6cf57	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:28:48.788549	{}	notification-service	\N	\N	SAV_SET_1da16520f2fa49849987	\N	\N	\N
81c8db31-259b-4c0c-a237-115a3ef43d41	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:28:50.60219	{}	wallet-service	\N	\N	TXN_LOTTERY_5D71807E	\N	\N	\N
4e6970be-bf23-4bed-a059-7ade4a2d5b0c	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:28:50.64216	{}	notification-service	\N	\N	TXN_LOTTERY_5D71807E	\N	\N	\N
fabf8d2b-7a2a-4bc7-8caa-6d769b06096a	USER_REGISTERED	USER	c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b	identity-service: USER_REGISTERED	\N	2026-11-30 00:31:09.605761	{}	identity-service	\N	\N	\N	\N	\N	\N
49926c2d-f560-4c76-bf7b-8e379d3ced18	USER_REGISTERED	USER	389f1324-b574-4542-80bd-5a736589060b	identity-service: USER_REGISTERED	\N	2026-11-30 00:31:10.141292	{}	identity-service	\N	\N	\N	\N	\N	\N
f418f698-0d30-4fc3-80ea-4a0a83e8d39d	TransactionInitiatedEvent	PAYMENT	76b5fc2e-c90c-4033-95ff-6d10b9e45203	payment-service: TransactionInitiatedEvent	\N	2026-11-30 00:31:10.910203	{}	payment-service	\N	\N	\N	\N	\N	\N
7fe67688-b876-4f79-9975-69386b266e26	TransactionFailedEvent	PAYMENT	76b5fc2e-c90c-4033-95ff-6d10b9e45203	payment-service: TransactionFailedEvent	\N	2026-11-30 00:31:10.92574	{}	payment-service	\N	\N	\N	\N	\N	\N
7945a075-a7ee-4d71-a380-06e72762aee8	TransactionInitiatedEvent	PAYMENT	de8e16ec-bcb2-4137-96f9-b87ab16f7aa9	payment-service: TransactionInitiatedEvent	\N	2026-11-30 00:31:10.939589	{}	payment-service	\N	\N	\N	\N	\N	\N
f18f2c6e-d60d-4aa2-bad1-9f73907b41d7	TransactionFailedEvent	PAYMENT	de8e16ec-bcb2-4137-96f9-b87ab16f7aa9	payment-service: TransactionFailedEvent	\N	2026-11-30 00:31:10.95407	{}	payment-service	\N	\N	\N	\N	\N	\N
8289e5db-1b99-4f12-a839-b2da46b0dac2	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:31:14.989298	{}	wallet-service	\N	\N	e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	\N	\N	\N
854c8832-e3ba-40b2-9dad-e241ac486cfc	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:31:15.028843	{}	notification-service	\N	\N	e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	\N	\N	\N
4f242ada-1b3b-4681-8f1e-6136799a8835	TransactionCompletedEvent	PAYMENT	e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:31:15.486269	{}	payment-service	\N	\N	\N	\N	\N	\N
6b52ac09-cc4f-4a48-8408-79a1087ba363	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:31:15.643848	{}	wallet-service	\N	\N	e7199c34-f954-47cb-81da-7133fbb6e1c3	\N	\N	\N
5fde1736-dd19-49c8-b312-c1f57ba2f2da	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:31:15.705291	{}	notification-service	\N	\N	e7199c34-f954-47cb-81da-7133fbb6e1c3	\N	\N	\N
c2ec3855-94cd-4f2b-80bc-7fec59d2ca39	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:31:15.774567	{}	wallet-service	\N	\N	a852cd12-f978-43c6-8d51-bcc85e798a75	\N	\N	\N
88f9a661-6ce7-4dde-ba8f-d44e0d5430c8	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:31:15.810252	{}	notification-service	\N	\N	a852cd12-f978-43c6-8d51-bcc85e798a75	\N	\N	\N
79cb83d0-5b1c-4f38-b1c7-a1e06f67c639	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:31:16.213354	{}	wallet-service	\N	\N	SAV_OPN_34f2a0b0451549b7bba6	\N	\N	\N
f6745425-2607-45bc-aafe-a90e539bebbc	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:31:16.259061	{}	notification-service	\N	\N	SAV_OPN_34f2a0b0451549b7bba6	\N	\N	\N
5afd8eec-f8c8-4e41-b532-2ee0bef758a9	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:31:16.330022	{}	wallet-service	\N	\N	SAV_SET_7c948edaed9746718ea6	\N	\N	\N
8757b64a-63de-4a39-974f-8a82b00c0a5f	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:31:16.384297	{}	notification-service	\N	\N	SAV_SET_7c948edaed9746718ea6	\N	\N	\N
2659ad88-2bac-484a-bfb3-9d34115ba2fb	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:31:18.975221	{}	wallet-service	\N	\N	TXN_LOTTERY_1A249230	\N	\N	\N
99dd64a3-55c0-4281-9bd6-e313b50a9402	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:31:19.028969	{}	notification-service	\N	\N	TXN_LOTTERY_1A249230	\N	\N	\N
f4530f5c-8562-41e5-8403-916710eccb15	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:49:02.869119	{}	wallet-service	\N	\N	b524b550-e236-45b9-91cd-458769055c1b	\N	\N	\N
48d03bc9-0f3d-47a2-83b0-4dc1ad742247	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:49:03.010766	{}	notification-service	\N	\N	b524b550-e236-45b9-91cd-458769055c1b	\N	\N	\N
a028b167-bcab-4a32-8626-d23e9ac81447	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:49:03.658533	{}	wallet-service	\N	\N	de6fab96-62dc-4b49-bc91-bf1bd3c936be	\N	\N	\N
656e460e-5932-4dc6-a002-0f47de256d0e	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:49:03.680329	{}	notification-service	\N	\N	de6fab96-62dc-4b49-bc91-bf1bd3c936be	\N	\N	\N
b193d4ff-91f1-42d5-a6b2-63561412240d	TransactionCompletedEvent	PAYMENT	b524b550-e236-45b9-91cd-458769055c1b	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:49:03.770979	{}	payment-service	\N	\N	\N	\N	\N	\N
2c3b516d-bb9e-440d-aaca-012e735c0863	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:49:04.113465	{}	wallet-service	\N	\N	35ff30e8-2035-4340-8749-f5b636b961c5	\N	\N	\N
c5b2de95-5484-400d-9fda-e430ae7b334d	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:49:04.136054	{}	notification-service	\N	\N	35ff30e8-2035-4340-8749-f5b636b961c5	\N	\N	\N
7d5abc94-de31-4f90-8a31-7a2d0c07b9fc	TransactionCompletedEvent	PAYMENT	de6fab96-62dc-4b49-bc91-bf1bd3c936be	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:49:04.318196	{}	payment-service	\N	\N	\N	\N	\N	\N
6c4c8268-6ad3-4991-9515-d519bd664ce5	TransactionCompletedEvent	PAYMENT	35ff30e8-2035-4340-8749-f5b636b961c5	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:49:04.336788	{}	payment-service	\N	\N	\N	\N	\N	\N
02cacf67-770b-4e93-aeeb-f038404e44f5	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:54:05.028499	{}	wallet-service	\N	\N	781fd18b-9e20-4c00-9063-c7fe785e7b56	\N	\N	\N
0853356e-a8f2-46ca-a462-bdaa149d7297	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:54:05.059798	{}	notification-service	\N	\N	781fd18b-9e20-4c00-9063-c7fe785e7b56	\N	\N	\N
7f2067ef-dc89-49df-9d81-fea3cd76cd95	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:54:05.19795	{}	wallet-service	\N	\N	1bb3d973-ff36-4001-a0ff-f74fd574f870	\N	\N	\N
a090efa1-807c-430a-be1c-c4fba1719bb7	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:54:05.21087	{}	notification-service	\N	\N	1bb3d973-ff36-4001-a0ff-f74fd574f870	\N	\N	\N
084e1bb4-03b6-416b-baf5-b83a29954e90	TransactionCompletedEvent	PAYMENT	781fd18b-9e20-4c00-9063-c7fe785e7b56	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:54:05.305274	{}	payment-service	\N	\N	\N	\N	\N	\N
5d0db3dc-fa57-43ab-8cfe-1c6a7c7ac688	TransactionCompletedEvent	PAYMENT	1bb3d973-ff36-4001-a0ff-f74fd574f870	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:54:05.313934	{}	payment-service	\N	\N	\N	\N	\N	\N
eca00020-8fd6-42a4-8e4e-0a588d60caf2	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 00:54:05.399918	{}	wallet-service	\N	\N	2a0a9872-2f3b-4f0d-995e-cede2c352649	\N	\N	\N
7daa2282-58af-40ae-bcaf-197424ff257e	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 00:54:05.41304	{}	notification-service	\N	\N	2a0a9872-2f3b-4f0d-995e-cede2c352649	\N	\N	\N
1ceca8a2-ed0d-4c28-b5b8-352b0e0e9cdc	TransactionCompletedEvent	PAYMENT	2a0a9872-2f3b-4f0d-995e-cede2c352649	payment-service: TransactionCompletedEvent	\N	2026-11-30 00:54:05.828808	{}	payment-service	\N	\N	\N	\N	\N	\N
e9d98dbe-ef24-49be-aab1-341775d7a1d8	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 01:18:42.325059	{}	wallet-service	\N	\N	7a03a871-57f5-4e08-ac98-666832f77d76	\N	\N	\N
55836632-a492-441f-83cd-9e3938918f01	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 01:18:42.621846	{}	notification-service	\N	\N	7a03a871-57f5-4e08-ac98-666832f77d76	\N	\N	\N
6ce8e1c1-54ed-4ff6-831f-b79cae7a97f9	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 01:18:43.307175	{}	wallet-service	\N	\N	fac56e62-f51b-4a9a-be64-ce3038922f82	\N	\N	\N
272b690e-93d6-408f-81a2-d6cee7a12bbf	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 01:18:43.363333	{}	notification-service	\N	\N	fac56e62-f51b-4a9a-be64-ce3038922f82	\N	\N	\N
07460942-bea6-4672-9700-78bbe3f8c9cd	TransactionCompletedEvent	PAYMENT	7a03a871-57f5-4e08-ac98-666832f77d76	payment-service: TransactionCompletedEvent	\N	2026-11-30 01:18:43.620156	{}	payment-service	\N	\N	\N	\N	\N	\N
9eb4dcb6-9f30-465c-8d74-3db26f8215f4	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 01:18:44.085986	{}	wallet-service	\N	\N	797367d4-8d42-462a-8916-9c6ea1c0b0b0	\N	\N	\N
a1852b7b-4af8-46f9-b2a6-0277b80b91c6	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 01:18:44.107915	{}	notification-service	\N	\N	797367d4-8d42-462a-8916-9c6ea1c0b0b0	\N	\N	\N
0ac6c82e-a1c8-4ea8-bb88-686a90ac1aa1	TransactionCompletedEvent	PAYMENT	fac56e62-f51b-4a9a-be64-ce3038922f82	payment-service: TransactionCompletedEvent	\N	2026-11-30 01:18:44.252475	{}	payment-service	\N	\N	\N	\N	\N	\N
2a9aa706-1544-4050-8677-ea1258d9de26	TransactionCompletedEvent	PAYMENT	797367d4-8d42-462a-8916-9c6ea1c0b0b0	payment-service: TransactionCompletedEvent	\N	2026-11-30 01:18:44.310436	{}	payment-service	\N	\N	\N	\N	\N	\N
9d5aa686-93b5-41bf-b605-e9394e50e6c0	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 01:19:23.161655	{}	wallet-service	\N	\N	d9b31347-577f-4b6e-837b-889ce1287fcb	\N	\N	\N
8d8bfbfc-a4ec-41ee-baa4-98bd9c05b4c9	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 01:19:23.20388	{}	notification-service	\N	\N	d9b31347-577f-4b6e-837b-889ce1287fcb	\N	\N	\N
7a736037-2a09-48a6-b64b-35cbeb444c4c	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 01:19:23.63533	{}	wallet-service	\N	\N	4b61e16b-36ec-4547-93c5-005d0c4018e2	\N	\N	\N
821e701b-db27-4971-8310-5b37fdb2226a	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 01:19:23.675564	{}	notification-service	\N	\N	4b61e16b-36ec-4547-93c5-005d0c4018e2	\N	\N	\N
a2f02fbc-95c2-4dce-ac0e-a1a3fa5f084d	TransactionCompletedEvent	PAYMENT	d9b31347-577f-4b6e-837b-889ce1287fcb	payment-service: TransactionCompletedEvent	\N	2026-11-30 01:19:23.715902	{}	payment-service	\N	\N	\N	\N	\N	\N
b4b9e7c8-2938-451d-926e-ce327793f9f6	TransactionCompletedEvent	PAYMENT	4b61e16b-36ec-4547-93c5-005d0c4018e2	payment-service: TransactionCompletedEvent	\N	2026-11-30 01:19:23.728535	{}	payment-service	\N	\N	\N	\N	\N	\N
a78670fb-a9d0-4640-b6a7-dcedfef2516b	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 01:19:24.188869	{}	wallet-service	\N	\N	3243322a-64a3-4fdb-994a-b1acf23240f7	\N	\N	\N
8745291f-3bbe-453a-abdb-319050c121b6	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 01:19:24.214516	{}	notification-service	\N	\N	3243322a-64a3-4fdb-994a-b1acf23240f7	\N	\N	\N
c8e849d4-3e1d-473e-83c0-0ba1d793623b	TransactionCompletedEvent	PAYMENT	3243322a-64a3-4fdb-994a-b1acf23240f7	payment-service: TransactionCompletedEvent	\N	2026-11-30 01:19:24.299661	{}	payment-service	\N	\N	\N	\N	\N	\N
fcfa13fc-f4e1-4f00-a5ac-c0b3988835c5	TransactionInitiatedEvent	PAYMENT	41aab04e-8bb8-4502-ac47-fc41c602c6b4	payment-service: TransactionInitiatedEvent	\N	2026-11-30 03:00:40.242502	{}	payment-service	\N	\N	\N	\N	\N	\N
4f2c12dd-c6ad-4914-916f-1fedb684c24d	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 03:00:40.645333	{}	wallet-service	\N	\N	41aab04e-8bb8-4502-ac47-fc41c602c6b4	\N	\N	\N
d0dfab22-e30f-43b0-a3ce-cecbc23ed87e	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 03:00:40.803802	{}	wallet-service	\N	\N	41aab04e-8bb8-4502-ac47-fc41c602c6b4	\N	\N	\N
86e0db49-a3e7-464c-af81-c916419cd1e7	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 03:00:41.003469	{}	notification-service	\N	\N	41aab04e-8bb8-4502-ac47-fc41c602c6b4	\N	\N	\N
4a1ececc-1944-47ca-999f-d7ea9b169507	TransactionCompletedEvent	PAYMENT	41aab04e-8bb8-4502-ac47-fc41c602c6b4	payment-service: TransactionCompletedEvent	\N	2026-11-30 03:00:41.300955	{}	payment-service	\N	\N	\N	\N	\N	\N
a1b3563f-c429-4ec5-9bff-52ef33551a75	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 03:00:42.21944	{}	notification-service	\N	\N	41aab04e-8bb8-4502-ac47-fc41c602c6b4	\N	\N	\N
52c3b23b-fa7c-440f-9a9a-f83ccf6f2278	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:03:01.477953	{}	wallet-service	\N	\N	a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	\N	\N	\N
b0bbc8c8-6d14-4a0a-a3c2-aa0fef0d26bc	TransactionCompletedEvent	PAYMENT	a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:03:02.270549	{}	payment-service	\N	\N	\N	\N	\N	\N
6a380709-8e2d-4d67-b8f3-fffe15514b3e	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:03:02.358368	{}	wallet-service	\N	\N	730962be-c6e4-4a6b-b334-7398ffedfc7e	\N	\N	\N
d0704a85-b1ed-4337-afe8-920efb5fb6d4	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:02.340923	{}	notification-service	\N	\N	a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	\N	\N	\N
c1e62630-46dd-4d3a-9d73-2bf9ce897cbf	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:02.340586	{}	notification-service	\N	\N	a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	\N	\N	\N
fe2165b8-ba02-4b03-a574-9e359d7e2e55	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:02.664276	{}	notification-service	\N	\N	730962be-c6e4-4a6b-b334-7398ffedfc7e	\N	\N	\N
24ecead0-3213-4df3-b909-88a679ba5c82	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:03:02.754919	{}	wallet-service	\N	\N	8ec44a7d-46ea-4064-a720-66e34af79fee	\N	\N	\N
b2e7d4db-6320-42e8-8f89-ee9a1123a68a	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:02.775359	{}	notification-service	\N	\N	8ec44a7d-46ea-4064-a720-66e34af79fee	\N	\N	\N
f1f0b7c2-37da-4517-a39d-e0affe4d0af6	TransactionCompletedEvent	PAYMENT	730962be-c6e4-4a6b-b334-7398ffedfc7e	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:03:02.849997	{}	payment-service	\N	\N	\N	\N	\N	\N
366db2fb-5c1b-4311-991a-e6f54998edee	TransactionCompletedEvent	PAYMENT	8ec44a7d-46ea-4064-a720-66e34af79fee	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:03:02.863261	{}	payment-service	\N	\N	\N	\N	\N	\N
8ac710d0-c862-4f4d-b531-33c0e1559b18	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:03:38.032497	{}	wallet-service	\N	\N	fcadd744-4327-408a-94a7-9f546c2d3f67	\N	\N	\N
d5308dbd-c175-4910-a446-337b7a075853	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:38.07482	{}	notification-service	\N	\N	fcadd744-4327-408a-94a7-9f546c2d3f67	\N	\N	\N
b3e7002b-ffab-4470-bdfa-ae4e4a542d1e	TransactionCompletedEvent	PAYMENT	fcadd744-4327-408a-94a7-9f546c2d3f67	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:03:38.472821	{}	payment-service	\N	\N	\N	\N	\N	\N
34082610-fbb0-49fe-8a58-606e7baf380e	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:03:38.99251	{}	wallet-service	\N	\N	e269d563-8782-4bf0-a4b4-ec9400f0b60a	\N	\N	\N
a73a1dd6-ebcc-4683-a200-fa4e6f27f511	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:39.02875	{}	notification-service	\N	\N	e269d563-8782-4bf0-a4b4-ec9400f0b60a	\N	\N	\N
164c484a-496d-4638-a8dd-efcd88f6fb34	TransactionCompletedEvent	PAYMENT	e269d563-8782-4bf0-a4b4-ec9400f0b60a	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:03:39.200771	{}	payment-service	\N	\N	\N	\N	\N	\N
dcbd94b3-ada1-4990-bafc-ae7db7e33914	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:03:40.768669	{}	wallet-service	\N	\N	e3b5d012-4661-4e60-9eb8-4fdda6622ad6	\N	\N	\N
1607e78d-e3db-4f11-a12f-67c387c46523	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:03:40.816012	{}	notification-service	\N	\N	e3b5d012-4661-4e60-9eb8-4fdda6622ad6	\N	\N	\N
bb5487b9-dc16-4ee4-bd20-eacf3432e484	TransactionCompletedEvent	PAYMENT	e3b5d012-4661-4e60-9eb8-4fdda6622ad6	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:03:41.280801	{}	payment-service	\N	\N	\N	\N	\N	\N
42b06743-6780-429d-b7e9-b00bf6554509	WALLET_BALANCE_CHANGED	WALLET	a1111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:17:48.913074	{}	wallet-service	\N	\N	4b58e154-3e44-4277-bc2c-8efed89cc7b3	\N	\N	\N
506f970b-0dda-4f9a-aab7-38630609520b	NOTIFICATION_CREATED	NOTIFICATION	ca111111-1111-1111-1111-111111111111	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:17:48.953389	{}	notification-service	\N	\N	4b58e154-3e44-4277-bc2c-8efed89cc7b3	\N	\N	\N
93a0ff77-68b7-4195-b5af-60bc0445eef8	WALLET_BALANCE_CHANGED	WALLET	b2222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:17:49.003217	{}	wallet-service	\N	\N	4b58e154-3e44-4277-bc2c-8efed89cc7b3	\N	\N	\N
c1ccbf30-1e12-4b4c-86c2-dd665f8e4b9b	NOTIFICATION_CREATED	NOTIFICATION	cb222222-2222-2222-2222-222222222222	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:17:49.050516	{}	notification-service	\N	\N	4b58e154-3e44-4277-bc2c-8efed89cc7b3	\N	\N	\N
a61768d5-c2a3-4ce4-917d-5b154aba980c	TransactionInitiatedEvent	PAYMENT	4b58e154-3e44-4277-bc2c-8efed89cc7b3	payment-service: TransactionInitiatedEvent	\N	2026-11-30 06:17:49.753495	{}	payment-service	\N	\N	\N	\N	\N	\N
17459d89-7720-4ff6-b572-3e86d9d8e932	TransactionCompletedEvent	PAYMENT	4b58e154-3e44-4277-bc2c-8efed89cc7b3	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:17:49.804046	{}	payment-service	\N	\N	\N	\N	\N	\N
09887e5c-1638-481f-b106-0188ee0c20b0	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:20:23.309889	{}	wallet-service	\N	\N	c87061a0-d547-441d-8dcc-6085fcd79a6e	\N	\N	\N
d22d581b-940f-476c-ab2f-662d3bd66017	TransactionCompletedEvent	PAYMENT	c87061a0-d547-441d-8dcc-6085fcd79a6e	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:20:23.332359	{}	payment-service	\N	\N	\N	\N	\N	\N
f4df9ac7-6660-4617-8db5-d4721254cc0f	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:20:23.360543	{}	notification-service	\N	\N	c87061a0-d547-441d-8dcc-6085fcd79a6e	\N	\N	\N
ef911955-e1d9-454f-bfb3-ea85a6f8f033	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:20:23.615132	{}	wallet-service	\N	\N	589bb671-5000-4b32-b0b2-14d7fae5a773	\N	\N	\N
7e2e16b3-abb0-4d99-8199-c609fb272eb7	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:20:23.641783	{}	notification-service	\N	\N	589bb671-5000-4b32-b0b2-14d7fae5a773	\N	\N	\N
7c15d5b6-81b7-4e51-9aa1-40253d01246e	TransactionCompletedEvent	PAYMENT	589bb671-5000-4b32-b0b2-14d7fae5a773	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:20:23.848962	{}	payment-service	\N	\N	\N	\N	\N	\N
28e9c058-143b-49cd-9ff0-7c265c5f3cba	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:20:23.923183	{}	wallet-service	\N	\N	6394f281-c6bc-4c12-8665-b1d1b2480bdd	\N	\N	\N
457cd181-1c23-4ac5-b20a-f71ba19a6237	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:20:23.949123	{}	notification-service	\N	\N	6394f281-c6bc-4c12-8665-b1d1b2480bdd	\N	\N	\N
0a6dcf3d-8759-449b-addf-af19038b7630	TransactionCompletedEvent	PAYMENT	6394f281-c6bc-4c12-8665-b1d1b2480bdd	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:20:24.367727	{}	payment-service	\N	\N	\N	\N	\N	\N
ed7b6245-5e89-4945-a021-a779857b2ef9	USER_REGISTERED	USER	9dfdabfe-beaf-4f33-b770-978409cc4a6f	identity-service: USER_REGISTERED	\N	2026-11-30 06:35:19.944034	{}	identity-service	\N	\N	\N	\N	\N	\N
af070f26-910c-4725-b4d7-f381db1cb7b5	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:40:43.407299	{}	wallet-service	\N	\N	DEP-1796020841929-595	\N	\N	\N
6dcee868-3490-4ac1-aae4-8e8ac9483bf2	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796020841929-595	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-30 06:40:43.752043	{}	payment-service	\N	\N	\N	\N	\N	\N
263b023c-f7de-4c72-9ac6-b175eb8c458d	TransactionCompletedEvent	PAYMENT	DEP-1796020841929-595	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:40:43.916302	{}	payment-service	\N	\N	\N	\N	\N	\N
30d003ef-6968-4ca2-ae1e-ef9666986b64	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:40:44.222893	{}	wallet-service	\N	\N	DEP-1796020843988-421	\N	\N	\N
7f80625a-134d-4193-aa70-369b742a55d1	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796020843988-421	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-30 06:40:44.284719	{}	payment-service	\N	\N	\N	\N	\N	\N
5eaf17ca-0fb8-428d-a17b-5bdb3d671e1a	TransactionCompletedEvent	PAYMENT	DEP-1796020843988-421	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:40:44.498992	{}	payment-service	\N	\N	\N	\N	\N	\N
6e924ed2-c99c-4c8c-b66e-1cc89c678fae	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:40:45.99827	{}	wallet-service	\N	\N	2a5208f8-580d-4051-b462-bf1d8fc202b3	\N	\N	\N
b8ce273f-b7cf-4c28-80fa-399eacacdbe7	TransactionInitiatedEvent	PAYMENT	2a5208f8-580d-4051-b462-bf1d8fc202b3	payment-service: TransactionInitiatedEvent	\N	2026-11-30 06:40:46.048783	{}	payment-service	\N	\N	\N	\N	\N	\N
1a47a38c-7d69-4ec4-a863-d0d755ac2623	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:40:46.166077	{}	wallet-service	\N	\N	2a5208f8-580d-4051-b462-bf1d8fc202b3	\N	\N	\N
fa975b71-f028-4664-98a0-9e00a7427ddc	TransactionCompletedEvent	PAYMENT	2a5208f8-580d-4051-b462-bf1d8fc202b3	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:40:46.576177	{}	payment-service	\N	\N	\N	\N	\N	\N
e06115ec-5ecd-48a3-9eda-50fb7c59eb0e	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:40:48.500807	{}	notification-service	\N	\N	DEP-1796020841929-595	\N	\N	\N
d959eb6d-b9c8-4a51-a6b7-2b5a58e02d5b	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:40:48.500803	{}	notification-service	\N	\N	2a5208f8-580d-4051-b462-bf1d8fc202b3	\N	\N	\N
9a7e170f-f7df-4a0b-b680-e0ec67f251c5	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:40:48.510426	{}	notification-service	\N	\N	DEP-1796020841929-595	\N	\N	\N
1272de1e-a8b8-4214-a71d-c4feeb22a2a2	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:40:49.882637	{}	notification-service	\N	\N	2a5208f8-580d-4051-b462-bf1d8fc202b3	\N	\N	\N
06e03e52-0b0b-4dcb-8598-7cb70b6382e2	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:40:49.895787	{}	notification-service	\N	\N	DEP-1796020843988-421	\N	\N	\N
214f7e49-73a9-4413-b85d-f0d089d99633	USER_REGISTERED	USER	782ae04c-6879-43be-b751-88ee70be402e	identity-service: USER_REGISTERED	\N	2026-11-30 06:41:40.078046	{}	identity-service	\N	\N	\N	\N	\N	\N
f91cdf2f-71d2-4a67-b54d-79b288189204	USER_REGISTERED	USER	602c303e-c5cb-468f-a318-0e734fab8922	identity-service: USER_REGISTERED	\N	2026-11-30 06:41:40.405587	{}	identity-service	\N	\N	\N	\N	\N	\N
5564174c-ea0a-4c38-bffe-b42be0f1b942	USER_REGISTERED	USER	b767a75a-adae-4857-8892-c46020766688	identity-service: USER_REGISTERED	\N	2026-11-30 06:41:40.567378	{}	identity-service	\N	\N	\N	\N	\N	\N
73ccc93c-9c20-40a7-bd7a-27bb0286c5e2	USER_REGISTERED	USER	439c52f1-7300-4545-aa85-bb777882e285	identity-service: USER_REGISTERED	\N	2026-11-30 06:42:22.310946	{}	identity-service	\N	\N	\N	\N	\N	\N
1fcb7a52-c075-4b22-bee7-55ec4aef434a	USER_REGISTERED	USER	81890f3f-4c59-41c0-ae49-8306933387a6	identity-service: USER_REGISTERED	\N	2026-11-30 06:42:22.651807	{}	identity-service	\N	\N	\N	\N	\N	\N
257068f7-51c0-4e10-97ff-0f9553aa3ca6	USER_REGISTERED	USER	0abe58f9-89f3-4b99-829e-b7eabb4602b4	identity-service: USER_REGISTERED	\N	2026-11-30 06:42:22.783523	{}	identity-service	\N	\N	\N	\N	\N	\N
de1bad03-2d6f-4a88-ae7a-002d05813b6c	WALLET_BALANCE_CHANGED	WALLET	baadf17e-43c3-4a67-9f25-3897ad658c14	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:42:28.099389	{}	wallet-service	\N	\N	DEP-1796020948079-244	\N	\N	\N
3875ac9f-7e62-4ce3-a49a-d7092d314f73	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796020948079-244	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-30 06:42:28.119501	{}	payment-service	\N	\N	\N	\N	\N	\N
7c8cb4c3-c441-4ded-90c7-f5542b3385a7	NOTIFICATION_CREATED	NOTIFICATION	439c52f1-7300-4545-aa85-bb777882e285	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:42:28.154048	{}	notification-service	\N	\N	DEP-1796020948079-244	\N	\N	\N
39a11c3e-ee35-4b50-a3f2-6759767c78e7	TransactionCompletedEvent	PAYMENT	DEP-1796020948079-244	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:42:28.480377	{}	payment-service	\N	\N	\N	\N	\N	\N
a0cbd48b-50cb-49b5-b28e-20abb8aaaafd	USER_REGISTERED	USER	d978916d-e67a-4309-bcc1-7b141cc14f2f	identity-service: USER_REGISTERED	\N	2026-11-30 06:53:10.423736	{}	identity-service	\N	\N	\N	\N	\N	\N
64bcd703-5306-4688-a103-0d9922008a01	USER_REGISTERED	USER	155d4b64-bbd0-409b-94c6-661299ff624c	identity-service: USER_REGISTERED	\N	2026-11-30 06:53:10.950866	{}	identity-service	\N	\N	\N	\N	\N	\N
53b2fa41-10ac-4a33-aeb8-e752740e5865	TransactionInitiatedEvent	PAYMENT	5bc4d06a-0bcc-43f7-b200-f1333deded92	payment-service: TransactionInitiatedEvent	\N	2026-11-30 06:53:11.920348	{}	payment-service	\N	\N	\N	\N	\N	\N
47934a9b-5aba-40a0-8172-cdf447a8b445	TransactionFailedEvent	PAYMENT	5bc4d06a-0bcc-43f7-b200-f1333deded92	payment-service: TransactionFailedEvent	\N	2026-11-30 06:53:12.124183	{}	payment-service	\N	\N	\N	\N	\N	\N
9bc3eea9-0381-4964-beca-d8587b445d5b	TransactionInitiatedEvent	PAYMENT	ca6e7bcb-c6c8-4723-9dae-fe78af3536a5	payment-service: TransactionInitiatedEvent	\N	2026-11-30 06:53:12.675319	{}	payment-service	\N	\N	\N	\N	\N	\N
1e54b2c2-30d6-419b-9c7c-786f024335e9	TransactionFailedEvent	PAYMENT	ca6e7bcb-c6c8-4723-9dae-fe78af3536a5	payment-service: TransactionFailedEvent	\N	2026-11-30 06:53:13.089684	{}	payment-service	\N	\N	\N	\N	\N	\N
50b053c7-dd9c-46f6-86fe-6646430e870a	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:53:34.67924	{}	wallet-service	\N	\N	a2c3fe7d-52dd-4387-8c85-ba0490df1e89	\N	\N	\N
8e15f915-83b3-4615-86bb-d96982809c60	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:53:34.76653	{}	notification-service	\N	\N	a2c3fe7d-52dd-4387-8c85-ba0490df1e89	\N	\N	\N
db411b9e-6101-4090-94d0-ca3e346810d2	TransactionCompletedEvent	PAYMENT	a2c3fe7d-52dd-4387-8c85-ba0490df1e89	payment-service: TransactionCompletedEvent	\N	2026-11-30 06:53:35.248883	{}	payment-service	\N	\N	\N	\N	\N	\N
09dfb5db-948b-496b-88ba-ecd030ae2d38	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:53:36.350186	{}	wallet-service	\N	\N	737daf72-35ae-4e34-aa93-a8e080cbdb87	\N	\N	\N
950e5097-7817-4d20-9bdc-e8c2c4439d62	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:53:36.406517	{}	notification-service	\N	\N	737daf72-35ae-4e34-aa93-a8e080cbdb87	\N	\N	\N
77f3da9b-271f-41d4-928f-6a780ce9f603	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:53:36.498336	{}	wallet-service	\N	\N	122a5628-bb9b-490d-a501-5acac9197e4f	\N	\N	\N
3c9b8564-8ab7-4a97-967d-b0a4cb3ab298	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:53:36.586065	{}	notification-service	\N	\N	122a5628-bb9b-490d-a501-5acac9197e4f	\N	\N	\N
41b17146-6dd3-4ed1-a287-e120c9417ee7	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:53:37.960069	{}	wallet-service	\N	\N	SAV_OPN_c5b577746c774588843c	\N	\N	\N
1e2e00c7-5c19-4a65-9bf9-469c1bc5e17a	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:53:38.007183	{}	notification-service	\N	\N	SAV_OPN_c5b577746c774588843c	\N	\N	\N
45adbbdf-2ea6-4a17-8a48-d1e0d570e466	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:53:39.299418	{}	wallet-service	\N	\N	SAV_SET_0b6e18ed427641f6a704	\N	\N	\N
e21cc644-eedb-469a-bfb2-51a55325895a	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:53:39.375783	{}	notification-service	\N	\N	SAV_SET_0b6e18ed427641f6a704	\N	\N	\N
85c611dc-13d6-4332-8d09-0a1f2bf5710c	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 06:53:47.923599	{}	wallet-service	\N	\N	TXN_LOTTERY_47A9A46B	\N	\N	\N
ae4498c4-52dd-459f-a3dc-4f7faa88d4ae	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 06:53:47.944908	{}	notification-service	\N	\N	TXN_LOTTERY_47A9A46B	\N	\N	\N
b632d6fc-75b3-44df-80f6-d39879f462be	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 07:00:11.558486	{}	wallet-service	\N	\N	61127dd4-3080-4d89-9633-86b8ead85247	\N	\N	\N
c85af6e6-ef4d-43a9-8737-dcdcc79ced92	TransactionInitiatedEvent	PAYMENT	61127dd4-3080-4d89-9633-86b8ead85247	payment-service: TransactionInitiatedEvent	\N	2026-11-30 07:00:11.572553	{}	payment-service	\N	\N	\N	\N	\N	\N
ab58d366-879d-45f2-8f34-9a23f563e826	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 07:00:11.58144	{}	wallet-service	\N	\N	61127dd4-3080-4d89-9633-86b8ead85247	\N	\N	\N
456c1715-2b0b-4782-8732-3382b6b629ca	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 07:00:11.591813	{}	notification-service	\N	\N	61127dd4-3080-4d89-9633-86b8ead85247	\N	\N	\N
6c8356d3-3b29-4043-a4e7-6b937577f4e2	TransactionCompletedEvent	PAYMENT	61127dd4-3080-4d89-9633-86b8ead85247	payment-service: TransactionCompletedEvent	\N	2026-11-30 07:00:12.08579	{}	payment-service	\N	\N	\N	\N	\N	\N
26f35d75-f183-4483-99eb-92c5f220f5da	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 07:00:12.889108	{}	notification-service	\N	\N	61127dd4-3080-4d89-9633-86b8ead85247	\N	\N	\N
1d8287f5-f938-43b6-aac3-2eb2a149326b	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-11-30 07:06:58.921253	{}	wallet-service	\N	\N	DEP-1796022412961-343	\N	\N	\N
abf6c67a-8a2a-47ba-8bdf-3c3a9f0c7e29	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796022412961-343	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-11-30 07:06:58.933247	{}	payment-service	\N	\N	\N	\N	\N	\N
814bf010-2371-4cde-8f36-108ab16cb118	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-11-30 07:06:58.939406	{}	notification-service	\N	\N	DEP-1796022412961-343	\N	\N	\N
1893aea0-583f-437a-bd2a-a761e995f2f9	TransactionCompletedEvent	PAYMENT	DEP-1796022412961-343	payment-service: TransactionCompletedEvent	\N	2026-11-30 07:06:59.102079	{}	payment-service	\N	\N	\N	\N	\N	\N
0a31e435-003d-4f7a-af8b-58d715fa94a3	TransactionInitiatedEvent	PAYMENT	64945a90-ee59-45a5-a059-41177ccdf0ae	payment-service: TransactionInitiatedEvent	\N	2026-12-01 17:34:08.040977	{}	payment-service	\N	\N	\N	\N	\N	\N
c84803ff-46e6-4191-b2bc-54107618c67f	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 17:34:09.614949	{}	wallet-service	\N	\N	64945a90-ee59-45a5-a059-41177ccdf0ae	\N	\N	\N
831ef7d7-2222-4979-bab8-85d32d675700	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 17:34:09.931891	{}	wallet-service	\N	\N	64945a90-ee59-45a5-a059-41177ccdf0ae	\N	\N	\N
7da29f86-578f-4d72-bbd3-282dc1b6d60d	TransactionCompletedEvent	PAYMENT	64945a90-ee59-45a5-a059-41177ccdf0ae	payment-service: TransactionCompletedEvent	\N	2026-12-01 17:34:10.255058	{}	payment-service	\N	\N	\N	\N	\N	\N
32986535-576a-42b2-8583-7b1e87a9850b	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 17:34:10.133817	{}	notification-service	\N	\N	64945a90-ee59-45a5-a059-41177ccdf0ae	\N	\N	\N
691c72bc-6d49-4323-8900-a8776e08b8c1	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 17:34:12.345271	{}	notification-service	\N	\N	64945a90-ee59-45a5-a059-41177ccdf0ae	\N	\N	\N
ab5cd34b-f013-4b92-8271-a3a981124848	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:09:19.800085	{}	wallet-service	\N	\N	DEP-1796148559602-737	\N	\N	\N
c6bd60f4-19ae-4895-8679-3bbc7d346640	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:09:19.862164	{}	notification-service	\N	\N	DEP-1796148559602-737	\N	\N	\N
ed3a8322-2944-4d97-922e-47af06b5c740	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796148559602-737	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-01 18:09:19.863497	{}	payment-service	\N	\N	\N	\N	\N	\N
a39196d3-0dc1-46b0-a735-e2b71bb150c2	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:09:20.189887	{}	wallet-service	\N	\N	DEP-1796148560040-458	\N	\N	\N
6d7d9300-622d-47d9-b296-4fece7426055	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796148560040-458	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-01 18:09:20.205086	{}	payment-service	\N	\N	\N	\N	\N	\N
aad00a63-7175-488d-8006-060912fa31f0	TransactionCompletedEvent	PAYMENT	DEP-1796148559602-737	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:09:20.206851	{}	payment-service	\N	\N	\N	\N	\N	\N
faee4de5-82ce-4949-b1b4-d4b6a9e496e6	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:09:20.223223	{}	notification-service	\N	\N	DEP-1796148560040-458	\N	\N	\N
e4601298-527f-4eb6-8d74-91d4647c6f2d	TransactionCompletedEvent	PAYMENT	DEP-1796148560040-458	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:09:20.719581	{}	payment-service	\N	\N	\N	\N	\N	\N
e0802f21-f834-4e2a-a256-615520fe8277	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:09:21.625906	{}	wallet-service	\N	\N	e0bfef43-20c4-4e3b-8edf-929738f07111	\N	\N	\N
3bf8aa6f-336b-4768-83d0-2cabfd590bd4	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:09:21.667806	{}	notification-service	\N	\N	e0bfef43-20c4-4e3b-8edf-929738f07111	\N	\N	\N
585d5bde-27ca-489e-a41f-f4246fe66924	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:09:21.663798	{}	wallet-service	\N	\N	e0bfef43-20c4-4e3b-8edf-929738f07111	\N	\N	\N
37ca487d-49a9-439d-a93e-c3487fee4ac9	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:09:21.703723	{}	notification-service	\N	\N	e0bfef43-20c4-4e3b-8edf-929738f07111	\N	\N	\N
863287f6-d253-44b7-85a3-463a720ac631	TransactionInitiatedEvent	PAYMENT	e0bfef43-20c4-4e3b-8edf-929738f07111	payment-service: TransactionInitiatedEvent	\N	2026-12-01 18:09:21.740294	{}	payment-service	\N	\N	\N	\N	\N	\N
7503b8d9-27d6-4fe2-87c9-bb427153011e	TransactionCompletedEvent	PAYMENT	e0bfef43-20c4-4e3b-8edf-929738f07111	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:09:21.753168	{}	payment-service	\N	\N	\N	\N	\N	\N
0e02417c-5f40-4950-83ac-c5505106fbd2	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:16:25.520435	{}	wallet-service	\N	\N	d0ad7f04-27e2-4961-9a7a-d13a89438481	\N	\N	\N
695fe099-2cee-4b0f-929e-d2bc5d3b78d4	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:16:25.56715	{}	notification-service	\N	\N	d0ad7f04-27e2-4961-9a7a-d13a89438481	\N	\N	\N
eba02c0b-4e39-45a1-83b0-ae0856c8d32b	TransactionCompletedEvent	PAYMENT	d0ad7f04-27e2-4961-9a7a-d13a89438481	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:16:25.704567	{}	payment-service	\N	\N	\N	\N	\N	\N
60e03073-08e5-4a7a-becc-3f81018db0e7	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:16:25.92003	{}	wallet-service	\N	\N	2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	\N	\N	\N
a997c608-92b3-4fb8-8ebb-394959c4ccbe	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:16:25.961918	{}	notification-service	\N	\N	2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	\N	\N	\N
37f705c1-3b11-4ce5-be1f-7a61a600b225	TransactionCompletedEvent	PAYMENT	2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:16:26.215568	{}	payment-service	\N	\N	\N	\N	\N	\N
767ef144-de7c-4800-9918-a89f7589a901	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:16:26.291318	{}	wallet-service	\N	\N	177d6176-a985-483b-bc94-46b5497ed7c1	\N	\N	\N
226e306a-781c-497c-be8b-dd1c05807776	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:16:26.333468	{}	notification-service	\N	\N	177d6176-a985-483b-bc94-46b5497ed7c1	\N	\N	\N
4141d5ca-b139-4593-aad2-1798957992ce	TransactionCompletedEvent	PAYMENT	177d6176-a985-483b-bc94-46b5497ed7c1	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:16:26.755717	{}	payment-service	\N	\N	\N	\N	\N	\N
87b6a6bb-7a6a-46dc-a2d3-5a9cd1e2f13b	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:18:40.771588	{}	wallet-service	\N	\N	6f80c2b3-690a-4e0b-bc82-59feabab7197	\N	\N	\N
5c371076-c11a-4f2b-bf92-9fe0d05d7140	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:18:40.826655	{}	notification-service	\N	\N	6f80c2b3-690a-4e0b-bc82-59feabab7197	\N	\N	\N
afa77d95-0d78-4f74-8aad-e9d81b2cc920	TransactionCompletedEvent	PAYMENT	6f80c2b3-690a-4e0b-bc82-59feabab7197	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:18:41.074138	{}	payment-service	\N	\N	\N	\N	\N	\N
13ac435b-d55e-43aa-ae9d-07e29ec19901	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:19:01.261658	{}	wallet-service	\N	\N	8343f9eb-03fb-4461-ac48-fabf094e82f4	\N	\N	\N
68f495cb-20a1-4d67-b449-20c1f04cf271	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:19:01.285335	{}	notification-service	\N	\N	8343f9eb-03fb-4461-ac48-fabf094e82f4	\N	\N	\N
fe3852c1-ad0c-4b31-a26b-28617c427e6a	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:19:01.484938	{}	wallet-service	\N	\N	b7566003-59e9-4d96-a669-838e4651e329	\N	\N	\N
b616ece7-ec01-4275-8cc4-ade3ee969d18	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:19:01.50672	{}	notification-service	\N	\N	b7566003-59e9-4d96-a669-838e4651e329	\N	\N	\N
8bbf3d4b-29dc-49a4-97d5-a4012af38417	TransactionCompletedEvent	PAYMENT	8343f9eb-03fb-4461-ac48-fabf094e82f4	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:19:01.664444	{}	payment-service	\N	\N	\N	\N	\N	\N
3d9ccdcd-bf45-4420-9244-4a99eb372104	TransactionCompletedEvent	PAYMENT	b7566003-59e9-4d96-a669-838e4651e329	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:19:01.681833	{}	payment-service	\N	\N	\N	\N	\N	\N
8b13ee02-a874-471b-b5b4-858a4640c11c	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:19:01.815298	{}	wallet-service	\N	\N	22cf183a-cdf3-4306-b7b2-941eecc457d0	\N	\N	\N
b7f11e8a-90d9-4434-a5cd-8b7e1b97d706	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:19:01.877724	{}	notification-service	\N	\N	22cf183a-cdf3-4306-b7b2-941eecc457d0	\N	\N	\N
ab9f6429-b8eb-4d62-949a-f8d91a2f20c4	TransactionCompletedEvent	PAYMENT	22cf183a-cdf3-4306-b7b2-941eecc457d0	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:19:02.203302	{}	payment-service	\N	\N	\N	\N	\N	\N
885339cb-a600-4e02-8204-5ea69ba1ee31	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:25:49.503383	{}	wallet-service	\N	\N	DEP-1796149549480-169	\N	\N	\N
459acb97-5920-4049-8b96-7aa6b9a36542	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796149549480-169	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-01 18:25:49.519622	{}	payment-service	\N	\N	\N	\N	\N	\N
b8e818ed-3f78-440a-9d70-b56d11b706d4	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:25:49.524405	{}	notification-service	\N	\N	DEP-1796149549480-169	\N	\N	\N
087f87b8-1445-439e-b237-880445a4ebb7	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:25:49.708343	{}	wallet-service	\N	\N	DEP-1796149549587-893	\N	\N	\N
6887b6a1-b7f7-4f29-bde8-8e6b87872a9c	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796149549587-893	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-01 18:25:49.72137	{}	payment-service	\N	\N	\N	\N	\N	\N
b004e834-ade6-4475-99ee-8112f953837d	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:25:49.734336	{}	notification-service	\N	\N	DEP-1796149549587-893	\N	\N	\N
2bd3bea8-cb88-4e39-8cd8-1eb3ad858570	TransactionCompletedEvent	PAYMENT	DEP-1796149549480-169	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:25:50.029736	{}	payment-service	\N	\N	\N	\N	\N	\N
c08c9ae3-b1fa-4ea2-9e41-d29455468737	TransactionCompletedEvent	PAYMENT	DEP-1796149549587-893	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:25:50.03767	{}	payment-service	\N	\N	\N	\N	\N	\N
e227febc-1100-42f5-a482-d7beae869543	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:25:50.478554	{}	wallet-service	\N	\N	b6be0ad6-3eff-4978-9e82-731cd38f6351	\N	\N	\N
33be5692-f014-4dcd-b35b-ac70bd6099d3	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:25:50.48854	{}	notification-service	\N	\N	b6be0ad6-3eff-4978-9e82-731cd38f6351	\N	\N	\N
43f10cc0-21f0-4652-8bd6-be461220ddcb	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:25:50.495683	{}	wallet-service	\N	\N	b6be0ad6-3eff-4978-9e82-731cd38f6351	\N	\N	\N
7ba42998-6ebb-4f4b-816b-f59cca9d9692	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:25:50.508118	{}	notification-service	\N	\N	b6be0ad6-3eff-4978-9e82-731cd38f6351	\N	\N	\N
b450e3d2-15aa-478b-a8d8-97a38a34b58f	TransactionInitiatedEvent	PAYMENT	b6be0ad6-3eff-4978-9e82-731cd38f6351	payment-service: TransactionInitiatedEvent	\N	2026-12-01 18:25:50.552046	{}	payment-service	\N	\N	\N	\N	\N	\N
af8e7af1-8835-42f1-91ee-5d37fe03a59b	TransactionCompletedEvent	PAYMENT	b6be0ad6-3eff-4978-9e82-731cd38f6351	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:25:50.561122	{}	payment-service	\N	\N	\N	\N	\N	\N
67d25f56-5c2a-456e-a1a9-b05e34e226a0	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:32:17.831678	{}	wallet-service	\N	\N	DEP-1796149937806-805	\N	\N	\N
391c164d-496a-49ed-85f8-fb9f179aed5c	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796149937806-805	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-01 18:32:17.842371	{}	payment-service	\N	\N	\N	\N	\N	\N
86c6b55d-3fbb-41f1-9caf-004bfa6b6f4e	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:32:17.842679	{}	notification-service	\N	\N	DEP-1796149937806-805	\N	\N	\N
ba07707e-c497-479d-a23b-5e0e74e1cf0c	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:32:18.083123	{}	wallet-service	\N	\N	DEP-1796149937954-997	\N	\N	\N
31597660-f153-4ae1-936b-57d034658749	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:32:18.094528	{}	notification-service	\N	\N	DEP-1796149937954-997	\N	\N	\N
36b49647-c22e-4d85-adb7-57db8504419e	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796149937954-997	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-01 18:32:18.097965	{}	payment-service	\N	\N	\N	\N	\N	\N
34c44214-8d75-4577-a5b4-cb1ce236af63	TransactionCompletedEvent	PAYMENT	DEP-1796149937806-805	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:32:18.331084	{}	payment-service	\N	\N	\N	\N	\N	\N
b01ffd78-1062-4fb5-b82d-a3d83b35263b	TransactionCompletedEvent	PAYMENT	DEP-1796149937954-997	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:32:18.343707	{}	payment-service	\N	\N	\N	\N	\N	\N
285f4e25-0ba2-4043-b432-0b402215b322	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:32:19.026474	{}	wallet-service	\N	\N	8d1a0209-473f-45e2-ab7f-7c1273aa1829	\N	\N	\N
2d53af11-608d-4229-95df-a98b716ef82b	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:32:19.047728	{}	notification-service	\N	\N	8d1a0209-473f-45e2-ab7f-7c1273aa1829	\N	\N	\N
efb3a5d9-8215-4acc-8b55-cf7b72dedb19	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-01 18:32:19.072764	{}	wallet-service	\N	\N	8d1a0209-473f-45e2-ab7f-7c1273aa1829	\N	\N	\N
2adfe4cc-710b-4afb-a6f9-15d0222b78cb	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-01 18:32:19.092266	{}	notification-service	\N	\N	8d1a0209-473f-45e2-ab7f-7c1273aa1829	\N	\N	\N
3a30b05e-3072-4618-9cf6-091d4748f62d	TransactionInitiatedEvent	PAYMENT	8d1a0209-473f-45e2-ab7f-7c1273aa1829	payment-service: TransactionInitiatedEvent	\N	2026-12-01 18:32:19.36721	{}	payment-service	\N	\N	\N	\N	\N	\N
be7ec17b-2e13-4a76-9daa-32b92c8ab71d	TransactionCompletedEvent	PAYMENT	8d1a0209-473f-45e2-ab7f-7c1273aa1829	payment-service: TransactionCompletedEvent	\N	2026-12-01 18:32:19.375406	{}	payment-service	\N	\N	\N	\N	\N	\N
b028b49c-ad23-4ba7-a33a-bbdeeffac42b	USER_REGISTERED	USER	071db3c5-1d9d-4837-9f7d-a5552b08c1c4	identity-service: USER_REGISTERED	\N	2026-12-02 14:12:22.223253	{}	identity-service	\N	\N	\N	\N	\N	\N
c63936f2-f2d7-4255-a29f-897985d10cdf	USER_REGISTERED	USER	5e495757-bab1-48ad-86fc-d65e1e026d8a	identity-service: USER_REGISTERED	\N	2026-12-02 14:12:24.184667	{}	identity-service	\N	\N	\N	\N	\N	\N
d8162d17-00b0-4456-874a-d5cb4cd8ba85	TransactionInitiatedEvent	PAYMENT	76f759dc-ff6a-432e-93c7-8a9ceab49556	payment-service: TransactionInitiatedEvent	\N	2026-12-02 14:12:30.145585	{}	payment-service	\N	\N	\N	\N	\N	\N
16a65032-8d7b-41e4-af59-9e7505e4ec92	TransactionFailedEvent	PAYMENT	76f759dc-ff6a-432e-93c7-8a9ceab49556	payment-service: TransactionFailedEvent	\N	2026-12-02 14:12:30.77326	{}	payment-service	\N	\N	\N	\N	\N	\N
756d34fc-9ba9-47a9-9914-769c08f0bf05	TransactionInitiatedEvent	PAYMENT	56851774-c543-4636-9bbf-b38681f28b35	payment-service: TransactionInitiatedEvent	\N	2026-12-02 14:12:31.370668	{}	payment-service	\N	\N	\N	\N	\N	\N
acd9d791-3a1a-46aa-b598-7fe74aef815b	TransactionFailedEvent	PAYMENT	56851774-c543-4636-9bbf-b38681f28b35	payment-service: TransactionFailedEvent	\N	2026-12-02 14:12:31.398636	{}	payment-service	\N	\N	\N	\N	\N	\N
e7141f15-cb41-4b4d-a77c-ea1f472be130	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-02 14:12:34.095909	{}	wallet-service	\N	\N	84ff34d6-276a-42f1-a6b7-02f075e7b137	\N	\N	\N
9a0325b6-a6ea-457c-91a9-1b587ce4d75f	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-02 14:12:35.309534	{}	notification-service	\N	\N	84ff34d6-276a-42f1-a6b7-02f075e7b137	\N	\N	\N
d19dea97-2cd0-461c-996e-91a301758379	BANNER_CREATED	PROMOTION_BANNER	1137153a-0645-4a49-ade8-4bce2c60e4f1	notification-service: BANNER_CREATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:19:07.12304	{}	notification-service	\N	\N	\N	\N	\N	Tạo banner mới: E2E Banner Test
d6e30f36-6d99-44f6-8af1-a23a694e7bcc	BANNER_UPDATED	PROMOTION_BANNER	1137153a-0645-4a49-ade8-4bce2c60e4f1	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:19:07.233247	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: E2E Banner Updated
7f8d8acb-5104-42ba-a60d-42cf5543887f	BANNER_DELETED	PROMOTION_BANNER	1137153a-0645-4a49-ade8-4bce2c60e4f1	notification-service: BANNER_DELETED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:19:07.329492	{}	notification-service	\N	\N	\N	\N	\N	Xóa mềm banner: E2E Banner Updated
9011b3f2-ba7b-4fd2-83ff-68cd8e269444	BANNER_CREATED	PROMOTION_BANNER	1aacf82e-6395-4e58-8cb8-d8a56a0c32f7	notification-service: BANNER_CREATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:21:51.737446	{}	notification-service	\N	\N	\N	\N	\N	Tạo banner mới: Verify Audit Banner
5f626897-b11a-4605-858e-2a8f37fde9bb	BANNER_UPDATED	PROMOTION_BANNER	1aacf82e-6395-4e58-8cb8-d8a56a0c32f7	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:21:51.868672	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: Verify Audit Banner Updated
b5359520-c8a3-4fd4-81bc-2d18c4ccfdd7	BANNER_TOGGLED	PROMOTION_BANNER	1aacf82e-6395-4e58-8cb8-d8a56a0c32f7	notification-service: BANNER_TOGGLED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:21:51.909264	{}	notification-service	\N	\N	\N	\N	\N	Tạm ẩn banner: Verify Audit Banner Updated
2204b156-21f8-4f9a-b600-d33607da95a3	BANNER_DELETED	PROMOTION_BANNER	1aacf82e-6395-4e58-8cb8-d8a56a0c32f7	notification-service: BANNER_DELETED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:21:51.931795	{}	notification-service	\N	\N	\N	\N	\N	Xóa mềm banner: Verify Audit Banner Updated
55e9faae-b59f-42b3-9c6f-77d099b159b5	BANNER_UPDATED	PROMOTION_BANNER	a94b0ad2-6cd2-4c6a-8ff9-160639ba668a	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:23:59.09272	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: Chào Bạn Mới — Nạp Tiền Đầu Tiên
5ea6571a-9abf-4373-9953-299b032bdb9a	BANNER_UPDATED	PROMOTION_BANNER	a94b0ad2-6cd2-4c6a-8ff9-160639ba668a	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:26:52.166118	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: Chào Bạn Mới — Nạp Tiền Đầu Tiên
b4fde573-d16b-49a2-945a-8c4da09bb9fe	BANNER_CREATED	PROMOTION_BANNER	fdd2d845-a227-4d0c-9648-951a1504277f	notification-service: BANNER_CREATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:28:23.847442	{}	notification-service	\N	\N	\N	\N	\N	Tạo banner mới: Banner Overlay Test
739e54d7-7141-4802-87e4-9236e1333d5e	BANNER_DELETED	PROMOTION_BANNER	fdd2d845-a227-4d0c-9648-951a1504277f	notification-service: BANNER_DELETED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:28:24.031165	{}	notification-service	\N	\N	\N	\N	\N	Xóa mềm banner: Banner Overlay Test
982f9363-d070-4606-8450-acb97a77fe39	BANNER_UPDATED	PROMOTION_BANNER	a94b0ad2-6cd2-4c6a-8ff9-160639ba668a	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-02 16:33:12.806603	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: C
987bf2dc-03b9-4fb0-80af-9032602356d7	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-02 16:54:39.467164	{}	wallet-service	\N	\N	b688ac4c-9fe6-47e5-9062-223308b3bb88	\N	\N	\N
372d67d5-0b02-40ed-af0f-6b8a793c4c00	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-02 16:54:39.496326	{}	wallet-service	\N	\N	b688ac4c-9fe6-47e5-9062-223308b3bb88	\N	\N	\N
a7caffc8-2a82-4c11-9e8a-c411fda7f47c	TransactionInitiatedEvent	PAYMENT	b688ac4c-9fe6-47e5-9062-223308b3bb88	payment-service: TransactionInitiatedEvent	\N	2026-12-02 16:54:39.611311	{}	payment-service	\N	\N	\N	\N	\N	\N
14c0eebd-5d8e-4fac-9784-239f2d96287e	TransactionCompletedEvent	PAYMENT	b688ac4c-9fe6-47e5-9062-223308b3bb88	payment-service: TransactionCompletedEvent	\N	2026-12-02 16:54:39.619354	{}	payment-service	\N	\N	\N	\N	\N	\N
304dc426-57a8-4f48-85cd-826f79965a40	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-02 16:54:39.648018	{}	notification-service	\N	\N	b688ac4c-9fe6-47e5-9062-223308b3bb88	\N	\N	\N
101c69d1-61bf-4b3a-984d-bf5326a4aef1	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-02 16:54:40.891008	{}	notification-service	\N	\N	b688ac4c-9fe6-47e5-9062-223308b3bb88	\N	\N	\N
ab0824b0-4177-4b24-a54f-a6d00340f843	BANNER_CREATED	PROMOTION_BANNER	fb6d9064-8785-4217-8ee8-d857aaac11cf	notification-service: BANNER_CREATED	m0000001-0000-0000-0000-000000000001	2026-12-03 11:42:24.942167	{}	notification-service	\N	\N	\N	\N	\N	Tạo banner mới: Banner /referral
52304de8-e19a-4443-9463-e0a465dc4ca1	BANNER_DELETED	PROMOTION_BANNER	fb6d9064-8785-4217-8ee8-d857aaac11cf	notification-service: BANNER_DELETED	m0000001-0000-0000-0000-000000000001	2026-12-03 11:42:25.129484	{}	notification-service	\N	\N	\N	\N	\N	Xóa mềm banner: Banner /referral
23628702-c1dd-4ed5-bee4-8a92950b02b6	TransactionInitiatedEvent	PAYMENT	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	payment-service: TransactionInitiatedEvent	\N	2026-12-03 11:57:16.559672	{}	payment-service	\N	\N	\N	\N	\N	\N
2e547258-ee17-4905-b561-f97e917a568c	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 11:57:17.279839	{}	wallet-service	\N	\N	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	\N	\N	\N
3a5b0daf-08b2-4cbc-b308-72f7b7846f14	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 11:57:17.385281	{}	wallet-service	\N	\N	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	\N	\N	\N
ff4d7e87-7186-4503-901e-977274a99a16	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 11:57:17.45601	{}	notification-service	\N	\N	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	\N	\N	\N
7b2a4a28-cd72-4d5f-9454-230d179d163a	TransactionCompletedEvent	PAYMENT	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	payment-service: TransactionCompletedEvent	\N	2026-12-03 11:57:17.60526	{}	payment-service	\N	\N	\N	\N	\N	\N
21176bfa-0e06-4c27-8c08-f78e566b5601	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 11:57:18.556592	{}	notification-service	\N	\N	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	\N	\N	\N
87f3dcf7-2953-4a59-8c9f-5103b815ce66	USER_REGISTERED	USER	a918bf01-fd79-49f0-b8fc-3b0967e12112	identity-service: USER_REGISTERED	\N	2026-12-03 11:58:20.871719	{}	identity-service	\N	\N	\N	\N	\N	\N
9d3d5350-ea96-464a-a840-3e16882770b7	USER_REGISTERED	USER	3926c0f5-caf0-4e69-8a3e-85396e5a07be	identity-service: USER_REGISTERED	\N	2026-12-03 12:46:24.327797	{}	identity-service	\N	\N	\N	\N	\N	\N
3407edda-54e6-49f1-a51c-b426fdf76b74	USER_REGISTERED	USER	8171ce37-a8dc-401d-b19a-11dfdea74a98	identity-service: USER_REGISTERED	\N	2026-12-03 12:46:24.654355	{}	identity-service	\N	\N	\N	\N	\N	\N
9628ce9e-1e31-497d-bd6b-2257ff6a6323	TransactionInitiatedEvent	PAYMENT	c3b91479-c708-4f69-88cd-40d6bb99c5e6	payment-service: TransactionInitiatedEvent	\N	2026-12-03 12:46:25.618926	{}	payment-service	\N	\N	\N	\N	\N	\N
e74c8684-f8aa-490b-bbb3-7da5d8c383e2	TransactionFailedEvent	PAYMENT	c3b91479-c708-4f69-88cd-40d6bb99c5e6	payment-service: TransactionFailedEvent	\N	2026-12-03 12:46:25.651707	{}	payment-service	\N	\N	\N	\N	\N	\N
6564a68f-9096-4fd0-a831-1560e64dc6f5	TransactionInitiatedEvent	PAYMENT	83f341c6-7b3b-4557-87ee-c98741e6d7dc	payment-service: TransactionInitiatedEvent	\N	2026-12-03 12:46:25.664443	{}	payment-service	\N	\N	\N	\N	\N	\N
6a04ac49-a76b-49e1-bbc4-f6726a314bf7	TransactionFailedEvent	PAYMENT	83f341c6-7b3b-4557-87ee-c98741e6d7dc	payment-service: TransactionFailedEvent	\N	2026-12-03 12:46:25.678341	{}	payment-service	\N	\N	\N	\N	\N	\N
0475e5e3-2dc3-4076-97b0-2d651b3e67f1	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 12:46:28.192953	{}	wallet-service	\N	\N	1943e5f7-19c5-4504-956f-ccb89deb4f40	\N	\N	\N
44a8e88d-af15-492e-bd85-cc4330fc34a1	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 12:46:28.31921	{}	notification-service	\N	\N	1943e5f7-19c5-4504-956f-ccb89deb4f40	\N	\N	\N
2dea2a9c-632b-44b7-8f72-c5d10cc6840f	TransactionCompletedEvent	PAYMENT	1943e5f7-19c5-4504-956f-ccb89deb4f40	payment-service: TransactionCompletedEvent	\N	2026-12-03 12:46:28.70946	{}	payment-service	\N	\N	\N	\N	\N	\N
de8c2333-844d-4602-bd87-9f167279c794	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 12:46:28.780258	{}	wallet-service	\N	\N	4019d11c-49c7-4423-a421-9ebea153d0d8	\N	\N	\N
cbefce4a-efe0-4abb-a7fa-3bf92b4363a3	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 12:46:28.838552	{}	notification-service	\N	\N	4019d11c-49c7-4423-a421-9ebea153d0d8	\N	\N	\N
909211db-ef12-4719-9be1-775baba2d3d7	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 12:46:29.055051	{}	wallet-service	\N	\N	116f10d5-b2f3-41aa-8735-0ef3bb336124	\N	\N	\N
e05ae619-33e9-4b9f-908c-d2e0e84b7ad8	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 12:46:29.091393	{}	notification-service	\N	\N	116f10d5-b2f3-41aa-8735-0ef3bb336124	\N	\N	\N
9fc70454-3457-44d1-9679-5632108f6761	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 12:46:29.413002	{}	wallet-service	\N	\N	SAV_OPN_42496c1b483e4818aa29	\N	\N	\N
2a22dd13-68cd-471c-858e-21b446809fa7	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 12:46:29.453481	{}	notification-service	\N	\N	SAV_OPN_42496c1b483e4818aa29	\N	\N	\N
1fb248cc-9e35-4456-8fbb-edb47afb5e1b	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 12:46:29.571162	{}	wallet-service	\N	\N	SAV_SET_5849de15afc34b25ba7b	\N	\N	\N
6d160cd6-eac1-4b9f-9525-907bb6ed026f	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 12:46:29.610944	{}	notification-service	\N	\N	SAV_SET_5849de15afc34b25ba7b	\N	\N	\N
d979ad81-18b0-4c29-abd9-355487d70036	WALLET_BALANCE_CHANGED	WALLET	11111111-1111-1111-1111-111111111111	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 12:46:31.885077	{}	wallet-service	\N	\N	TXN_LOTTERY_EC0A4D81	\N	\N	\N
0713ac91-62e8-462e-8bd0-10bcd881128d	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 12:46:31.934886	{}	notification-service	\N	\N	TXN_LOTTERY_EC0A4D81	\N	\N	\N
a185ba75-09ac-4898-ac75-505aa41884d8	TransactionInitiatedEvent	PAYMENT	1ab619f8-53aa-41d9-8589-9a752ecf9f03	payment-service: TransactionInitiatedEvent	\N	2026-12-03 14:56:12.095341	{}	payment-service	\N	\N	\N	\N	\N	\N
8938266f-f3b2-4da0-af04-621ab8609438	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 14:56:12.916477	{}	wallet-service	\N	\N	1ab619f8-53aa-41d9-8589-9a752ecf9f03	\N	\N	\N
fd832e4d-8bdf-480c-a93d-ce07875fabf8	WALLET_BALANCE_CHANGED	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 14:56:13.046116	{}	wallet-service	\N	\N	1ab619f8-53aa-41d9-8589-9a752ecf9f03	\N	\N	\N
6e98b582-eae3-4014-b7ef-3acc8a9c39ec	TransactionCompletedEvent	PAYMENT	1ab619f8-53aa-41d9-8589-9a752ecf9f03	payment-service: TransactionCompletedEvent	\N	2026-12-03 14:56:13.151354	{}	payment-service	\N	\N	\N	\N	\N	\N
97817571-2585-4101-aa8c-4deb778dcfa5	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 14:56:13.187029	{}	notification-service	\N	\N	1ab619f8-53aa-41d9-8589-9a752ecf9f03	\N	\N	\N
90d2d7dd-6c15-4d8b-b08f-5301063f8905	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 14:56:13.198404	{}	notification-service	\N	\N	1ab619f8-53aa-41d9-8589-9a752ecf9f03	\N	\N	\N
783f5812-b953-4082-b8bc-037b442123ba	NOTIFICATION_CREATED	NOTIFICATION	a918bf01-fd79-49f0-b8fc-3b0967e12112	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 14:56:14.690353	{}	notification-service	\N	\N	1ab619f8-53aa-41d9-8589-9a752ecf9f03	\N	\N	\N
1eb085bd-f892-47e4-82fd-f180feee0391	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 15:03:04.471268	{}	wallet-service	\N	\N	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	\N	\N	\N
01007be8-e787-4e64-a8bf-eeefe6ad9548	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 15:03:04.485558	{}	notification-service	\N	\N	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	\N	\N	\N
f418c041-d18e-4e6d-aff9-8fde712af7a4	WALLET_BALANCE_CHANGED	WALLET	22222222-2222-2222-2222-222222222222	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 15:03:04.48949	{}	wallet-service	\N	\N	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	\N	\N	\N
3cdae145-3f19-411c-be5a-288343af9916	TransactionInitiatedEvent	PAYMENT	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	payment-service: TransactionInitiatedEvent	\N	2026-12-03 15:03:04.622239	{}	payment-service	\N	\N	\N	\N	\N	\N
25552cfe-94a7-41fa-98c4-8ef7ef675ccc	TransactionCompletedEvent	PAYMENT	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	payment-service: TransactionCompletedEvent	\N	2026-12-03 15:03:04.631179	{}	payment-service	\N	\N	\N	\N	\N	\N
854adabb-6af8-4e10-a149-ccaf01341ac7	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 15:03:04.979118	{}	notification-service	\N	\N	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	\N	\N	\N
c7ab69fe-130f-45a8-884a-8a0d4ddd7ba2	TransactionInitiatedEvent	PAYMENT	25e05e71-f807-4970-ba5d-76d8bee9df19	payment-service: TransactionInitiatedEvent	\N	2026-12-03 17:22:45.050769	{}	payment-service	\N	\N	\N	\N	\N	\N
d8c0e8b4-90a0-489d-a8ef-e2446c2c7a15	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 17:22:45.838819	{}	wallet-service	\N	\N	25e05e71-f807-4970-ba5d-76d8bee9df19	\N	\N	\N
b6738141-dedb-49f4-b4f1-43ae8fbd24c8	WALLET_BALANCE_CHANGED	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 17:22:45.941715	{}	wallet-service	\N	\N	25e05e71-f807-4970-ba5d-76d8bee9df19	\N	\N	\N
5942279b-982c-423c-ab81-05f607433140	TransactionCompletedEvent	PAYMENT	25e05e71-f807-4970-ba5d-76d8bee9df19	payment-service: TransactionCompletedEvent	\N	2026-12-03 17:22:46.093404	{}	payment-service	\N	\N	\N	\N	\N	\N
4a0fe66b-bcf8-4b1d-b8d5-2d1853d6539e	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 17:22:46.110677	{}	notification-service	\N	\N	25e05e71-f807-4970-ba5d-76d8bee9df19	\N	\N	\N
6da1e175-53c0-4ec5-ba69-8285937abbb4	NOTIFICATION_CREATED	NOTIFICATION	a918bf01-fd79-49f0-b8fc-3b0967e12112	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 17:22:47.261735	{}	notification-service	\N	\N	25e05e71-f807-4970-ba5d-76d8bee9df19	\N	\N	\N
d57d97b0-1e49-4af3-a598-a49d98955c82	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 17:28:14.131888	{}	wallet-service	\N	\N	9dfed05f-2a6d-4ca5-934f-b7050d77536c	\N	\N	\N
e7783d29-735a-412a-8f0f-275b3bb2154c	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 17:28:14.144589	{}	notification-service	\N	\N	9dfed05f-2a6d-4ca5-934f-b7050d77536c	\N	\N	\N
676f9db6-371a-43f0-9c89-4ffe216e5953	WALLET_BALANCE_CHANGED	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 17:28:14.146141	{}	wallet-service	\N	\N	9dfed05f-2a6d-4ca5-934f-b7050d77536c	\N	\N	\N
fba05f56-71e4-488c-83f5-b35b4161a9f4	NOTIFICATION_CREATED	NOTIFICATION	a918bf01-fd79-49f0-b8fc-3b0967e12112	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 17:28:14.42734	{}	notification-service	\N	\N	9dfed05f-2a6d-4ca5-934f-b7050d77536c	\N	\N	\N
5cb9da82-2312-41bf-a2f3-7d3c84889f55	TransactionInitiatedEvent	PAYMENT	9dfed05f-2a6d-4ca5-934f-b7050d77536c	payment-service: TransactionInitiatedEvent	\N	2026-12-03 17:28:14.448535	{}	payment-service	\N	\N	\N	\N	\N	\N
b7ac853b-b0c5-4cb1-ae72-8afca42e5ad3	TransactionCompletedEvent	PAYMENT	9dfed05f-2a6d-4ca5-934f-b7050d77536c	payment-service: TransactionCompletedEvent	\N	2026-12-03 17:28:14.454392	{}	payment-service	\N	\N	\N	\N	\N	\N
45d7669b-e30f-45b3-a7f0-6f70679385c0	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 17:50:39.373897	{}	wallet-service	\N	\N	dd7f8836-4a6e-419c-8240-4216fec61ba3	\N	\N	\N
88ced08b-9a28-4783-84b3-53c0a5a10af1	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 17:50:39.414468	{}	notification-service	\N	\N	dd7f8836-4a6e-419c-8240-4216fec61ba3	\N	\N	\N
fbccba80-3f32-45e1-af52-be4a162df3d6	WALLET_BALANCE_CHANGED	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 17:50:39.420871	{}	wallet-service	\N	\N	dd7f8836-4a6e-419c-8240-4216fec61ba3	\N	\N	\N
8fc6fb1a-ef04-48a2-b42a-9ef187354014	NOTIFICATION_CREATED	NOTIFICATION	a918bf01-fd79-49f0-b8fc-3b0967e12112	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 17:50:39.713055	{}	notification-service	\N	\N	dd7f8836-4a6e-419c-8240-4216fec61ba3	\N	\N	\N
5465e44a-f168-4f96-a589-a126eeb2b332	TransactionInitiatedEvent	PAYMENT	dd7f8836-4a6e-419c-8240-4216fec61ba3	payment-service: TransactionInitiatedEvent	\N	2026-12-03 17:50:39.911867	{}	payment-service	\N	\N	\N	\N	\N	\N
5ab9e76c-e2f8-46dd-a3a7-0a7b7b7c37b7	TransactionCompletedEvent	PAYMENT	dd7f8836-4a6e-419c-8240-4216fec61ba3	payment-service: TransactionCompletedEvent	\N	2026-12-03 17:50:39.926321	{}	payment-service	\N	\N	\N	\N	\N	\N
65742d70-f475-4cb7-9dd8-24f96e900897	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:19:14.294989	{}	wallet-service	\N	\N	900ea731-63c6-4c2e-8c95-15ff896a415a	\N	\N	\N
74d9a002-09c5-4fe4-bc77-a7b540898e78	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:19:14.368411	{}	notification-service	\N	\N	900ea731-63c6-4c2e-8c95-15ff896a415a	\N	\N	\N
555d056d-0f49-47a4-95f4-069466b3e34e	TransactionCompletedEvent	PAYMENT	900ea731-63c6-4c2e-8c95-15ff896a415a	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:19:14.91769	{}	payment-service	\N	\N	\N	\N	\N	\N
87dd6ff9-be34-4661-8f22-00b7ca99d7bf	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:19:32.740231	{}	wallet-service	\N	\N	3a3fde47-4ac9-4a2e-bb70-186d5b51b7ed	\N	\N	\N
e630c3fc-32b1-48e2-8c18-90a1079e4134	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:19:32.754741	{}	notification-service	\N	\N	3a3fde47-4ac9-4a2e-bb70-186d5b51b7ed	\N	\N	\N
27accb96-ecae-4a1b-8836-083b9b6923c7	TransactionCompletedEvent	PAYMENT	3a3fde47-4ac9-4a2e-bb70-186d5b51b7ed	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:19:33.020822	{}	payment-service	\N	\N	\N	\N	\N	\N
d69d9d99-e6a8-430b-92ae-bfe555fe78f2	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:19:33.583271	{}	wallet-service	\N	\N	9fb936ae-111a-4c07-97d9-d675050d6709	\N	\N	\N
bab04d09-2c49-4edb-a593-79ba9d2fbe24	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:19:33.594477	{}	notification-service	\N	\N	9fb936ae-111a-4c07-97d9-d675050d6709	\N	\N	\N
a7ca92d0-3a12-4df9-a627-c54a4d58010e	TransactionCompletedEvent	PAYMENT	9fb936ae-111a-4c07-97d9-d675050d6709	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:19:34.034338	{}	payment-service	\N	\N	\N	\N	\N	\N
e91962b5-5ca8-401f-9316-fee09ad298e7	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:19:57.674514	{}	wallet-service	\N	\N	a1f55dd7-b9b2-49fc-bcdc-bf11238f1149	\N	\N	\N
6a38bfc4-6d10-4cec-9c5c-ae43b072109a	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:19:57.687712	{}	notification-service	\N	\N	a1f55dd7-b9b2-49fc-bcdc-bf11238f1149	\N	\N	\N
57c67433-2408-4026-b170-bed6704b33c5	TransactionCompletedEvent	PAYMENT	a1f55dd7-b9b2-49fc-bcdc-bf11238f1149	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:19:58.136562	{}	payment-service	\N	\N	\N	\N	\N	\N
c875b2f3-8964-440b-a8f9-feca7a6682cb	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:19:58.500784	{}	wallet-service	\N	\N	b4d0b012-4991-4d60-a9ca-3e5375859b71	\N	\N	\N
0002c184-f6c8-4174-93d1-f7b1aaaa287b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:19:58.511159	{}	notification-service	\N	\N	b4d0b012-4991-4d60-a9ca-3e5375859b71	\N	\N	\N
d9f9d9ba-c0e0-4367-b77e-d21f42f5a7d6	TransactionCompletedEvent	PAYMENT	b4d0b012-4991-4d60-a9ca-3e5375859b71	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:19:58.648874	{}	payment-service	\N	\N	\N	\N	\N	\N
4124b2fb-d452-4495-bef9-42af84cfcaa4	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:13.387121	{}	wallet-service	\N	\N	c968864c-e9fb-41a5-8571-55d4abfe8abb	\N	\N	\N
a2191af3-1b7f-4e14-87ba-6953f4446946	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:13.397484	{}	notification-service	\N	\N	c968864c-e9fb-41a5-8571-55d4abfe8abb	\N	\N	\N
58183a02-9883-4fda-bc2c-d603bf72093c	TransactionCompletedEvent	PAYMENT	c968864c-e9fb-41a5-8571-55d4abfe8abb	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:13.7138	{}	payment-service	\N	\N	\N	\N	\N	\N
295fa818-e5c9-416b-9c29-fdeff0ba338a	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:14.005991	{}	wallet-service	\N	\N	c6320fc1-4893-45ff-a58e-2891880c96b6	\N	\N	\N
4bb5bd22-5df0-4b7d-bd18-5df638089d58	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:14.018247	{}	notification-service	\N	\N	c6320fc1-4893-45ff-a58e-2891880c96b6	\N	\N	\N
9b3baefb-2b2c-4d9c-b585-f28efde61aa6	TransactionCompletedEvent	PAYMENT	c6320fc1-4893-45ff-a58e-2891880c96b6	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:14.224778	{}	payment-service	\N	\N	\N	\N	\N	\N
a742d51c-0ff6-40db-a96f-c089a6172800	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:23.537085	{}	wallet-service	\N	\N	194b2304-2dac-4ec5-8de3-cb2422ef4428	\N	\N	\N
ce328132-1eb0-4e12-93fb-850272ad3f8d	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:23.560502	{}	notification-service	\N	\N	194b2304-2dac-4ec5-8de3-cb2422ef4428	\N	\N	\N
b714d74e-a074-4f57-be2d-7dfa3d9f77f9	TransactionCompletedEvent	PAYMENT	194b2304-2dac-4ec5-8de3-cb2422ef4428	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:23.768519	{}	payment-service	\N	\N	\N	\N	\N	\N
e25a9659-fb16-4b9e-85dc-8e6bfe7265f5	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:24.301948	{}	wallet-service	\N	\N	007ad1aa-7db1-4ed7-8ff5-bc0bd014835e	\N	\N	\N
388c5342-7d75-4dc0-bcf7-81b9136a02e9	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:24.313534	{}	notification-service	\N	\N	007ad1aa-7db1-4ed7-8ff5-bc0bd014835e	\N	\N	\N
b3c426bc-7307-44e6-94c6-59f2c36e1b22	TransactionCompletedEvent	PAYMENT	007ad1aa-7db1-4ed7-8ff5-bc0bd014835e	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:24.782188	{}	payment-service	\N	\N	\N	\N	\N	\N
f990d1fe-71ca-4401-b5a7-4f94ed2319d0	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:36.016059	{}	wallet-service	\N	\N	30e9ce53-14c0-4851-9eae-66c5102402f2	\N	\N	\N
32f041fb-d579-40ee-a90e-1e7a01928f56	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:36.027364	{}	notification-service	\N	\N	30e9ce53-14c0-4851-9eae-66c5102402f2	\N	\N	\N
7e65ab2f-f60f-4a88-b271-d4fc17ba18f8	TransactionCompletedEvent	PAYMENT	30e9ce53-14c0-4851-9eae-66c5102402f2	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:36.331005	{}	payment-service	\N	\N	\N	\N	\N	\N
1e8a3b00-ded1-444b-aff3-ffb1d8739b7a	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:36.727453	{}	wallet-service	\N	\N	5f02d8d8-e2a2-4b73-bf26-d9c6f520872a	\N	\N	\N
e9a5a2a6-48fb-4fd8-bbfe-1ae7860c6bb7	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:36.74004	{}	notification-service	\N	\N	5f02d8d8-e2a2-4b73-bf26-d9c6f520872a	\N	\N	\N
4cb22c3e-229d-4c58-9b57-6b21955ba95c	TransactionCompletedEvent	PAYMENT	5f02d8d8-e2a2-4b73-bf26-d9c6f520872a	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:36.840004	{}	payment-service	\N	\N	\N	\N	\N	\N
02a621ef-ec2f-4b12-abed-3dcea4b73446	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:39.382691	{}	wallet-service	\N	\N	1e4e734f-37a1-4a6f-928e-97d3ffe29eec	\N	\N	\N
e7fb15ce-4e91-4fd8-8e4e-59b49ae17660	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:39.396234	{}	notification-service	\N	\N	1e4e734f-37a1-4a6f-928e-97d3ffe29eec	\N	\N	\N
3c5f6239-d67e-4b91-be16-edddc3897f17	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:20:39.641895	{}	wallet-service	\N	\N	0fed6546-61f9-4df3-bac2-3572281ae03c	\N	\N	\N
073ac7db-822b-4077-9070-ed3836e668ca	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:20:39.653011	{}	notification-service	\N	\N	0fed6546-61f9-4df3-bac2-3572281ae03c	\N	\N	\N
12a04efc-18cd-4d9b-be3a-e737121db351	TransactionCompletedEvent	PAYMENT	1e4e734f-37a1-4a6f-928e-97d3ffe29eec	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:39.861189	{}	payment-service	\N	\N	\N	\N	\N	\N
08303a88-1516-4701-8e2d-c0d4adffdad2	TransactionCompletedEvent	PAYMENT	0fed6546-61f9-4df3-bac2-3572281ae03c	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:20:39.869778	{}	payment-service	\N	\N	\N	\N	\N	\N
4b51a647-8c5d-4b1c-8155-7788bd5c75bd	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:31:06.713448	{}	wallet-service	\N	\N	5e35cf70-9251-4f73-b089-93af665475a6	\N	\N	\N
686b1c28-ee32-4ec7-a902-06c40a8a12db	TransactionCompletedEvent	PAYMENT	5e35cf70-9251-4f73-b089-93af665475a6	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:31:07.290031	{}	payment-service	\N	\N	\N	\N	\N	\N
546e27b5-42f6-43c6-a712-3e7dc63c5b36	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:07.262246	{}	notification-service	\N	\N	5e35cf70-9251-4f73-b089-93af665475a6	\N	\N	\N
aceb078e-93ce-47a5-9f43-e4de64002495	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:07.261413	{}	notification-service	\N	\N	5e35cf70-9251-4f73-b089-93af665475a6	\N	\N	\N
51867a29-e604-455b-9b64-9300f3f17ca9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:31:08.51314	{}	wallet-service	\N	\N	9d9e156f-0e7f-436a-b58c-b138204a4c77	\N	\N	\N
93e5c78d-7e3f-4df8-bb4c-b31396a8bb17	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:08.533078	{}	notification-service	\N	\N	9d9e156f-0e7f-436a-b58c-b138204a4c77	\N	\N	\N
22652fbe-4e38-45dc-b386-61b7c77aaeaf	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:31:08.724639	{}	wallet-service	\N	\N	cefcbd4e-d295-4e51-90ce-04a8a12fdb35	\N	\N	\N
7997f6d2-9c48-4b8a-a5bb-7b9babde8770	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:08.745112	{}	notification-service	\N	\N	cefcbd4e-d295-4e51-90ce-04a8a12fdb35	\N	\N	\N
0ff44423-502a-4c3f-9166-b97912b2a11b	TransactionCompletedEvent	PAYMENT	9d9e156f-0e7f-436a-b58c-b138204a4c77	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:31:08.855356	{}	payment-service	\N	\N	\N	\N	\N	\N
d82d8853-3c00-41a5-9d56-7d8e3d0deb40	TransactionCompletedEvent	PAYMENT	cefcbd4e-d295-4e51-90ce-04a8a12fdb35	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:31:08.873644	{}	payment-service	\N	\N	\N	\N	\N	\N
26a81fd2-74d9-43d4-b74f-96844e506bab	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:31:09.679687	{}	wallet-service	\N	\N	4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	\N	\N	\N
d779ba27-d638-4122-ad1a-330cb6070c15	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:09.695738	{}	notification-service	\N	\N	4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	\N	\N	\N
e89e75f0-37f5-41e2-bdde-52284c6cfe82	TransactionCompletedEvent	PAYMENT	4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:31:09.903958	{}	payment-service	\N	\N	\N	\N	\N	\N
621edbb4-9ce8-49e3-895d-d0f69c1e9416	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:31:12.456217	{}	wallet-service	\N	\N	b1ffe884-5138-4578-afdc-dd7b74ead7de	\N	\N	\N
86bf670e-f7aa-4261-87ed-d6f41891d03c	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:12.471707	{}	notification-service	\N	\N	b1ffe884-5138-4578-afdc-dd7b74ead7de	\N	\N	\N
aa0ae5a5-5faf-4f43-b3fd-0f0467b52298	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-03 18:31:12.751029	{}	wallet-service	\N	\N	56d06ffe-fb8b-44e3-8134-879ac5fb4e31	\N	\N	\N
3fa91f69-4ab8-468f-8609-9a5cbd6504f6	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-03 18:31:12.764366	{}	notification-service	\N	\N	56d06ffe-fb8b-44e3-8134-879ac5fb4e31	\N	\N	\N
03f36102-9db6-4b1b-a282-c0f3ebe2e917	TransactionCompletedEvent	PAYMENT	b1ffe884-5138-4578-afdc-dd7b74ead7de	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:31:12.933271	{}	payment-service	\N	\N	\N	\N	\N	\N
7a281d06-ba68-4b45-8ed3-ab36efbd7136	TransactionCompletedEvent	PAYMENT	56d06ffe-fb8b-44e3-8134-879ac5fb4e31	payment-service: TransactionCompletedEvent	\N	2026-12-03 18:31:12.945392	{}	payment-service	\N	\N	\N	\N	\N	\N
8b40d6be-64f7-4afe-818e-664f82de5b72	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:36:20.885996	{}	wallet-service	\N	\N	70f889a8-d570-44e3-9e7f-5c6eb4433f32	\N	\N	\N
1351c3ab-e057-4305-9c31-d38a2d9065e3	TransactionCompletedEvent	PAYMENT	70f889a8-d570-44e3-9e7f-5c6eb4433f32	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:36:22.366574	{}	payment-service	\N	\N	\N	\N	\N	\N
e2247c6a-cccf-4cf4-b85e-2e1ef7c06445	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:24.089543	{}	notification-service	\N	\N	70f889a8-d570-44e3-9e7f-5c6eb4433f32	\N	\N	\N
44a58b07-0e56-4e23-b8c3-e3d4bfa7f0ad	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:24.081632	{}	notification-service	\N	\N	70f889a8-d570-44e3-9e7f-5c6eb4433f32	\N	\N	\N
87644650-6cf4-4221-9411-e69bf515d4f9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:36:26.012434	{}	wallet-service	\N	\N	36cdd826-57c4-46d5-aaf0-199fa0f207d1	\N	\N	\N
f3963115-fee9-4ff9-8c37-a92158e4d9a9	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:26.038141	{}	notification-service	\N	\N	36cdd826-57c4-46d5-aaf0-199fa0f207d1	\N	\N	\N
51835ef9-67b6-4dd8-ae7d-944d20db89b9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:36:26.308681	{}	wallet-service	\N	\N	b1edcc55-3b00-4e81-8851-ae774ee72e4f	\N	\N	\N
794a72ce-72db-491e-9b95-6eaba83b05e8	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:26.323056	{}	notification-service	\N	\N	b1edcc55-3b00-4e81-8851-ae774ee72e4f	\N	\N	\N
0ca12175-19f1-46d1-9d1a-81093507e8a8	TransactionCompletedEvent	PAYMENT	36cdd826-57c4-46d5-aaf0-199fa0f207d1	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:36:26.509534	{}	payment-service	\N	\N	\N	\N	\N	\N
a1e62f28-f051-4e86-ab7f-152ba464d5b3	TransactionCompletedEvent	PAYMENT	b1edcc55-3b00-4e81-8851-ae774ee72e4f	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:36:26.520678	{}	payment-service	\N	\N	\N	\N	\N	\N
c3726b3a-a420-42fb-9ae8-b27a3b8aeb41	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:36:27.904739	{}	wallet-service	\N	\N	a5af796d-8d26-41cd-a411-c0ff763f4fea	\N	\N	\N
6723c0f7-fb5a-4b8a-86b0-a38d237460e3	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:27.943368	{}	notification-service	\N	\N	a5af796d-8d26-41cd-a411-c0ff763f4fea	\N	\N	\N
d161b337-d5f6-46ee-906b-ae9263be1418	TransactionCompletedEvent	PAYMENT	a5af796d-8d26-41cd-a411-c0ff763f4fea	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:36:28.053711	{}	payment-service	\N	\N	\N	\N	\N	\N
1f9e2a32-ebfa-4667-b04f-9a9157ca7d81	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:36:33.525006	{}	wallet-service	\N	\N	834da544-6cf3-4179-8258-b1902e31e874	\N	\N	\N
d88e6647-3b38-4e80-9efa-2dcf748b2534	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:33.549393	{}	notification-service	\N	\N	834da544-6cf3-4179-8258-b1902e31e874	\N	\N	\N
617a163e-89a8-42f8-95e3-c18a501f0ea0	TransactionCompletedEvent	PAYMENT	834da544-6cf3-4179-8258-b1902e31e874	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:36:33.639823	{}	payment-service	\N	\N	\N	\N	\N	\N
d810ae29-8772-4db0-a623-109119b8e5df	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:36:33.983073	{}	wallet-service	\N	\N	a3ce3644-bc18-452d-a90d-a23dc9ef359b	\N	\N	\N
8e66eb82-8a2d-464f-a5f5-c3e89506285e	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:36:34.0015	{}	notification-service	\N	\N	a3ce3644-bc18-452d-a90d-a23dc9ef359b	\N	\N	\N
4ae83e0c-cf73-4c2a-9446-18e269c885fd	TransactionCompletedEvent	PAYMENT	a3ce3644-bc18-452d-a90d-a23dc9ef359b	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:36:34.156828	{}	payment-service	\N	\N	\N	\N	\N	\N
812b78d7-44ff-4387-b39d-2b1a2bcf2129	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:50:33.806847	{}	wallet-service	\N	\N	ea78fe7a-901c-42e5-9c90-91110b8f3d7a	\N	\N	\N
a7c5b666-f014-44eb-a60a-c339ccb8afcf	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:50:34.017015	{}	notification-service	\N	\N	ea78fe7a-901c-42e5-9c90-91110b8f3d7a	\N	\N	\N
ab7ae6e6-867e-4949-b999-d5dd76e6f7c0	TransactionCompletedEvent	PAYMENT	ea78fe7a-901c-42e5-9c90-91110b8f3d7a	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:50:34.053367	{}	payment-service	\N	\N	\N	\N	\N	\N
542e0dfe-14bd-428a-8d4f-52c47d74a49e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:50:37.766728	{}	wallet-service	\N	\N	6102a13d-dc6b-4387-bbdf-341228a3bf39	\N	\N	\N
4be70c23-2ae2-4af6-a4fd-de03c97e5177	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:50:37.788049	{}	notification-service	\N	\N	6102a13d-dc6b-4387-bbdf-341228a3bf39	\N	\N	\N
bdb78a9f-0585-4ad0-970d-b34e5ed751f2	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:50:38.02383	{}	wallet-service	\N	\N	7b4637a1-d9f2-4f69-b25e-10218ae1cc71	\N	\N	\N
27b84136-e1bb-48a7-bbb8-46051132674f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:50:38.041452	{}	notification-service	\N	\N	7b4637a1-d9f2-4f69-b25e-10218ae1cc71	\N	\N	\N
30867fee-09bb-4c0b-97ce-10308c296e04	TransactionCompletedEvent	PAYMENT	6102a13d-dc6b-4387-bbdf-341228a3bf39	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:50:38.132337	{}	payment-service	\N	\N	\N	\N	\N	\N
3ab1c869-0810-4c17-95cd-526ae8f7b976	TransactionCompletedEvent	PAYMENT	7b4637a1-d9f2-4f69-b25e-10218ae1cc71	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:50:38.142311	{}	payment-service	\N	\N	\N	\N	\N	\N
63d79fb4-c7dd-4255-af24-8b8a535b8afb	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:50:39.711302	{}	wallet-service	\N	\N	2df1ba01-1bec-4689-91a6-428b469a4d5a	\N	\N	\N
387a4a56-a84e-4969-bbed-d4d05df92173	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:50:39.732398	{}	notification-service	\N	\N	2df1ba01-1bec-4689-91a6-428b469a4d5a	\N	\N	\N
af18342b-9b34-4fd4-b079-8b4a021be3d1	TransactionCompletedEvent	PAYMENT	2df1ba01-1bec-4689-91a6-428b469a4d5a	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:50:40.169222	{}	payment-service	\N	\N	\N	\N	\N	\N
20702bbc-37e6-4b9d-be01-1e0a10473bb9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:50:46.905768	{}	wallet-service	\N	\N	20f04279-60ab-4a08-8099-9287ab728800	\N	\N	\N
4cb3436f-b417-47ba-990f-6348091dc1eb	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:50:46.944389	{}	notification-service	\N	\N	20f04279-60ab-4a08-8099-9287ab728800	\N	\N	\N
f9d3da4f-61b4-4240-9700-c47399bde797	TransactionCompletedEvent	PAYMENT	20f04279-60ab-4a08-8099-9287ab728800	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:50:47.229942	{}	payment-service	\N	\N	\N	\N	\N	\N
b0a02693-7ac4-477c-b82b-83b55557a6c6	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:50:47.584519	{}	wallet-service	\N	\N	2f63b873-76d0-4125-b5a6-01945c5c7bea	\N	\N	\N
2d02faa9-4893-499b-a200-8d2f1c371431	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:50:47.615302	{}	notification-service	\N	\N	2f63b873-76d0-4125-b5a6-01945c5c7bea	\N	\N	\N
f2ca19fd-921f-4e27-83e2-116f5c65ba8c	TransactionCompletedEvent	PAYMENT	2f63b873-76d0-4125-b5a6-01945c5c7bea	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:50:47.744826	{}	payment-service	\N	\N	\N	\N	\N	\N
6985de6d-20d2-4508-a34a-fa6e905742c8	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:51:15.462394	{}	wallet-service	\N	\N	5ed2d7d2-511b-4eec-af87-eb31c107dfad	\N	\N	\N
1250b152-5a20-4f02-970c-5fe608dff231	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:51:15.485831	{}	notification-service	\N	\N	5ed2d7d2-511b-4eec-af87-eb31c107dfad	\N	\N	\N
085259e2-e8ea-4604-a7ab-99a71fa8d0da	TransactionCompletedEvent	PAYMENT	5ed2d7d2-511b-4eec-af87-eb31c107dfad	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:51:15.862109	{}	payment-service	\N	\N	\N	\N	\N	\N
da976d36-c4a9-4f53-89de-10a4e098f7ad	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:51:20.670108	{}	wallet-service	\N	\N	aef702a0-9c16-472b-9c0c-254e989e7045	\N	\N	\N
85a67e31-18e9-4933-9a6f-ff879ce6c1c7	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:51:20.704848	{}	notification-service	\N	\N	aef702a0-9c16-472b-9c0c-254e989e7045	\N	\N	\N
4508c6d5-d011-402b-9275-2a52269a2aec	TransactionCompletedEvent	PAYMENT	aef702a0-9c16-472b-9c0c-254e989e7045	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:51:20.910024	{}	payment-service	\N	\N	\N	\N	\N	\N
267c21b9-1d78-4ce1-be3e-3f70b963cba6	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:51:20.941961	{}	wallet-service	\N	\N	119038cf-7f71-416f-92a4-9c65d51d61cb	\N	\N	\N
1272322d-0742-452e-b083-51799032b5d1	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:51:21.034622	{}	notification-service	\N	\N	119038cf-7f71-416f-92a4-9c65d51d61cb	\N	\N	\N
3ee19dfd-8d35-445d-8550-424de043e19a	TransactionCompletedEvent	PAYMENT	119038cf-7f71-416f-92a4-9c65d51d61cb	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:51:21.425853	{}	payment-service	\N	\N	\N	\N	\N	\N
522a8b3d-1600-4aa7-8828-b64716215087	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:51:24.788614	{}	wallet-service	\N	\N	328bca36-a098-4330-a65a-9568b75869b6	\N	\N	\N
dd347250-4250-4619-af5d-56830dc70d86	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:51:24.816557	{}	notification-service	\N	\N	328bca36-a098-4330-a65a-9568b75869b6	\N	\N	\N
f7ff6af1-6a12-4679-82d9-51466d8b5a47	TransactionCompletedEvent	PAYMENT	328bca36-a098-4330-a65a-9568b75869b6	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:51:24.967769	{}	payment-service	\N	\N	\N	\N	\N	\N
0fe24b8c-38ad-4072-bb21-7c8425bafd84	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:51:31.87196	{}	wallet-service	\N	\N	c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	\N	\N	\N
5949fae0-27a9-4ced-b8d3-297b13d6fd36	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:51:31.935299	{}	notification-service	\N	\N	c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	\N	\N	\N
58098b8c-f152-4a63-b556-003bd1b77380	TransactionCompletedEvent	PAYMENT	c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:51:32.525088	{}	payment-service	\N	\N	\N	\N	\N	\N
506b9c70-3820-4d0a-90ec-d6a8ed5d73dd	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:51:34.658798	{}	wallet-service	\N	\N	03f2422b-19bf-4465-be46-bb0cc451343b	\N	\N	\N
df97b29f-1693-4016-a2e2-adaf15eec228	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:51:35.049078	{}	notification-service	\N	\N	03f2422b-19bf-4465-be46-bb0cc451343b	\N	\N	\N
dbbd8325-6bd8-4d66-a8d4-67d549311d23	TransactionCompletedEvent	PAYMENT	03f2422b-19bf-4465-be46-bb0cc451343b	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:51:35.11357	{}	payment-service	\N	\N	\N	\N	\N	\N
636917ce-11b7-48a5-be26-2dd7b6ccb711	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:58:15.985157	{}	wallet-service	\N	\N	123fdf09-df98-4a07-8e4c-379dee417e1a	\N	\N	\N
c668cfef-3c81-46fa-b676-2fc8d49294cf	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:58:16.331516	{}	wallet-service	\N	\N	4ca8a694-1b84-4b99-ac70-e2bab8953103	\N	\N	\N
c9c18694-f898-41a3-a6c3-155d68931f7b	TransactionCompletedEvent	PAYMENT	123fdf09-df98-4a07-8e4c-379dee417e1a	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:58:16.465772	{}	payment-service	\N	\N	\N	\N	\N	\N
789deb27-18e7-4027-9c0c-4252f4991130	TransactionCompletedEvent	PAYMENT	4ca8a694-1b84-4b99-ac70-e2bab8953103	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:58:16.478627	{}	payment-service	\N	\N	\N	\N	\N	\N
8f8f94a4-f06f-470a-ad86-d3a665022871	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:58:16.395205	{}	notification-service	\N	\N	123fdf09-df98-4a07-8e4c-379dee417e1a	\N	\N	\N
2c0845bd-7861-4b57-8be9-118e4abacca8	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:58:16.613725	{}	notification-service	\N	\N	4ca8a694-1b84-4b99-ac70-e2bab8953103	\N	\N	\N
b4c4319a-fb0b-499a-bdc7-662f4cc33371	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:58:16.614908	{}	notification-service	\N	\N	4ca8a694-1b84-4b99-ac70-e2bab8953103	\N	\N	\N
5fa4a195-b850-4287-9250-4e8be7465726	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 04:58:16.660457	{}	wallet-service	\N	\N	3b20c3f0-fe5f-4865-9246-9d25d67a3879	\N	\N	\N
82e7208b-80c6-4f93-8a7b-f58fbc55be3d	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 04:58:16.675907	{}	notification-service	\N	\N	3b20c3f0-fe5f-4865-9246-9d25d67a3879	\N	\N	\N
26dded33-3e7a-4956-acab-8ba914d4dac2	TransactionCompletedEvent	PAYMENT	3b20c3f0-fe5f-4865-9246-9d25d67a3879	payment-service: TransactionCompletedEvent	\N	2026-12-04 04:58:16.994929	{}	payment-service	\N	\N	\N	\N	\N	\N
11ad23c9-a633-4b5a-af9a-fe1e73099356	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:50.818378	{}	wallet-service	\N	\N	3b2ea04f-2475-47d4-89c7-aecd1de36900	\N	\N	\N
7e6ef6a4-800e-4d62-a652-95070d052c9e	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:50.875272	{}	notification-service	\N	\N	3b2ea04f-2475-47d4-89c7-aecd1de36900	\N	\N	\N
0c22cfe3-fdc3-4091-b6fd-9eb0d90556ce	TransactionCompletedEvent	PAYMENT	3b2ea04f-2475-47d4-89c7-aecd1de36900	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:50.930626	{}	payment-service	\N	\N	\N	\N	\N	\N
60f12073-4155-4fdb-aa69-0913e3cbcbac	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:52.88494	{}	wallet-service	\N	\N	a68d508b-a8f9-4e70-8479-babcfe6a8266	\N	\N	\N
514966fd-89b1-4c8e-a9b7-b264d7f65899	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:52.909154	{}	notification-service	\N	\N	a68d508b-a8f9-4e70-8479-babcfe6a8266	\N	\N	\N
fec09cb7-5068-40f9-8b9a-455781b7502c	TransactionCompletedEvent	PAYMENT	a68d508b-a8f9-4e70-8479-babcfe6a8266	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:52.949961	{}	payment-service	\N	\N	\N	\N	\N	\N
d264183e-2bb8-4f3a-8f14-e2e2b2e70de9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:53.071812	{}	wallet-service	\N	\N	f79fae93-2285-48ab-be40-52caaefb7266	\N	\N	\N
3b6cf2cf-481a-45e5-8382-079b6e405dfe	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:53.087189	{}	notification-service	\N	\N	f79fae93-2285-48ab-be40-52caaefb7266	\N	\N	\N
46e0b2fa-87d3-4139-972b-7e713d315ad7	TransactionCompletedEvent	PAYMENT	f79fae93-2285-48ab-be40-52caaefb7266	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:53.465713	{}	payment-service	\N	\N	\N	\N	\N	\N
34778021-b8d8-465e-9532-d3da5fc1430c	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:54.052541	{}	wallet-service	\N	\N	1e94c36e-c898-4e06-8c66-4f1b50d5c122	\N	\N	\N
f6ac9671-7b91-432d-a3e5-827c894fc1ca	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:54.068748	{}	notification-service	\N	\N	1e94c36e-c898-4e06-8c66-4f1b50d5c122	\N	\N	\N
3d8dcb15-acae-4a05-b8dd-8cf9ca73a314	TransactionCompletedEvent	PAYMENT	1e94c36e-c898-4e06-8c66-4f1b50d5c122	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:54.476585	{}	payment-service	\N	\N	\N	\N	\N	\N
183cc401-1595-47e3-a721-541bf3fcb471	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:57.416902	{}	wallet-service	\N	\N	3049d81f-a538-424d-9db8-fe9c2dfeb7ce	\N	\N	\N
1be14ce3-2ee0-4264-accb-6b58fe6f51d7	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:57.430788	{}	notification-service	\N	\N	3049d81f-a538-424d-9db8-fe9c2dfeb7ce	\N	\N	\N
5164396a-0d15-4fb2-ae9d-1e6f3f20ea24	TransactionCompletedEvent	PAYMENT	3049d81f-a538-424d-9db8-fe9c2dfeb7ce	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:57.497976	{}	payment-service	\N	\N	\N	\N	\N	\N
c0ec19a9-1b51-413b-a32c-5ed91907631c	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:57.817881	{}	wallet-service	\N	\N	671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	\N	\N	\N
d8d6f872-ebd0-4857-ab5e-0b9c0d1a4018	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:57.835811	{}	notification-service	\N	\N	671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	\N	\N	\N
61a4d4ff-ce8c-48c5-acf0-833afafbc112	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:57.990511	{}	wallet-service	\N	\N	344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	\N	\N	\N
f04d3a90-5b1a-418c-8092-f9fe1089f954	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:58.008081	{}	notification-service	\N	\N	344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	\N	\N	\N
72fc760b-56ad-4d4b-82ef-56a166cf0c6a	TransactionCompletedEvent	PAYMENT	671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:58.021327	{}	payment-service	\N	\N	\N	\N	\N	\N
3e770d75-7ea6-40da-a2b2-0e71f5ae5bc3	TransactionCompletedEvent	PAYMENT	344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:58.032358	{}	payment-service	\N	\N	\N	\N	\N	\N
e96c50f0-5950-446e-9f4c-b3aee2dd84a4	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:58.181098	{}	wallet-service	\N	\N	ad770a83-610d-4078-8af5-12be98c791b9	\N	\N	\N
c4f58bf5-89d4-4ce8-9ad5-81ab4a7aee44	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:58.205599	{}	notification-service	\N	\N	ad770a83-610d-4078-8af5-12be98c791b9	\N	\N	\N
be93df16-e5cc-49f3-8dbc-a87d37a9d0d4	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:00:58.457159	{}	wallet-service	\N	\N	01ec14bb-c19d-491c-86cd-5165dffa3df8	\N	\N	\N
c9f64bc1-91a3-41ab-b985-494f0f37059d	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:00:58.494943	{}	notification-service	\N	\N	01ec14bb-c19d-491c-86cd-5165dffa3df8	\N	\N	\N
1fd0637c-01ed-445e-91a9-a736363e8133	TransactionCompletedEvent	PAYMENT	ad770a83-610d-4078-8af5-12be98c791b9	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:58.553753	{}	payment-service	\N	\N	\N	\N	\N	\N
5537566f-0e60-4465-906e-f4559ef3ba8a	TransactionCompletedEvent	PAYMENT	01ec14bb-c19d-491c-86cd-5165dffa3df8	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:00:58.566666	{}	payment-service	\N	\N	\N	\N	\N	\N
4f0b35d3-18b2-4ea0-a32a-79fa66f4d02b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:49.115657	{}	wallet-service	\N	\N	add4e903-e1b4-4257-8651-4604b72f1499	\N	\N	\N
28460bbb-a31e-4e17-a881-a2addddbe49a	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:49.139315	{}	notification-service	\N	\N	add4e903-e1b4-4257-8651-4604b72f1499	\N	\N	\N
6a69ef0d-51c6-46f5-9cd4-c6e80f673135	TransactionCompletedEvent	PAYMENT	add4e903-e1b4-4257-8651-4604b72f1499	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:49.281915	{}	payment-service	\N	\N	\N	\N	\N	\N
7f49d1af-3e0b-4571-a481-f4a518a7676a	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:49.526406	{}	wallet-service	\N	\N	c264949b-2242-4689-9f9b-43ff331acb53	\N	\N	\N
365004e7-5f35-4ecb-9fd1-4a1c22d4e064	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:49.550982	{}	notification-service	\N	\N	c264949b-2242-4689-9f9b-43ff331acb53	\N	\N	\N
6b674281-930c-4e87-a2b3-1bbbb2db2b97	TransactionCompletedEvent	PAYMENT	c264949b-2242-4689-9f9b-43ff331acb53	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:49.792977	{}	payment-service	\N	\N	\N	\N	\N	\N
a3f7d8d1-36c5-4a24-a7f4-00ac19f002c4	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:49.843321	{}	wallet-service	\N	\N	a5dcf5e8-e2ed-4130-9a36-720aff34818d	\N	\N	\N
d9f0514e-8544-4280-8006-5c5fa99f7548	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:49.877907	{}	notification-service	\N	\N	a5dcf5e8-e2ed-4130-9a36-720aff34818d	\N	\N	\N
2ada1499-fd3d-4909-b2b5-a81bd68e30c0	TransactionCompletedEvent	PAYMENT	a5dcf5e8-e2ed-4130-9a36-720aff34818d	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:50.306738	{}	payment-service	\N	\N	\N	\N	\N	\N
7d8b589f-2396-4f26-9a18-5b0fad5394bc	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:51.565704	{}	wallet-service	\N	\N	b00bd721-ca33-4bca-b127-69f7a7f0efa7	\N	\N	\N
13315a3a-0b3a-40c7-8f75-2f9ffab14817	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:51.60655	{}	notification-service	\N	\N	b00bd721-ca33-4bca-b127-69f7a7f0efa7	\N	\N	\N
ee58e45f-cfdb-43a7-bc0a-c9324f5a223c	TransactionCompletedEvent	PAYMENT	b00bd721-ca33-4bca-b127-69f7a7f0efa7	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:51.820158	{}	payment-service	\N	\N	\N	\N	\N	\N
8f2c190f-75b7-45d5-8aa1-e8d9f19d68b0	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:53.643174	{}	wallet-service	\N	\N	76359619-a986-471e-86bf-69e3b51c9f79	\N	\N	\N
3071b045-0086-46b9-b92f-931c93cd6af4	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:53.657792	{}	notification-service	\N	\N	76359619-a986-471e-86bf-69e3b51c9f79	\N	\N	\N
cbd77ce4-de9f-4b8b-88b9-4c35c1526415	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:53.80271	{}	wallet-service	\N	\N	0cda8077-1fb3-458e-8a02-87f265dc0c1f	\N	\N	\N
e159539e-899d-405a-a6a4-e81daacae0b2	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:53.816374	{}	notification-service	\N	\N	0cda8077-1fb3-458e-8a02-87f265dc0c1f	\N	\N	\N
9e67dbcc-80d1-40a5-8da9-eebbd9b12c9a	TransactionCompletedEvent	PAYMENT	76359619-a986-471e-86bf-69e3b51c9f79	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:53.839052	{}	payment-service	\N	\N	\N	\N	\N	\N
8522b946-46d5-411d-8622-82e143831ac2	TransactionCompletedEvent	PAYMENT	0cda8077-1fb3-458e-8a02-87f265dc0c1f	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:53.847922	{}	payment-service	\N	\N	\N	\N	\N	\N
7a00d692-92f9-4978-ac36-c641e749ee0c	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:54.685059	{}	wallet-service	\N	\N	82c9a97e-711a-41ea-bb01-106985d71836	\N	\N	\N
c478eea8-196d-43e7-b47f-f1636f288ae4	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:54.698252	{}	notification-service	\N	\N	82c9a97e-711a-41ea-bb01-106985d71836	\N	\N	\N
ce6a9597-f1e2-4e37-afe8-a4dc80637465	TransactionCompletedEvent	PAYMENT	82c9a97e-711a-41ea-bb01-106985d71836	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:54.860069	{}	payment-service	\N	\N	\N	\N	\N	\N
5350c8b8-03db-4507-8526-4224441bc3fa	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:57.512441	{}	wallet-service	\N	\N	2d7654b8-c255-4e1d-8592-6fcd3ced4dca	\N	\N	\N
41a7c335-98b4-4728-b8e5-b1255c0e2744	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:57.525246	{}	notification-service	\N	\N	2d7654b8-c255-4e1d-8592-6fcd3ced4dca	\N	\N	\N
a931c4e0-5b69-4b95-b05f-4848ce52bf56	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:57.856006	{}	wallet-service	\N	\N	95f8cf4c-540a-485d-b55f-8416022fb474	\N	\N	\N
0f1fb226-5995-4373-a335-95e1fa234a7d	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:57.868851	{}	notification-service	\N	\N	95f8cf4c-540a-485d-b55f-8416022fb474	\N	\N	\N
4c5f7d8b-c672-49c1-9236-df2589ed6d2e	TransactionCompletedEvent	PAYMENT	2d7654b8-c255-4e1d-8592-6fcd3ced4dca	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:57.877494	{}	payment-service	\N	\N	\N	\N	\N	\N
78e0d48c-4dc1-4787-a264-dc83521022e9	TransactionCompletedEvent	PAYMENT	95f8cf4c-540a-485d-b55f-8416022fb474	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:57.885942	{}	payment-service	\N	\N	\N	\N	\N	\N
e463ebd4-f5f1-4bde-a31c-1e1d696b78ef	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:58.037889	{}	wallet-service	\N	\N	bd69a54a-4ebd-4acf-b313-e6d86313b0f4	\N	\N	\N
717c67c8-b05a-430e-8615-1b5a7221fe2f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:58.052652	{}	notification-service	\N	\N	bd69a54a-4ebd-4acf-b313-e6d86313b0f4	\N	\N	\N
0ef602fb-d6b7-457e-9e25-2258f6ab960f	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:58.161861	{}	wallet-service	\N	\N	198ab8fa-8291-4251-9581-c038b6ba06f7	\N	\N	\N
13d534ef-1f33-4fc5-b3e6-c037a45d9078	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:58.175649	{}	notification-service	\N	\N	198ab8fa-8291-4251-9581-c038b6ba06f7	\N	\N	\N
32493267-0661-4807-9ecc-222ce31c04de	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:01:58.28031	{}	wallet-service	\N	\N	ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	\N	\N	\N
29a35957-51d9-4854-a239-941b5c226466	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:01:58.294001	{}	notification-service	\N	\N	ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	\N	\N	\N
d8da0d6c-75e1-49a4-b49f-b1485f6f789a	TransactionCompletedEvent	PAYMENT	bd69a54a-4ebd-4acf-b313-e6d86313b0f4	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:58.394842	{}	payment-service	\N	\N	\N	\N	\N	\N
fe674250-a648-4490-bc7c-64a10a338024	TransactionCompletedEvent	PAYMENT	198ab8fa-8291-4251-9581-c038b6ba06f7	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:58.404872	{}	payment-service	\N	\N	\N	\N	\N	\N
fc9541ac-b7df-4cf8-bea9-391437333dee	TransactionCompletedEvent	PAYMENT	ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:01:58.413558	{}	payment-service	\N	\N	\N	\N	\N	\N
1e090589-75b0-41a7-b075-be9a5ad1592c	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:07:05.933353	{}	wallet-service	\N	\N	31f9dabe-4d6c-417f-aa10-d62eb7ab8099	\N	\N	\N
77912d8f-43df-41df-be92-66df93b4ab5b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:07:06.193788	{}	notification-service	\N	\N	31f9dabe-4d6c-417f-aa10-d62eb7ab8099	\N	\N	\N
44c6c4cc-53ed-45b9-a3c8-50171d3df710	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:07:06.286164	{}	wallet-service	\N	\N	e6c6f52e-134d-4ff7-8883-47f54ea252a0	\N	\N	\N
e404ebaa-7440-4f7c-95db-4f85dd60e32b	TransactionCompletedEvent	PAYMENT	31f9dabe-4d6c-417f-aa10-d62eb7ab8099	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:07:06.291298	{}	payment-service	\N	\N	\N	\N	\N	\N
8c22dc27-3ed6-4183-a6ad-bbeab7661ab3	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:07:06.304836	{}	notification-service	\N	\N	e6c6f52e-134d-4ff7-8883-47f54ea252a0	\N	\N	\N
11581bdd-7eff-4cc2-a80e-e028fa6f211b	TransactionCompletedEvent	PAYMENT	e6c6f52e-134d-4ff7-8883-47f54ea252a0	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:07:06.829937	{}	payment-service	\N	\N	\N	\N	\N	\N
55d73997-9321-45b5-aaa8-8e7a0405b00b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:13:58.217589	{}	wallet-service	\N	\N	0a8b4483-88eb-4231-a888-e934217a1c87	\N	\N	\N
a1219abe-ed3b-4cde-ac7e-21c7ae1c34cf	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:13:58.244299	{}	notification-service	\N	\N	0a8b4483-88eb-4231-a888-e934217a1c87	\N	\N	\N
890f46ad-48fc-4237-b5bc-eed5c0fae450	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:13:58.38829	{}	wallet-service	\N	\N	a21db971-6adf-4b8e-8482-935ceddd896a	\N	\N	\N
9ba27700-28b5-4ebd-8df7-e584bf13889f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:13:58.398585	{}	notification-service	\N	\N	a21db971-6adf-4b8e-8482-935ceddd896a	\N	\N	\N
4f7fbc34-775e-46f7-b068-377fbbbbe5f5	TransactionCompletedEvent	PAYMENT	0a8b4483-88eb-4231-a888-e934217a1c87	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:13:58.401427	{}	payment-service	\N	\N	\N	\N	\N	\N
961cdd80-d15f-4422-9e41-42f5199cb7ca	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:13:58.576383	{}	wallet-service	\N	\N	bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	\N	\N	\N
2a59045d-b519-41aa-b9fa-75d7fef5e728	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:13:58.593082	{}	notification-service	\N	\N	bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	\N	\N	\N
c0dc5300-2936-411b-a864-f845ffe2e9c3	TransactionCompletedEvent	PAYMENT	a21db971-6adf-4b8e-8482-935ceddd896a	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:13:58.912353	{}	payment-service	\N	\N	\N	\N	\N	\N
8fd0234e-5920-4c36-847c-a397b8d8c336	TransactionCompletedEvent	PAYMENT	bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:13:58.924876	{}	payment-service	\N	\N	\N	\N	\N	\N
0e36ba5f-dbf8-4e2e-a70f-f5f999229c63	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:16:03.750957	{}	wallet-service	\N	\N	9dfa0d6d-2420-48d1-930b-0c3d34fa6699	\N	\N	\N
dc3f37f1-71b9-43fe-9adf-c6ff1172b1ec	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:16:03.775897	{}	notification-service	\N	\N	9dfa0d6d-2420-48d1-930b-0c3d34fa6699	\N	\N	\N
e8ec79d4-dfc5-4c63-8b93-d374c6ee9ee6	TransactionCompletedEvent	PAYMENT	9dfa0d6d-2420-48d1-930b-0c3d34fa6699	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:16:03.830928	{}	payment-service	\N	\N	\N	\N	\N	\N
d369dd0e-772a-4e18-b4c4-d1a88f6c69d6	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:16:03.86969	{}	wallet-service	\N	\N	0f466077-1df2-435e-9753-281eb2eb1339	\N	\N	\N
0e22c722-faa1-4151-b1e6-2c1b07ebddac	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:16:03.889649	{}	notification-service	\N	\N	0f466077-1df2-435e-9753-281eb2eb1339	\N	\N	\N
54630b39-aee5-4374-a499-f748391f2389	TransactionCompletedEvent	PAYMENT	0f466077-1df2-435e-9753-281eb2eb1339	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:16:04.346328	{}	payment-service	\N	\N	\N	\N	\N	\N
78c1fc9d-23cc-46b3-b14d-5e456d66a19e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:07.283038	{}	wallet-service	\N	\N	b4538474-d1af-4a20-b2ff-a90476590dd7	\N	\N	\N
d94bbfe1-0a8c-49cc-bb73-732cfe7da9d9	TransactionCompletedEvent	PAYMENT	b4538474-d1af-4a20-b2ff-a90476590dd7	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:08.059179	{}	payment-service	\N	\N	\N	\N	\N	\N
5bf26a35-983f-469e-8fe5-2ea4fce93d23	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:07.959325	{}	notification-service	\N	\N	b4538474-d1af-4a20-b2ff-a90476590dd7	\N	\N	\N
609e748c-552d-41be-9be3-fcd11e37afaf	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:08.525275	{}	wallet-service	\N	\N	88490ae6-874e-42ae-b91b-2897167ac787	\N	\N	\N
33510517-504e-4aee-a94a-7f9141974c49	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:08.554975	{}	notification-service	\N	\N	88490ae6-874e-42ae-b91b-2897167ac787	\N	\N	\N
ead4806e-8d94-4eeb-a454-4380fdf52613	TransactionCompletedEvent	PAYMENT	88490ae6-874e-42ae-b91b-2897167ac787	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:08.611135	{}	payment-service	\N	\N	\N	\N	\N	\N
efe9a3da-3e15-49a1-b337-2c292c609a7d	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:08.876387	{}	wallet-service	\N	\N	6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	\N	\N	\N
7d0e4b1b-f2f6-48b5-a410-097c723a777f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:08.902411	{}	notification-service	\N	\N	6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	\N	\N	\N
18ff40fb-12c1-4d7f-ac7d-5acbd96a4bbc	TransactionCompletedEvent	PAYMENT	6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:09.130837	{}	payment-service	\N	\N	\N	\N	\N	\N
0f3dc508-b902-4e2d-8237-d5bd91590bee	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:09.957138	{}	wallet-service	\N	\N	6e640267-5be3-495f-a0c7-6b2568cfc837	\N	\N	\N
8d0a045e-66ed-4571-a460-f9b71a76acbc	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:09.977929	{}	notification-service	\N	\N	6e640267-5be3-495f-a0c7-6b2568cfc837	\N	\N	\N
129da583-3678-4719-b7e9-77aa1851e3ed	TransactionCompletedEvent	PAYMENT	6e640267-5be3-495f-a0c7-6b2568cfc837	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:10.155502	{}	payment-service	\N	\N	\N	\N	\N	\N
47add44b-a948-4045-ba75-7307252a70af	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:12.438052	{}	wallet-service	\N	\N	0a5389b5-9d97-4042-957e-3996ccee3eb7	\N	\N	\N
83379442-cebe-41a9-9359-76a06af22cb4	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:12.451949	{}	notification-service	\N	\N	0a5389b5-9d97-4042-957e-3996ccee3eb7	\N	\N	\N
15d2f958-e9cb-4d2d-b77a-385197dbeef7	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:12.620487	{}	wallet-service	\N	\N	d939b0a1-1767-477b-8a1d-6a202b45f68e	\N	\N	\N
86c70d79-a3e4-4ef7-9533-9aa9edca05d8	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:12.642448	{}	notification-service	\N	\N	d939b0a1-1767-477b-8a1d-6a202b45f68e	\N	\N	\N
07ae7769-fcee-45cd-835d-256979bfa513	TransactionCompletedEvent	PAYMENT	0a5389b5-9d97-4042-957e-3996ccee3eb7	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:12.687478	{}	payment-service	\N	\N	\N	\N	\N	\N
99187dc3-21b5-4d62-b541-46d062892434	TransactionCompletedEvent	PAYMENT	d939b0a1-1767-477b-8a1d-6a202b45f68e	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:12.700093	{}	payment-service	\N	\N	\N	\N	\N	\N
fc70e233-7e95-45c1-86ec-8ea1ee23af31	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:13.950356	{}	wallet-service	\N	\N	0c499f4a-6ecb-46d3-ace6-2020f38a32af	\N	\N	\N
01a014a0-1e65-4c9e-bd21-875d1b173813	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:13.962114	{}	notification-service	\N	\N	0c499f4a-6ecb-46d3-ace6-2020f38a32af	\N	\N	\N
57638b45-2b21-48f4-975f-8b63ec145cad	TransactionCompletedEvent	PAYMENT	0c499f4a-6ecb-46d3-ace6-2020f38a32af	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:14.231046	{}	payment-service	\N	\N	\N	\N	\N	\N
1d05a641-0fc9-42cd-8c8e-929d5445b68b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:18.18569	{}	wallet-service	\N	\N	38408074-fe23-47af-b6c2-39d74a0e1a7e	\N	\N	\N
4ef70f48-6ab5-46d9-a22d-cfe506bcb7a2	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:18.203404	{}	notification-service	\N	\N	38408074-fe23-47af-b6c2-39d74a0e1a7e	\N	\N	\N
7c13ba36-1327-4d13-8d79-543aff7a6ad3	TransactionCompletedEvent	PAYMENT	38408074-fe23-47af-b6c2-39d74a0e1a7e	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:18.27949	{}	payment-service	\N	\N	\N	\N	\N	\N
9f175d55-3774-4b84-9618-f187eedcec0e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:18.544878	{}	wallet-service	\N	\N	8548e072-e63d-4003-b9b6-8e6bce9359c2	\N	\N	\N
d6947ac9-fdf1-4cfc-97c5-cd882d25ea00	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:18.567376	{}	notification-service	\N	\N	8548e072-e63d-4003-b9b6-8e6bce9359c2	\N	\N	\N
87ecbb42-6dc2-4529-ba63-9c9a9a495074	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:18.717668	{}	wallet-service	\N	\N	747894f3-e312-455f-b158-c6b0b5b8ee15	\N	\N	\N
cc031a2d-8890-439c-a473-4bf4d12fbea5	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:18.731744	{}	notification-service	\N	\N	747894f3-e312-455f-b158-c6b0b5b8ee15	\N	\N	\N
f3a373a3-1f3a-41a8-9494-32abd0161ed0	TransactionCompletedEvent	PAYMENT	8548e072-e63d-4003-b9b6-8e6bce9359c2	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:18.80181	{}	payment-service	\N	\N	\N	\N	\N	\N
1c8e49d8-72f8-4f24-b2e4-406a2e5bf091	TransactionCompletedEvent	PAYMENT	747894f3-e312-455f-b158-c6b0b5b8ee15	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:18.819627	{}	payment-service	\N	\N	\N	\N	\N	\N
88b2838b-1bf2-468c-a85c-1144e0220e0e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:18.90037	{}	wallet-service	\N	\N	9e1ce6e1-9761-47b4-bec3-d6af16641304	\N	\N	\N
5b38b6e2-36f4-45f3-8d3b-3e4493ba8dbd	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:18.920984	{}	notification-service	\N	\N	9e1ce6e1-9761-47b4-bec3-d6af16641304	\N	\N	\N
dac0eb99-8c9f-40bf-9efc-299f8e6dfbfd	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:22:19.02563	{}	wallet-service	\N	\N	e9bc8c63-b24f-4463-a2b8-aff030335e7a	\N	\N	\N
84fb8f37-10a3-4ca3-8af6-4960f752f25b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:22:19.038535	{}	notification-service	\N	\N	e9bc8c63-b24f-4463-a2b8-aff030335e7a	\N	\N	\N
f141ae18-6d23-48c7-969b-6fe7f27f470c	TransactionCompletedEvent	PAYMENT	9e1ce6e1-9761-47b4-bec3-d6af16641304	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:19.335685	{}	payment-service	\N	\N	\N	\N	\N	\N
d7e1fede-9681-4a9e-b24b-f1ac9a7fbf06	TransactionCompletedEvent	PAYMENT	e9bc8c63-b24f-4463-a2b8-aff030335e7a	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:22:19.345853	{}	payment-service	\N	\N	\N	\N	\N	\N
7a4fde07-a7a4-4cc6-a5a1-29aabb21161f	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:30:56.455456	{}	wallet-service	\N	\N	cae81c18-7daa-4ca9-93f9-be8138f79967	\N	\N	\N
dc3d6aac-41b5-4625-a36e-6e5afdc2317e	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:30:56.740466	{}	notification-service	\N	\N	cae81c18-7daa-4ca9-93f9-be8138f79967	\N	\N	\N
d0e22887-e9c5-4098-ba43-ff9746fdf74a	TransactionCompletedEvent	PAYMENT	cae81c18-7daa-4ca9-93f9-be8138f79967	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:30:57.216381	{}	payment-service	\N	\N	\N	\N	\N	\N
a645dbb3-319d-49d8-85ee-2261280974a0	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:30:58.31709	{}	wallet-service	\N	\N	ca4f52df-64e9-4a9a-a77d-501538ba975d	\N	\N	\N
a613b45b-7ceb-44e8-867b-b6e215da2031	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:30:58.519414	{}	notification-service	\N	\N	ca4f52df-64e9-4a9a-a77d-501538ba975d	\N	\N	\N
ad596dde-ff98-4f08-8289-0a652dacaba3	TransactionCompletedEvent	PAYMENT	ca4f52df-64e9-4a9a-a77d-501538ba975d	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:30:58.859819	{}	payment-service	\N	\N	\N	\N	\N	\N
35626dc0-fbe8-4f08-88e5-b10bd1e4615b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:30:59.289993	{}	wallet-service	\N	\N	e4f21875-6aed-4377-bea4-5bf7f542e0f6	\N	\N	\N
ce23775d-091a-4354-b47c-b055c53a8917	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:30:59.356754	{}	notification-service	\N	\N	e4f21875-6aed-4377-bea4-5bf7f542e0f6	\N	\N	\N
35d3a3f9-203d-404c-8b51-db22e89d4df5	TransactionCompletedEvent	PAYMENT	e4f21875-6aed-4377-bea4-5bf7f542e0f6	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:30:59.480217	{}	payment-service	\N	\N	\N	\N	\N	\N
8de5a959-e978-4e7f-bf29-4e5161d0a9f4	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:31:05.335685	{}	wallet-service	\N	\N	f8e39125-44ff-4d39-90d8-4f724ced4a87	\N	\N	\N
82aadca7-2a48-44f5-be36-552d43f5c248	TransactionCompletedEvent	PAYMENT	f8e39125-44ff-4d39-90d8-4f724ced4a87	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:31:05.562959	{}	payment-service	\N	\N	\N	\N	\N	\N
d10565a8-a4c3-409d-8e6c-4c124dc9073c	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:31:05.636552	{}	notification-service	\N	\N	f8e39125-44ff-4d39-90d8-4f724ced4a87	\N	\N	\N
a5e30991-4751-4df7-b115-0d58064c9066	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:31:47.357015	{}	wallet-service	\N	\N	25e9f842-6a95-477f-a881-ba9aef00e2da	\N	\N	\N
1c93a1e6-3c64-4802-8f24-ddc86a6a4c1f	TransactionCompletedEvent	PAYMENT	25e9f842-6a95-477f-a881-ba9aef00e2da	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:31:47.755166	{}	payment-service	\N	\N	\N	\N	\N	\N
b6815905-eac6-4735-adf4-1003dc1e4414	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:31:48.122829	{}	notification-service	\N	\N	25e9f842-6a95-477f-a881-ba9aef00e2da	\N	\N	\N
beb48ba3-03dd-4090-92a4-c661f257246b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:31:48.122829	{}	notification-service	\N	\N	25e9f842-6a95-477f-a881-ba9aef00e2da	\N	\N	\N
cdf5f081-9d3d-48fb-993f-20e4ad40ec6e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:31:50.158254	{}	wallet-service	\N	\N	c01d7925-c1a0-43b0-baea-93be062d6c88	\N	\N	\N
063ece32-a902-4ddc-9c9d-697c6cd05345	TransactionCompletedEvent	PAYMENT	c01d7925-c1a0-43b0-baea-93be062d6c88	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:31:50.348768	{}	payment-service	\N	\N	\N	\N	\N	\N
43cdbb5e-b319-40bc-9fd7-6d66392eb769	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:31:50.684109	{}	notification-service	\N	\N	c01d7925-c1a0-43b0-baea-93be062d6c88	\N	\N	\N
a9908ee4-7f1a-455d-b040-ba87db7c6104	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:31:56.126952	{}	wallet-service	\N	\N	ed0a926c-1fae-469d-8c62-a0af11c4c70f	\N	\N	\N
5b34b2d7-8f03-4c7e-a358-60d17a99bafd	TransactionCompletedEvent	PAYMENT	ed0a926c-1fae-469d-8c62-a0af11c4c70f	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:31:56.483734	{}	payment-service	\N	\N	\N	\N	\N	\N
42e3a606-bfe3-4d07-8cda-d34cd89981a5	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:00.34309	{}	wallet-service	\N	\N	0299746d-5431-4a09-bbac-891e1935a4dd	\N	\N	\N
3db6dcbb-63cc-4b65-850f-95ee41b659ea	TransactionCompletedEvent	PAYMENT	0299746d-5431-4a09-bbac-891e1935a4dd	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:00.517316	{}	payment-service	\N	\N	\N	\N	\N	\N
6907db53-938b-46da-bd4e-757d8ca9e8a6	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:00.841596	{}	wallet-service	\N	\N	193c0982-00ea-400d-904e-7d22c110f61f	\N	\N	\N
1babec1c-4a23-4dfb-a94a-6932f3eed38d	TransactionCompletedEvent	PAYMENT	193c0982-00ea-400d-904e-7d22c110f61f	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:01.035695	{}	payment-service	\N	\N	\N	\N	\N	\N
953ea050-6a05-451b-aecd-1cc6f9736447	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:03.050639	{}	wallet-service	\N	\N	61444234-176a-4d14-b511-b378a112222e	\N	\N	\N
be9555b4-20f3-4404-85ba-1041534b028b	TransactionCompletedEvent	PAYMENT	61444234-176a-4d14-b511-b378a112222e	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:03.584384	{}	payment-service	\N	\N	\N	\N	\N	\N
5e536d5c-06f0-4a9c-a5ef-71a62f801a0b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:16.281065	{}	wallet-service	\N	\N	3cd18a20-d73b-4a98-b6f9-af72a1041a5e	\N	\N	\N
5cdc549c-2c0c-4934-b424-6850b7e64d3b	TransactionCompletedEvent	PAYMENT	3cd18a20-d73b-4a98-b6f9-af72a1041a5e	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:16.737954	{}	payment-service	\N	\N	\N	\N	\N	\N
94f3e16a-8b4d-42cc-b7d7-0ee4d0f6990e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:17.699013	{}	wallet-service	\N	\N	b8bf6bc7-397b-43ee-ba43-0076d20ca873	\N	\N	\N
40de694b-d152-4632-951b-596abe93962c	TransactionCompletedEvent	PAYMENT	b8bf6bc7-397b-43ee-ba43-0076d20ca873	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:18.294155	{}	payment-service	\N	\N	\N	\N	\N	\N
db154499-330f-4171-81bf-022e2d4b6cad	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:18.433596	{}	wallet-service	\N	\N	e796ca0f-338f-4f4d-9134-a1f10185297c	\N	\N	\N
83231736-b9ff-470a-8125-ac4fcf09432e	TransactionCompletedEvent	PAYMENT	e796ca0f-338f-4f4d-9134-a1f10185297c	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:18.817016	{}	payment-service	\N	\N	\N	\N	\N	\N
8e95687a-c23d-437f-8036-aaf6b2c66e1f	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:18.942736	{}	wallet-service	\N	\N	da68c54b-a9d2-4943-97be-40730c3895a3	\N	\N	\N
55dff714-2bba-4b66-8377-691e234c6fff	TransactionCompletedEvent	PAYMENT	da68c54b-a9d2-4943-97be-40730c3895a3	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:19.338073	{}	payment-service	\N	\N	\N	\N	\N	\N
201ba4f0-bbb4-4a52-8944-448283905e7c	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:20.745625	{}	wallet-service	\N	\N	63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	\N	\N	\N
d3c8f92e-001e-4982-b370-1b8f98583840	TransactionCompletedEvent	PAYMENT	63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:32:21.004527	{}	payment-service	\N	\N	\N	\N	\N	\N
2e291597-943d-4f07-b0be-9c6f510b9597	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:37.858556	{}	notification-service	\N	\N	ed0a926c-1fae-469d-8c62-a0af11c4c70f	\N	\N	\N
752e2132-84cc-4551-991a-6300363cea3b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:37.850381	{}	notification-service	\N	\N	a5ec9fa0-ed38-4b34-9ef7-1bebd0bac4c2	\N	\N	\N
e184be8b-cde2-4807-b7e0-49e5306b3e07	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:37.858014	{}	notification-service	\N	\N	61444234-176a-4d14-b511-b378a112222e	\N	\N	\N
3a6e390d-16ef-4bbe-b40b-d678110b6f44	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:37.803209	{}	notification-service	\N	\N	ed0a926c-1fae-469d-8c62-a0af11c4c70f	\N	\N	\N
ae268076-0970-42da-b667-ea43b5d0d822	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.359407	{}	notification-service	\N	\N	0299746d-5431-4a09-bbac-891e1935a4dd	\N	\N	\N
878bfaf5-967c-48ea-a44d-151495f4192d	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.399299	{}	notification-service	\N	\N	0299746d-5431-4a09-bbac-891e1935a4dd	\N	\N	\N
f9236a64-0fff-4e71-8768-e7b1bfcfb722	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.415943	{}	notification-service	\N	\N	da68c54b-a9d2-4943-97be-40730c3895a3	\N	\N	\N
c35b6a6e-b243-48a4-a3a4-6a6e1d78f61e	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.466272	{}	notification-service	\N	\N	193c0982-00ea-400d-904e-7d22c110f61f	\N	\N	\N
53b56e08-c09c-4f24-a675-f30f547b7b49	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.51309	{}	notification-service	\N	\N	193c0982-00ea-400d-904e-7d22c110f61f	\N	\N	\N
852aec39-d4c9-4893-9782-007b9e8f3fb4	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.520261	{}	notification-service	\N	\N	63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	\N	\N	\N
75e4371f-4bd6-4b05-8a9f-9109d361ea98	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.536371	{}	notification-service	\N	\N	3cd18a20-d73b-4a98-b6f9-af72a1041a5e	\N	\N	\N
a359e5e1-d386-494a-b1c4-684bce401048	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.616475	{}	notification-service	\N	\N	b8bf6bc7-397b-43ee-ba43-0076d20ca873	\N	\N	\N
8f561c12-1d3d-469d-b52c-329c73cbf248	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.658878	{}	notification-service	\N	\N	b8bf6bc7-397b-43ee-ba43-0076d20ca873	\N	\N	\N
47c027f2-e712-4305-b093-7428466ec216	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:38.690472	{}	notification-service	\N	\N	e796ca0f-338f-4f4d-9134-a1f10185297c	\N	\N	\N
6143c6bf-868a-4a9e-98cf-4b8ff8056604	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:57.961773	{}	notification-service	\N	\N	0a9357f6-9e1f-428a-8268-285ea06316cf	\N	\N	\N
15b60698-d7d9-4f7a-9232-a12cf725cea7	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:32:59.841248	{}	wallet-service	\N	\N	bd6fe262-f6c9-412d-878e-902815944bb9	\N	\N	\N
919ef789-8eb6-478a-adf1-628a9a086424	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:32:59.92583	{}	notification-service	\N	\N	bd6fe262-f6c9-412d-878e-902815944bb9	\N	\N	\N
f86571e1-0f05-4e8f-82eb-23135747b73d	WALLET_BALANCE_CHANGED	WALLET	55555555-5555-5555-5555-555555555555	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:33:00.047401	{}	wallet-service	\N	\N	bd6fe262-f6c9-412d-878e-902815944bb9	\N	\N	\N
5ffb0829-2cd8-4233-849a-a598001df640	TransactionInitiatedEvent	PAYMENT	bd6fe262-f6c9-412d-878e-902815944bb9	payment-service: TransactionInitiatedEvent	\N	2026-12-04 05:33:00.079142	{}	payment-service	\N	\N	\N	\N	\N	\N
943b9324-9cce-4b82-bd36-df9d35d90eac	NOTIFICATION_CREATED	NOTIFICATION	e5555555-5555-5555-5555-555555555555	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:33:00.2293	{}	notification-service	\N	\N	bd6fe262-f6c9-412d-878e-902815944bb9	\N	\N	\N
f461354a-7871-4ec4-b565-05d440a70225	TransactionCompletedEvent	PAYMENT	bd6fe262-f6c9-412d-878e-902815944bb9	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:33:00.636716	{}	payment-service	\N	\N	\N	\N	\N	\N
7bb79314-ac3a-4e4d-b7b5-cf7ddfb6d06c	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:33:18.073086	{}	notification-service	\N	\N	a265a6df-1e5d-4eed-971e-7a7cc47a27d1	\N	\N	\N
f34d9c5e-ddc3-4413-a29f-69c7f9c79c00	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:33:18.823694	{}	wallet-service	\N	\N	0b82359a-4be0-45cf-9a2e-a14f75173f99	\N	\N	\N
5b582489-0171-46ac-9594-20211d236474	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:33:18.841511	{}	notification-service	\N	\N	0b82359a-4be0-45cf-9a2e-a14f75173f99	\N	\N	\N
d800458c-1f82-4341-9147-37c4704a7721	WALLET_BALANCE_CHANGED	WALLET	55555555-5555-5555-5555-555555555555	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:33:18.850837	{}	wallet-service	\N	\N	0b82359a-4be0-45cf-9a2e-a14f75173f99	\N	\N	\N
e0598b78-14a1-4d6f-a80d-eefb3534e07a	TransactionInitiatedEvent	PAYMENT	0b82359a-4be0-45cf-9a2e-a14f75173f99	payment-service: TransactionInitiatedEvent	\N	2026-12-04 05:33:18.849483	{}	payment-service	\N	\N	\N	\N	\N	\N
ab958540-0cb8-4926-ad6f-b0b141fda3aa	NOTIFICATION_CREATED	NOTIFICATION	e5555555-5555-5555-5555-555555555555	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:33:18.870935	{}	notification-service	\N	\N	0b82359a-4be0-45cf-9a2e-a14f75173f99	\N	\N	\N
948b6b03-3c91-4f53-85bf-fcc46e800f90	TransactionCompletedEvent	PAYMENT	0b82359a-4be0-45cf-9a2e-a14f75173f99	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:33:19.363523	{}	payment-service	\N	\N	\N	\N	\N	\N
d0b0cf7d-0d20-4b20-8eda-4e3f4b6f0eae	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:06.598336	{}	wallet-service	\N	\N	45adc9c1-7c2c-4395-a8ad-774cb6875169	\N	\N	\N
d9bb4168-1690-4403-9596-b40ae734bffa	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:06.691922	{}	notification-service	\N	\N	45adc9c1-7c2c-4395-a8ad-774cb6875169	\N	\N	\N
33383263-838d-4176-8b06-3218c0971401	TransactionCompletedEvent	PAYMENT	45adc9c1-7c2c-4395-a8ad-774cb6875169	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:07.054089	{}	payment-service	\N	\N	\N	\N	\N	\N
b0995b3e-4d12-4fda-b034-350f9fa718f0	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:07.673964	{}	wallet-service	\N	\N	7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	\N	\N	\N
1a2a935c-c3fe-4343-92e8-80e289e7bd8e	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:07.694577	{}	notification-service	\N	\N	7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	\N	\N	\N
ff397ecd-c81c-4010-b894-151440aba0d2	TransactionCompletedEvent	PAYMENT	7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:07.768053	{}	payment-service	\N	\N	\N	\N	\N	\N
ffd2963b-159c-42e4-944b-d2f44d6b7cd9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:08.186348	{}	wallet-service	\N	\N	b1f66ac8-fede-4bb9-8803-998d463660be	\N	\N	\N
b6eade82-47ad-4dae-86d8-b1b53394a983	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:08.223519	{}	notification-service	\N	\N	b1f66ac8-fede-4bb9-8803-998d463660be	\N	\N	\N
0858cd93-6f26-4a8e-bb2e-35c9d79877af	TransactionCompletedEvent	PAYMENT	b1f66ac8-fede-4bb9-8803-998d463660be	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:08.28225	{}	payment-service	\N	\N	\N	\N	\N	\N
a911255d-26e9-4980-a098-32f130e9d710	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:17.063653	{}	notification-service	\N	\N	050d4752-c3af-4bf8-9dd0-f6a85f4e7152	\N	\N	\N
b477adc2-c78f-4bb0-823c-5ad27198319b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:17.935676	{}	wallet-service	\N	\N	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	\N	\N	\N
7add7b5a-a229-4c62-aac5-a4de8d157815	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:17.984831	{}	notification-service	\N	\N	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	\N	\N	\N
1fb05830-a9e4-44c4-a4eb-95a8feeb82fd	WALLET_BALANCE_CHANGED	WALLET	55555555-5555-5555-5555-555555555555	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:18.028082	{}	wallet-service	\N	\N	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	\N	\N	\N
93b206ef-523e-4e2d-86b4-b87afee07026	NOTIFICATION_CREATED	NOTIFICATION	e5555555-5555-5555-5555-555555555555	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:18.060522	{}	notification-service	\N	\N	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	\N	\N	\N
83754d13-8d4c-49a8-ae9a-c0ba50aa2942	TransactionInitiatedEvent	PAYMENT	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	payment-service: TransactionInitiatedEvent	\N	2026-12-04 05:34:18.419436	{}	payment-service	\N	\N	\N	\N	\N	\N
cb43911e-a4fa-483c-8cc2-200005c40c92	TransactionCompletedEvent	PAYMENT	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:18.46768	{}	payment-service	\N	\N	\N	\N	\N	\N
5cf7fb26-4424-4aea-8ad6-642b24f7c809	NOTIFICATION_CREATED	NOTIFICATION	m0000001-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:38.302575	{}	notification-service	\N	\N	527327a5-7f8a-40a5-8d62-d0fce606e37a	\N	\N	\N
a5446130-7fbb-4d75-8659-39d29ee76b78	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:48.510823	{}	wallet-service	\N	\N	62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	\N	\N	\N
d4357787-1322-440d-9711-b80377fa21ff	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:48.522727	{}	notification-service	\N	\N	62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	\N	\N	\N
ca654c72-ca1b-4f2e-ab06-826684bc78b7	TransactionCompletedEvent	PAYMENT	62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:48.591289	{}	payment-service	\N	\N	\N	\N	\N	\N
47790aaf-10b6-4ae9-a1e4-5468c036ee62	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:50.762828	{}	wallet-service	\N	\N	9e26c949-a8c0-4a35-a073-d497bb0cc412	\N	\N	\N
54335a13-bc6b-4861-9666-577f717965dd	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:50.787431	{}	notification-service	\N	\N	9e26c949-a8c0-4a35-a073-d497bb0cc412	\N	\N	\N
e93171cf-25a9-4070-9877-a77efd9e1823	TransactionCompletedEvent	PAYMENT	9e26c949-a8c0-4a35-a073-d497bb0cc412	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:51.111574	{}	payment-service	\N	\N	\N	\N	\N	\N
5a18cffa-d988-4a7e-9638-103860efa82f	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:51.269337	{}	wallet-service	\N	\N	3d198caf-9e9a-4d73-90d9-ee20ffb293bc	\N	\N	\N
2afd99f1-56d4-4481-aebe-8e166fb0bb62	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:51.304869	{}	notification-service	\N	\N	3d198caf-9e9a-4d73-90d9-ee20ffb293bc	\N	\N	\N
025f8eb4-322e-428f-9a31-6993658b5131	TransactionCompletedEvent	PAYMENT	3d198caf-9e9a-4d73-90d9-ee20ffb293bc	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:51.629911	{}	payment-service	\N	\N	\N	\N	\N	\N
bbbac72e-18bc-4107-a11d-856d50fb4445	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:34:53.566355	{}	wallet-service	\N	\N	8ae7f0cb-c70e-4274-946e-c4db6b002076	\N	\N	\N
7de4ad19-1b78-410e-9189-8e8fcbdafe1b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:34:53.613131	{}	notification-service	\N	\N	8ae7f0cb-c70e-4274-946e-c4db6b002076	\N	\N	\N
78d55ab5-496d-4c32-ab77-64217c710792	TransactionCompletedEvent	PAYMENT	8ae7f0cb-c70e-4274-946e-c4db6b002076	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:34:53.673293	{}	payment-service	\N	\N	\N	\N	\N	\N
cc6024ac-df6e-4f86-8769-9931b66c0c85	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:35:00.73699	{}	wallet-service	\N	\N	797bc92f-8c6c-4de6-9df2-f812ecea907f	\N	\N	\N
ba7edb19-f6c5-4b67-a60a-89212fa5b6a6	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:35:00.750627	{}	notification-service	\N	\N	797bc92f-8c6c-4de6-9df2-f812ecea907f	\N	\N	\N
da671ad0-d347-47f2-86ad-8f11af0764a6	TransactionCompletedEvent	PAYMENT	797bc92f-8c6c-4de6-9df2-f812ecea907f	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:35:00.760379	{}	payment-service	\N	\N	\N	\N	\N	\N
c7a1c487-1431-41ae-8185-cc89334a09dc	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:35:01.265256	{}	wallet-service	\N	\N	4695407a-4330-41f9-8606-4442fc7563b7	\N	\N	\N
94c65e7b-1cff-433c-8a16-ecbeb73e9ec9	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:35:01.279835	{}	notification-service	\N	\N	4695407a-4330-41f9-8606-4442fc7563b7	\N	\N	\N
eb79b16b-7327-4582-8ae0-b9425b51d83e	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:35:01.464699	{}	wallet-service	\N	\N	8b0b8de9-8583-4aac-983d-aa70e747aa32	\N	\N	\N
68b27708-25a1-4911-92be-dda1b2e78793	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:35:01.476898	{}	notification-service	\N	\N	8b0b8de9-8583-4aac-983d-aa70e747aa32	\N	\N	\N
88283eb7-c24c-4d6f-b3da-7c72250bc1d9	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:35:01.602787	{}	wallet-service	\N	\N	8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	\N	\N	\N
b7c65d90-1528-49a6-b01c-83b068a71f61	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:35:01.619649	{}	notification-service	\N	\N	8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	\N	\N	\N
31c4edfc-d683-4568-89c4-722501eb0392	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:35:01.766078	{}	wallet-service	\N	\N	9e96c974-2dc0-4c25-9c8c-1116ecd479aa	\N	\N	\N
a87f49ff-1eb6-4244-a991-0839781ca1bf	TransactionCompletedEvent	PAYMENT	4695407a-4330-41f9-8606-4442fc7563b7	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:35:01.77692	{}	payment-service	\N	\N	\N	\N	\N	\N
d945fa73-fbb6-405c-b3a5-9fc284f52f94	TransactionCompletedEvent	PAYMENT	8b0b8de9-8583-4aac-983d-aa70e747aa32	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:35:01.7951	{}	payment-service	\N	\N	\N	\N	\N	\N
ac8a2c24-6170-4a82-b606-ba5de700a753	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:35:01.79207	{}	notification-service	\N	\N	9e96c974-2dc0-4c25-9c8c-1116ecd479aa	\N	\N	\N
f6762e6e-1830-4253-a42d-795e2dd1c2b3	TransactionCompletedEvent	PAYMENT	8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:35:01.80551	{}	payment-service	\N	\N	\N	\N	\N	\N
3c8b8804-af7b-47e7-962b-dc6408cccb22	TransactionCompletedEvent	PAYMENT	9e96c974-2dc0-4c25-9c8c-1116ecd479aa	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:35:02.31781	{}	payment-service	\N	\N	\N	\N	\N	\N
7f971b34-151e-4505-aac4-b01a798e3371	WALLET_BALANCE_CHANGED	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:38:12.840513	{}	wallet-service	\N	\N	c1965bab-dc3b-4b52-b359-3cae82b25fb9	\N	\N	\N
42cb71eb-7fa9-4869-8d3d-62e83dcb2731	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 05:38:12.852834	{}	wallet-service	\N	\N	c1965bab-dc3b-4b52-b359-3cae82b25fb9	\N	\N	\N
debb46ef-f739-4ae9-a154-f97b58a109db	NOTIFICATION_CREATED	NOTIFICATION	a918bf01-fd79-49f0-b8fc-3b0967e12112	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:38:12.869308	{}	notification-service	\N	\N	c1965bab-dc3b-4b52-b359-3cae82b25fb9	\N	\N	\N
73ad80e3-5526-49d0-ab30-730d096427bd	TransactionInitiatedEvent	PAYMENT	c1965bab-dc3b-4b52-b359-3cae82b25fb9	payment-service: TransactionInitiatedEvent	\N	2026-12-04 05:38:12.99708	{}	payment-service	\N	\N	\N	\N	\N	\N
a8750cee-de78-4a8e-8c82-86ebb51d7aed	TransactionCompletedEvent	PAYMENT	c1965bab-dc3b-4b52-b359-3cae82b25fb9	payment-service: TransactionCompletedEvent	\N	2026-12-04 05:38:13.00577	{}	payment-service	\N	\N	\N	\N	\N	\N
7f3c61f4-aadb-4a82-ab7c-59327a9ab75f	NOTIFICATION_CREATED	NOTIFICATION	48e206f3-9b4a-492b-9afe-b089b27ee83c	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 05:38:14.04346	{}	notification-service	\N	\N	c1965bab-dc3b-4b52-b359-3cae82b25fb9	\N	\N	\N
33d6b677-b243-495b-98ae-06befb35f36b	BANNER_UPDATED	PROMOTION_BANNER	7eb25287-dc53-4a8f-91fb-884a3f98062d	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-04 05:48:23.10119	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: Gửi Tiết Kiệm Nhận Thưởng
010fa1ad-dcaf-483d-8304-6439c9ce30c3	BANNER_UPDATED	PROMOTION_BANNER	2f56928d-238b-4772-bf73-982f38e978aa	notification-service: BANNER_UPDATED	m0000001-0000-0000-0000-000000000001	2026-12-04 05:48:31.857788	{}	notification-service	\N	\N	\N	\N	\N	Cập nhật banner: Thanh Toán Hóa Đơn Hoàn 20K
3949663d-4c8b-43f6-922f-bcd7c8de28e6	NOTIFICATION_CREATED	NOTIFICATION	c4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:15:23.427729	{}	notification-service	\N	\N	63b57e58-b206-4722-87e4-8916011d68d8	\N	\N	\N
181c8492-0553-429d-828a-8ebeeb34d0e5	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:15:26.364807	{}	wallet-service	\N	\N	5814da1e-9adb-436d-a51c-389f41cbfc38	\N	\N	\N
d873d055-c8c5-40e3-b14b-57fc3a9f6764	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:15:26.488249	{}	notification-service	\N	\N	5814da1e-9adb-436d-a51c-389f41cbfc38	\N	\N	\N
8d2b615a-cf38-4fdc-9cb0-36d33c9bbee2	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:15:26.495099	{}	wallet-service	\N	\N	34afd391-fb9c-4cb7-8153-a92b91c406c4	\N	\N	\N
4a39659f-c0f6-4794-a8f7-ba42cfe7f50b	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:15:26.534198	{}	notification-service	\N	\N	34afd391-fb9c-4cb7-8153-a92b91c406c4	\N	\N	\N
1204f767-98dd-441b-947b-912b3f211fe0	TransactionCompletedEvent	PAYMENT	34afd391-fb9c-4cb7-8153-a92b91c406c4	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:15:27.38353	{}	payment-service	\N	\N	\N	\N	\N	\N
60b930f9-5472-41df-a405-3c6de10c2821	TransactionCompletedEvent	PAYMENT	5814da1e-9adb-436d-a51c-389f41cbfc38	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:15:27.590253	{}	payment-service	\N	\N	\N	\N	\N	\N
7cdb7d66-4b79-49e9-b075-2e9eae377d57	NOTIFICATION_CREATED	NOTIFICATION	a11ce000-0000-0000-0000-000000000001	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:15:59.594659	{}	notification-service	\N	\N	c0000000-0000-0000-0000-000000000001	\N	\N	\N
91a3871f-baf1-4118-934f-7a1941d5cef1	NOTIFICATION_CREATED	NOTIFICATION	b0b00000-0000-0000-0000-000000000002	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:15:59.622512	{}	notification-service	\N	\N	c0000000-0000-0000-0000-000000000001	\N	\N	\N
b60072bb-9d2d-49be-8f12-60d9051fefa1	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:16.61622	{}	wallet-service	\N	\N	ace29003-b06c-44ed-aef8-a9e9b1fae741	\N	\N	\N
619fcc4c-722e-44be-a065-dbce7c2602d2	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:16.655777	{}	notification-service	\N	\N	ace29003-b06c-44ed-aef8-a9e9b1fae741	\N	\N	\N
0ea87ba0-64b2-4ae6-ae79-864a7b99d792	TransactionCompletedEvent	PAYMENT	ace29003-b06c-44ed-aef8-a9e9b1fae741	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:17.10527	{}	payment-service	\N	\N	\N	\N	\N	\N
22253c8a-d238-4ead-9442-7aa79f38ef84	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:17.127662	{}	wallet-service	\N	\N	e5eb586e-ceb5-4727-9e87-918627b5d6f1	\N	\N	\N
7fdaa4bc-5f29-4751-8781-0b8f0dedc1a0	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:17.174065	{}	notification-service	\N	\N	e5eb586e-ceb5-4727-9e87-918627b5d6f1	\N	\N	\N
c032c839-f0a2-41eb-98e3-343990affd62	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:17.520172	{}	wallet-service	\N	\N	ef8f2f76-f64e-491a-a8ba-06369f192926	\N	\N	\N
39218d4d-baef-4c95-ab63-b4024857692b	NOTIFICATION_CREATED	NOTIFICATION	c3333333-3333-3333-3333-333333333333	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:17.532806	{}	notification-service	\N	\N	ef8f2f76-f64e-491a-a8ba-06369f192926	\N	\N	\N
da470f71-bd84-440e-97f7-b0e68fb46ddd	TransactionCompletedEvent	PAYMENT	e5eb586e-ceb5-4727-9e87-918627b5d6f1	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:17.620197	{}	payment-service	\N	\N	\N	\N	\N	\N
4c3a0055-17b1-4554-be8e-a23bf14e69ef	TransactionCompletedEvent	PAYMENT	ef8f2f76-f64e-491a-a8ba-06369f192926	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:17.628898	{}	payment-service	\N	\N	\N	\N	\N	\N
76dab4e4-25b8-4641-8b6d-420ad9c4fa74	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:18.687871	{}	wallet-service	\N	\N	b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	\N	\N	\N
77f63c23-e794-4f1e-a82d-74eb8f9984ff	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:18.71118	{}	notification-service	\N	\N	b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	\N	\N	\N
ddaf68ed-229e-4b4b-af64-d01d56c6cb73	TransactionCompletedEvent	PAYMENT	b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:19.152873	{}	payment-service	\N	\N	\N	\N	\N	\N
2d905118-c7c9-40cb-b3f1-1fb934c9851b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:21.675783	{}	wallet-service	\N	\N	916843b0-c38e-4947-a078-0e86d524e474	\N	\N	\N
c2850b77-10a2-4d43-8372-630a19a626c7	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:21.687282	{}	notification-service	\N	\N	916843b0-c38e-4947-a078-0e86d524e474	\N	\N	\N
f2f79496-611c-436a-8580-cdb2e7eff9b6	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:21.894479	{}	wallet-service	\N	\N	49a69183-a0a8-4c96-ab63-a29ee9d24264	\N	\N	\N
fa48b52f-edac-4013-b7ba-fbecc55f0d3f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:21.910751	{}	notification-service	\N	\N	49a69183-a0a8-4c96-ab63-a29ee9d24264	\N	\N	\N
17473072-7b4c-4899-9171-5b8cc551f089	TransactionCompletedEvent	PAYMENT	916843b0-c38e-4947-a078-0e86d524e474	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:22.178296	{}	payment-service	\N	\N	\N	\N	\N	\N
fc496a0b-d34e-46ca-9b1c-a6a816d500bc	TransactionCompletedEvent	PAYMENT	49a69183-a0a8-4c96-ab63-a29ee9d24264	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:22.190608	{}	payment-service	\N	\N	\N	\N	\N	\N
3097c10d-d9c6-4d11-8fa5-ab2072ce5bd6	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:23.038071	{}	wallet-service	\N	\N	5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	\N	\N	\N
cdc3c71e-8213-4f63-b82d-6743e944985d	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:23.052542	{}	notification-service	\N	\N	5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	\N	\N	\N
3ed95c9b-2d7f-4c7a-bff1-0bda8c984987	TransactionCompletedEvent	PAYMENT	5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:23.20809	{}	payment-service	\N	\N	\N	\N	\N	\N
aaf79425-bdca-4980-ae3e-98a5dede4ddd	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:26.485084	{}	wallet-service	\N	\N	198aa864-49d9-4b4b-a863-b458173d9c21	\N	\N	\N
82457766-309f-4f10-bf1c-6b99008af38f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:26.513569	{}	notification-service	\N	\N	198aa864-49d9-4b4b-a863-b458173d9c21	\N	\N	\N
2ae85884-fdb4-45b8-9a90-40b6ab58b260	TransactionCompletedEvent	PAYMENT	198aa864-49d9-4b4b-a863-b458173d9c21	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:26.739175	{}	payment-service	\N	\N	\N	\N	\N	\N
8df51b41-5ffa-4f6d-a3f5-3b4c4d6e4a6b	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:27.000688	{}	wallet-service	\N	\N	8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	\N	\N	\N
eedcaf00-8389-43dc-96db-0cae6002e543	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:27.020383	{}	notification-service	\N	\N	8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	\N	\N	\N
52d92c80-fce7-46dd-b5e3-568fc9a3ec32	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:27.242841	{}	wallet-service	\N	\N	4d7241d6-52ad-4c46-b6b1-facae89f8ad7	\N	\N	\N
cf4def56-7555-4304-9294-14a8ea1b8e5c	TransactionCompletedEvent	PAYMENT	8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:27.25288	{}	payment-service	\N	\N	\N	\N	\N	\N
622cf10c-8438-4190-b810-100a24abde18	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:27.287711	{}	notification-service	\N	\N	4d7241d6-52ad-4c46-b6b1-facae89f8ad7	\N	\N	\N
a939b633-fd31-4b01-ba0a-05b30e26aba5	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:27.462997	{}	wallet-service	\N	\N	795e015a-a7c5-44da-9903-6eda32d4e330	\N	\N	\N
122dccdd-2724-488e-a93f-8a8bf3c88bc1	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:27.485445	{}	notification-service	\N	\N	795e015a-a7c5-44da-9903-6eda32d4e330	\N	\N	\N
7c1e26ab-4aa0-457e-9a27-5d597f12c5fb	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:27.65686	{}	wallet-service	\N	\N	46151022-b768-464f-bdd5-8a6b16202a02	\N	\N	\N
0b673ae0-6f03-4f24-a70b-88e3e0b9c99f	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:27.684764	{}	notification-service	\N	\N	46151022-b768-464f-bdd5-8a6b16202a02	\N	\N	\N
6607e123-e468-4351-9e30-ce6e1dcff6f5	TransactionCompletedEvent	PAYMENT	4d7241d6-52ad-4c46-b6b1-facae89f8ad7	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:27.776624	{}	payment-service	\N	\N	\N	\N	\N	\N
79a99055-bc62-44cf-806e-947c1734d3f6	TransactionCompletedEvent	PAYMENT	795e015a-a7c5-44da-9903-6eda32d4e330	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:27.789286	{}	payment-service	\N	\N	\N	\N	\N	\N
b69b7321-5363-4c84-a8cc-dbc47fff3800	TransactionCompletedEvent	PAYMENT	46151022-b768-464f-bdd5-8a6b16202a02	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:27.80463	{}	payment-service	\N	\N	\N	\N	\N	\N
b36800fc-5d4f-43b2-9915-69aa9509d896	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:29.286015	{}	wallet-service	\N	\N	73a176f2-77ef-4fe2-8aaa-d92eb0482277	\N	\N	\N
ec94e2c4-bb5b-49f4-9004-26a4923c90be	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:29.30498	{}	notification-service	\N	\N	73a176f2-77ef-4fe2-8aaa-d92eb0482277	\N	\N	\N
8f1893d2-768d-4152-bbfd-b3845ea2bf02	TransactionCompletedEvent	PAYMENT	73a176f2-77ef-4fe2-8aaa-d92eb0482277	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:29.32373	{}	payment-service	\N	\N	\N	\N	\N	\N
b19ec5e1-9619-442a-be0d-1550c3776d84	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:29.9369	{}	wallet-service	\N	\N	a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	\N	\N	\N
1d10899b-a778-4a33-9c72-9cb790d6b998	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:29.954707	{}	notification-service	\N	\N	a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	\N	\N	\N
abd22c35-16c4-443f-a734-790e21379ea6	TransactionCompletedEvent	PAYMENT	a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:30.338409	{}	payment-service	\N	\N	\N	\N	\N	\N
a13f0f13-1538-4d11-8504-257e8c724eea	WALLET_BALANCE_CHANGED	WALLET	44444444-4444-4444-4444-444444444444	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 06:16:30.484857	{}	wallet-service	\N	\N	df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	\N	\N	\N
bc20f66f-0fa0-46f7-8bab-7e9d68eca528	NOTIFICATION_CREATED	NOTIFICATION	d4444444-4444-4444-4444-444444444444	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 06:16:30.507772	{}	notification-service	\N	\N	df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	\N	\N	\N
7195e39f-1a5e-4345-8043-2964d7081f16	TransactionCompletedEvent	PAYMENT	df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	payment-service: TransactionCompletedEvent	\N	2026-12-04 06:16:30.850338	{}	payment-service	\N	\N	\N	\N	\N	\N
1eb8774b-52e4-4d23-83ed-b32db377e614	USER_REGISTERED	USER	12fe0bd6-5169-44eb-982e-0597a183f494	identity-service: USER_REGISTERED	\N	2026-12-04 06:50:33.123152	{}	identity-service	\N	\N	\N	\N	\N	\N
494bfc1c-f096-471a-86e9-df92c66a5bc5	USER_REGISTERED	USER	c9d788e9-1bb7-466e-8052-c2a48d8d43aa	identity-service: USER_REGISTERED	\N	2026-12-04 07:05:45.74627	{}	identity-service	\N	\N	\N	\N	\N	\N
f701f4be-dd53-4fc2-bb23-1a744a588fd8	WALLET_BALANCE_CHANGED	WALLET	a9d85907-f1a4-4935-ae6a-4edd6298d2de	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 07:11:06.369747	{}	wallet-service	\N	\N	b9c0f755-cf4c-3386-8d40-93b36d5a4e3f	\N	\N	\N
d195bc66-c504-40de-a49c-24a47f85c564	WALLET_BALANCE_CHANGED	WALLET	36e8a5fd-09b2-4398-b27f-cc6448b6036f	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 07:11:13.424411	{}	wallet-service	\N	\N	b78dbd62-2e94-3015-8d1a-75618e393aef	\N	\N	\N
bb92bc49-414a-46a6-8d1a-a2b5b0307c16	USER_REGISTERED	USER	06bd8f6c-2a00-4261-b6af-c1832126235a	identity-service: USER_REGISTERED	\N	2026-12-04 07:12:23.853577	{}	identity-service	\N	\N	\N	\N	\N	\N
8752c27f-801c-4ad6-a788-dcebca86dc61	WALLET_BALANCE_CHANGED	WALLET	33333333-3333-3333-3333-333333333333	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 07:17:56.053307	{}	wallet-service	\N	\N	169b2b22-fe91-340f-824f-4273cfedae2d	\N	\N	\N
44263d5f-f692-482d-90d6-f7649e28c66e	USER_REGISTERED	USER	05133471-d427-4bf2-a440-b09e7e3ff352	identity-service: USER_REGISTERED	\N	2026-12-04 07:22:49.559266	{}	identity-service	\N	\N	\N	\N	\N	\N
b6253420-ec23-470c-81f6-e240e17b44d6	USER_REGISTERED	USER	a6a81609-fbc3-4f47-a060-ea377e164413	identity-service: USER_REGISTERED	\N	2026-12-04 07:36:39.138477	{}	identity-service	\N	\N	\N	\N	\N	\N
35d12fc1-5135-47c3-832a-3f18bde7e5b0	WALLET_BALANCE_CHANGED	WALLET	70bfa254-2482-4536-bb22-27ade7be7690	wallet-service: WALLET_BALANCE_CHANGED	\N	2026-12-04 07:45:06.113795	{}	wallet-service	\N	\N	DEP-1796370299266-971	\N	\N	\N
29a7abd9-0f4d-43ab-a7ff-5e497ec41205	CASH_DEPOSIT_COMPLETED	PAYMENT	DEP-1796370299266-971	payment-service: CASH_DEPOSIT_COMPLETED	\N	2026-12-04 07:45:06.308314	{}	payment-service	\N	\N	\N	\N	\N	\N
846abb66-9077-41c1-9c15-9b8e0524c902	NOTIFICATION_CREATED	NOTIFICATION	a6a81609-fbc3-4f47-a060-ea377e164413	notification-service: NOTIFICATION_CREATED	\N	2026-12-04 07:45:06.283622	{}	notification-service	\N	\N	DEP-1796370299266-971	\N	\N	\N
f599f236-021b-487f-9a52-673f27adf32e	TransactionCompletedEvent	PAYMENT	DEP-1796370299266-971	payment-service: TransactionCompletedEvent	\N	2026-12-04 07:45:06.708103	{}	payment-service	\N	\N	\N	\N	\N	\N
\.


--
-- Data for Name: eod_batches; Type: TABLE DATA; Schema: public; Owner: ledger_app_user
--

COPY public.eod_batches (id, batch_id, value_date, next_value_date, total_debit, total_credit, delta, is_balanced, total_entries, total_postings, checksum_passed, corrupted_accounts, maker_checker_pending, outbox_pending, status, executed_by, notes, created_at) FROM stdin;
\.


--
-- Data for Name: flyway_schema_history; Type: TABLE DATA; Schema: public; Owner: ledger_app_user
--

COPY public.flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, installed_on, execution_time, success) FROM stdin;
1	1	<< Flyway Baseline >>	BASELINE	<< Flyway Baseline >>	\N	ledger_app_user	2026-11-26 09:31:36.850282	0	t
2	2	expand account code	SQL	V2__expand_account_code.sql	1121859691	ledger_app_user	2026-11-26 09:31:36.948767	28	t
3	3	expand central audit log	SQL	V3__expand_central_audit_log.sql	1042821576	ledger_app_user	2026-11-26 09:31:37.036625	28	t
4	4	add eod batches	SQL	V4__add_eod_batches.sql	-1754958675	ledger_app_user	2026-11-26 09:31:37.10814	45	t
\.


--
-- Data for Name: journal_entries; Type: TABLE DATA; Schema: public; Owner: ledger_app_user
--

COPY public.journal_entries (id, transaction_id, entry_number, entry_date, description, reference_number, status, reversal_of, metadata_json, posted_at, created_at) FROM stdin;
9e3796be-69e8-4b1b-9020-c9c67d02b3a4	DEP-1795689607005-649	1	2026-11-26	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795689607005-649	evt-DEP-1795689607005-649	POSTED	\N	{}	2026-11-26 10:40:08.707537	2026-11-26 10:40:08.707537
379188c5-c675-40ba-bdb5-15cc4e00535d	DEP-1795689696953-985	2	2026-11-26	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795689696953-985	evt-DEP-1795689696953-985	POSTED	\N	{}	2026-11-26 10:41:36.998732	2026-11-26 10:41:36.998732
db6f5c63-7231-4200-86d2-cb65ec63386e	c0000000-0000-0000-0000-000000000001	315	2026-12-04	P2P Transfer 500,000 VND from Alice to Bob	REF_TX_500K_001	POSTED	\N	{}	2026-12-04 06:16:08.48055	2026-12-04 06:16:08.48055
f810ab53-6abd-4f09-a2af-bd32879a8e0e	f316d6c4-df91-47a0-b657-d058fab27092	5	2026-11-27	Automatic TRANSFER journal posting for transaction f316d6c4-df91-47a0-b657-d058fab27092	0bf5cedc-95a5-4e62-99a8-a05c7730a44e	POSTED	\N	{}	2026-11-27 05:28:12.984582	2026-11-27 05:28:12.984582
7687054f-d703-4fa1-80d4-dea9ecdac58a	c253a04d-522f-4f74-8fd4-e2d33f85144d	6	2026-11-27	Automatic TRANSFER journal posting for transaction c253a04d-522f-4f74-8fd4-e2d33f85144d	9e06ee6d-568b-499f-8bf9-46304a1bb652	POSTED	\N	{}	2026-11-27 05:52:57.992072	2026-11-27 05:52:57.992072
2de0276d-6f27-48e2-9c12-f6c6fce4e8e5	cbb1c7a7-6d0b-3ed0-a01d-3ae109e43a03	8	2026-11-27	Automatic ACCOUNT_CLOSURE journal posting for transaction cbb1c7a7-6d0b-3ed0-a01d-3ae109e43a03	58b87021-3099-4c9c-9fa4-9582726e3215	POSTED	\N	{}	2026-11-27 07:24:50.594358	2026-11-27 07:24:50.594358
b8731aea-3b18-4a14-b5a4-c638eed90669	349280a2-f657-394f-93f9-749215be7d78	9	2026-11-27	Automatic ACCOUNT_CLOSURE journal posting for transaction 349280a2-f657-394f-93f9-749215be7d78	9a382f66-15a9-474c-81e5-3f5a54dfc05d	POSTED	\N	{}	2026-11-27 07:38:07.698775	2026-11-27 07:38:07.698775
e3c95654-3364-4074-892c-a2a4331f6992	DEP-1795766290264-448	10	2026-11-27	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795766290264-448	evt-DEP-1795766290264-448	POSTED	\N	{}	2026-11-27 07:58:10.607404	2026-11-27 07:58:10.607404
69109527-c8ea-4048-b1b9-0a5b023c715a	DEP-1795766328783-978	11	2026-11-27	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795766328783-978	evt-DEP-1795766328783-978	POSTED	\N	{}	2026-11-27 07:58:59.512115	2026-11-27 07:58:59.512115
cc599712-decf-44aa-afe1-581c5e32842d	8e518981-bf72-47ac-ac81-676d517017af	12	2026-11-27	Automatic TRANSFER journal posting for transaction 8e518981-bf72-47ac-ac81-676d517017af	d38e7d85-e5eb-4bf2-b35a-272e1093666d	POSTED	\N	{}	2026-11-27 08:06:47.572787	2026-11-27 08:06:47.572787
319ec6d8-5d59-4a9a-8ca5-ce01a784846b	c2f85e7c-a555-4b11-a9a7-819aacff075a	13	2026-11-27	Automatic TRANSFER journal posting for transaction c2f85e7c-a555-4b11-a9a7-819aacff075a	2f1d7280-6a75-4689-be75-e100bfb0a3b1	POSTED	\N	{}	2026-11-27 08:12:18.869057	2026-11-27 08:12:18.869057
0e15e2f5-a119-4dd6-80d3-91f291b284ea	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	17	2026-11-28	Automatic TRANSFER journal posting for transaction 5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	46315396-6ec9-496a-8cb9-d220f187525b	POSTED	\N	{}	2026-11-28 01:55:08.406255	2026-11-28 01:55:08.406255
7cdcfe69-61bf-48ce-a55c-e83c08a64826	DEP-1795832346740-482	18	2026-11-28	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795832346740-482	evt-DEP-1795832346740-482	POSTED	\N	{}	2026-11-28 02:19:14.402717	2026-11-28 02:19:14.402717
8758e3a4-4976-4f58-8e93-1dc3adf237b4	9fee1168-31d5-38be-85da-5c84140edc24	19	2026-11-28	Automatic ACCOUNT_CLOSURE journal posting for transaction 9fee1168-31d5-38be-85da-5c84140edc24	c3be00b8-2e51-4a03-9868-86423913e4a3	POSTED	\N	{}	2026-11-28 02:43:41.61688	2026-11-28 02:43:41.61688
8bca8ad1-e5c3-49b9-b940-328470780d93	ead8c974-bf50-3bce-bcca-53cd81efc0f1	20	2026-11-28	Automatic ACCOUNT_CLOSURE journal posting for transaction ead8c974-bf50-3bce-bcca-53cd81efc0f1	5ef8ffba-6df3-43b4-8994-5857470d984f	POSTED	\N	{}	2026-11-28 02:43:45.62544	2026-11-28 02:43:45.62544
f552f4f7-99cd-49e9-b0bd-3f520e5ed9f3	c0000000-0000-0000-0000-000000007013	35	2026-11-28	Stress P2P #13	REF_P2P_STRESS_13	POSTED	\N	{}	2026-11-28 07:12:20.722719	2026-11-28 07:12:20.722719
7dd90179-16bd-4b20-80c8-570247a78868	c0000000-0000-0000-0000-000000007014	36	2026-11-28	Stress P2P #14	REF_P2P_STRESS_14	POSTED	\N	{}	2026-11-28 07:12:20.82327	2026-11-28 07:12:20.82327
57ca9888-e743-4043-b583-110314a68071	c0000000-0000-0000-0000-0000000000a1	21	2026-11-28	P2P Transfer 2M Alice -> Bob	REF_P2P_2M_001	POSTED	\N	{}	2026-11-28 07:12:19.353648	2026-11-28 07:12:19.353648
f877455f-25a6-4418-aeb7-4a487734755d	c0000000-0000-0000-0000-0000000000a2	22	2026-11-28	Reversal of P2P 2M	REF_P2P_REV_001	REVERSAL	57ca9888-e743-4043-b583-110314a68071	{}	2026-11-28 07:12:19.512938	2026-11-28 07:12:19.512938
8e5bc6fa-e162-4713-9d05-51846d121fb6	c0000000-0000-0000-0000-000000007001	23	2026-11-28	Stress P2P #1	REF_P2P_STRESS_1	POSTED	\N	{}	2026-11-28 07:12:19.673663	2026-11-28 07:12:19.673663
b359731f-2c54-4b17-9208-f72ff0e0fd98	c0000000-0000-0000-0000-000000007002	24	2026-11-28	Stress P2P #2	REF_P2P_STRESS_2	POSTED	\N	{}	2026-11-28 07:12:19.756715	2026-11-28 07:12:19.756715
f592728e-cfcc-40ed-9a3b-d7ef3116ccd5	c0000000-0000-0000-0000-000000007003	25	2026-11-28	Stress P2P #3	REF_P2P_STRESS_3	POSTED	\N	{}	2026-11-28 07:12:19.84047	2026-11-28 07:12:19.84047
60ca5bba-e6d3-4135-a119-f05cfa00ecc9	c0000000-0000-0000-0000-000000007004	26	2026-11-28	Stress P2P #4	REF_P2P_STRESS_4	POSTED	\N	{}	2026-11-28 07:12:19.918875	2026-11-28 07:12:19.918875
8419c5ef-31be-4b6e-a4e4-bec9e924abfc	c0000000-0000-0000-0000-000000007005	27	2026-11-28	Stress P2P #5	REF_P2P_STRESS_5	POSTED	\N	{}	2026-11-28 07:12:19.994326	2026-11-28 07:12:19.994326
84c92d03-121e-410a-939b-d07b2d3d1e9e	c0000000-0000-0000-0000-000000007006	28	2026-11-28	Stress P2P #6	REF_P2P_STRESS_6	POSTED	\N	{}	2026-11-28 07:12:20.094841	2026-11-28 07:12:20.094841
6c7b8163-e1d3-46ea-b3cb-0c0873c70108	c0000000-0000-0000-0000-000000007007	29	2026-11-28	Stress P2P #7	REF_P2P_STRESS_7	POSTED	\N	{}	2026-11-28 07:12:20.188181	2026-11-28 07:12:20.188181
fece82a1-b434-4ea7-983a-36244148c2be	c0000000-0000-0000-0000-000000007008	30	2026-11-28	Stress P2P #8	REF_P2P_STRESS_8	POSTED	\N	{}	2026-11-28 07:12:20.282109	2026-11-28 07:12:20.282109
80118549-b273-4f84-b1ef-398066306ef0	c0000000-0000-0000-0000-000000007009	31	2026-11-28	Stress P2P #9	REF_P2P_STRESS_9	POSTED	\N	{}	2026-11-28 07:12:20.372313	2026-11-28 07:12:20.372313
e7f672ad-7b7f-44d6-b897-82225568a306	c0000000-0000-0000-0000-000000007010	32	2026-11-28	Stress P2P #10	REF_P2P_STRESS_10	POSTED	\N	{}	2026-11-28 07:12:20.450815	2026-11-28 07:12:20.450815
69a86a3a-20e4-4344-834a-09c469f41a45	c0000000-0000-0000-0000-000000007011	33	2026-11-28	Stress P2P #11	REF_P2P_STRESS_11	POSTED	\N	{}	2026-11-28 07:12:20.538338	2026-11-28 07:12:20.538338
1363d035-b4a7-48a4-8e9e-7f8b70113cb4	c0000000-0000-0000-0000-000000007012	34	2026-11-28	Stress P2P #12	REF_P2P_STRESS_12	POSTED	\N	{}	2026-11-28 07:12:20.631287	2026-11-28 07:12:20.631287
2c3b359c-e049-45fb-9ba2-5a4106aed018	c0000000-0000-0000-0000-000000007015	37	2026-11-28	Stress P2P #15	REF_P2P_STRESS_15	POSTED	\N	{}	2026-11-28 07:12:20.910823	2026-11-28 07:12:20.910823
c775bf51-2f8d-4219-9fd0-cda66398eef5	c0000000-0000-0000-0000-000000007016	38	2026-11-28	Stress P2P #16	REF_P2P_STRESS_16	POSTED	\N	{}	2026-11-28 07:12:20.985311	2026-11-28 07:12:20.985311
4d9251b4-1329-4de1-9d23-2a7a4f1dd2f3	c0000000-0000-0000-0000-000000007017	39	2026-11-28	Stress P2P #17	REF_P2P_STRESS_17	POSTED	\N	{}	2026-11-28 07:12:21.082984	2026-11-28 07:12:21.082984
1142c36e-d11d-49d2-8ec4-b8b6618e1aab	c0000000-0000-0000-0000-000000007018	40	2026-11-28	Stress P2P #18	REF_P2P_STRESS_18	POSTED	\N	{}	2026-11-28 07:12:21.168257	2026-11-28 07:12:21.168257
55ba3a58-e673-4fbe-8705-38da804efae9	c0000000-0000-0000-0000-000000007019	41	2026-11-28	Stress P2P #19	REF_P2P_STRESS_19	POSTED	\N	{}	2026-11-28 07:12:21.265644	2026-11-28 07:12:21.265644
97e0382f-b449-4e6b-8d59-770fbefa6042	c0000000-0000-0000-0000-000000007020	42	2026-11-28	Stress P2P #20	REF_P2P_STRESS_20	POSTED	\N	{}	2026-11-28 07:12:21.353124	2026-11-28 07:12:21.353124
341d410f-5bf6-4c93-aac9-765697ebd17c	DEP-1795851038709-580	44	2026-11-28	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795851038709-580	evt-DEP-1795851038709-580	POSTED	\N	{}	2026-11-28 07:30:41.221615	2026-11-28 07:30:41.221615
5d662c6b-08f4-431f-bf27-4b4f7d85f015	DEP-1795851458182-122	45	2026-11-28	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795851458182-122	evt-DEP-1795851458182-122	POSTED	\N	{}	2026-11-28 07:38:02.815857	2026-11-28 07:38:02.815857
e6541784-7d7e-4200-9b4c-2f31e4924b4f	2a820ccd-db17-4f70-a163-48f78455d014	46	2026-11-28	Automatic TRANSFER journal posting for transaction 2a820ccd-db17-4f70-a163-48f78455d014	94dea123-0440-420b-a9f0-eb3a7c779e01	POSTED	\N	{}	2026-11-28 08:00:09.609219	2026-11-28 08:00:09.609219
ab16c231-abe3-431c-a2a1-3d7b6d57f549	cae81c18-7daa-4ca9-93f9-be8138f79967	258	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction cae81c18-7daa-4ca9-93f9-be8138f79967	8b1d6911-99e3-465c-94c3-bdba508e20e2	POSTED	\N	{}	2026-12-04 05:30:57.245191	2026-12-04 05:30:57.245191
de7c8f79-abdf-4131-b134-2ecdd9dde539	DEP-1795869459297-568	48	2026-11-28	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795869459297-568	evt-DEP-1795869459297-568	POSTED	\N	{}	2026-11-28 12:37:43.173847	2026-11-28 12:37:43.173847
b000cd8d-b80f-4ac5-908b-6c9ab1aaf40c	DEP-1795869479208-639	49	2026-11-28	Automatic CASH_DEPOSIT journal posting for transaction DEP-1795869479208-639	evt-DEP-1795869479208-639	POSTED	\N	{}	2026-11-28 12:37:59.272133	2026-11-28 12:37:59.272133
a1d9da7c-8627-46c2-b816-a4ee633e711a	6dfe1400-1e91-4179-863b-04838f16b226	50	2026-11-28	Automatic DEPOSIT journal posting for transaction 6dfe1400-1e91-4179-863b-04838f16b226	5595a337-19fa-4e55-93c2-dedad6bd22fe	POSTED	\N	{}	2026-11-28 13:01:56.735401	2026-11-28 13:01:56.735401
71081548-d39b-4c15-829e-02d9181a12e2	ca4f52df-64e9-4a9a-a77d-501538ba975d	259	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction ca4f52df-64e9-4a9a-a77d-501538ba975d	b13c796b-77af-489b-aec3-88bc4b03a582	POSTED	\N	{}	2026-12-04 05:30:58.872325	2026-12-04 05:30:58.872325
b557ec4e-3347-480f-b7b8-8f536e2fb30c	83929610-bfd0-4d80-9185-eac3f140a52d	52	2026-11-28	Automatic DEPOSIT journal posting for transaction 83929610-bfd0-4d80-9185-eac3f140a52d	35ae5ab3-4243-4b60-b61f-f9c01fcfd408	POSTED	\N	{}	2026-11-28 13:16:28.833807	2026-11-28 13:16:28.833807
7dbc2102-a6c0-4fd2-8618-9729eae3c751	e4f21875-6aed-4377-bea4-5bf7f542e0f6	261	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction e4f21875-6aed-4377-bea4-5bf7f542e0f6	e11f36ea-f4fe-4021-999c-908e209122d9	POSTED	\N	{}	2026-12-04 05:30:59.500914	2026-12-04 05:30:59.500914
5298c453-68b7-4e1a-b713-46e531b7f734	fb6b04eb-595f-4f2f-8079-db7ab7198e42	54	2026-11-28	Automatic DEPOSIT journal posting for transaction fb6b04eb-595f-4f2f-8079-db7ab7198e42	9ed04a9b-6349-4580-9049-620502b97fd9	POSTED	\N	{}	2026-11-28 13:18:24.453966	2026-11-28 13:18:24.453966
070837f6-e7d4-455d-afc2-11a90b498eea	f8e39125-44ff-4d39-90d8-4f724ced4a87	263	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction f8e39125-44ff-4d39-90d8-4f724ced4a87	c5e88173-208d-454a-9310-89393742aae2	POSTED	\N	{}	2026-12-04 05:31:05.697536	2026-12-04 05:31:05.697536
9f621a08-2c6f-4934-ba6f-e9fae6542016	7a07d380-a27f-4613-bafa-ca1869715fd5	56	2026-11-28	Automatic TRANSFER journal posting for transaction 7a07d380-a27f-4613-bafa-ca1869715fd5	e5ebc07d-b75d-4fb8-806b-44bae7a64f93	POSTED	\N	{}	2026-11-28 18:24:40.132152	2026-11-28 18:24:40.132152
591dd12f-f593-4d36-bfc3-4ecf47281e81	41867422-c4cd-43e9-a55e-2a4bc0844da0	57	2026-11-28	Automatic TRANSFER journal posting for transaction 41867422-c4cd-43e9-a55e-2a4bc0844da0	dc89f172-785a-41b0-abb1-a3f097692f99	POSTED	\N	{}	2026-11-28 19:08:53.331496	2026-11-28 19:08:53.331496
664c39b2-ecf9-4210-a94e-b1e83fa82052	25e9f842-6a95-477f-a881-ba9aef00e2da	265	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 25e9f842-6a95-477f-a881-ba9aef00e2da	feead011-2c9f-42c0-8a08-f02bf0cca506	POSTED	\N	{}	2026-12-04 05:31:47.820613	2026-12-04 05:31:47.820613
583649fa-0ec7-4c37-bf21-18f873b0ecac	ab2a0f74-bf9d-4593-ba52-526d821a7661	59	2026-11-30	Automatic DEPOSIT journal posting for transaction ab2a0f74-bf9d-4593-ba52-526d821a7661	8b92e091-c21c-4f53-81dc-55e4c45eb279	POSTED	\N	{}	2026-11-30 00:28:48.151716	2026-11-30 00:28:48.151716
70bdbdad-08ee-4913-be42-1e59cf1d98af	c01d7925-c1a0-43b0-baea-93be062d6c88	266	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction c01d7925-c1a0-43b0-baea-93be062d6c88	074abe60-2eaa-4d5b-a062-c041a98d8e4b	POSTED	\N	{}	2026-12-04 05:31:50.374255	2026-12-04 05:31:50.374255
5a1d1648-016a-4391-8710-9abafd89e1c5	e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	61	2026-11-30	Automatic DEPOSIT journal posting for transaction e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	d4697d6a-39ec-485b-aef2-85ea542500f2	POSTED	\N	{}	2026-11-30 00:31:15.502205	2026-11-30 00:31:15.502205
05a528e1-86a8-403d-a0b8-bc991f4b7bd2	c0000000-0000-0000-0000-000000000001	316	2026-12-04	Reversal of P2P Transfer 500,000 VND Alice->Bob	REF_TX_500K_001_REV	REVERSAL	db6f5c63-7231-4200-86d2-cb65ec63386e	{}	2026-12-04 06:16:08.485854	2026-12-04 06:16:08.485854
d9e32283-61e1-4d84-909a-5a1b7ff885dc	b524b550-e236-45b9-91cd-458769055c1b	63	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction b524b550-e236-45b9-91cd-458769055c1b	bb9e342f-85b9-4d01-9fc2-aa27c72ff6ea	POSTED	\N	{}	2026-11-30 00:49:03.579465	2026-11-30 00:49:03.579465
b17a5db3-39f5-402c-972c-1a79081a4f4d	de6fab96-62dc-4b49-bc91-bf1bd3c936be	64	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction de6fab96-62dc-4b49-bc91-bf1bd3c936be	b8f5b8ba-0441-4258-ac7e-4fcf34fb9587	POSTED	\N	{}	2026-11-30 00:49:04.32665	2026-11-30 00:49:04.32665
2bee8d09-611f-499c-bc2b-d0dddd6cc0d0	35ff30e8-2035-4340-8749-f5b636b961c5	66	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 35ff30e8-2035-4340-8749-f5b636b961c5	053eb046-1c20-46ba-8dfb-9d48adedb529	POSTED	\N	{}	2026-11-30 00:49:04.392473	2026-11-30 00:49:04.392473
0883f88e-1211-4d83-85db-4b2bbfd0c6b5	781fd18b-9e20-4c00-9063-c7fe785e7b56	68	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction 781fd18b-9e20-4c00-9063-c7fe785e7b56	da3afac8-5611-44b1-8a63-38b553e082a2	POSTED	\N	{}	2026-11-30 00:54:05.313261	2026-11-30 00:54:05.313261
09ca3a86-19ee-46bc-b41e-970e00a9c365	1bb3d973-ff36-4001-a0ff-f74fd574f870	70	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction 1bb3d973-ff36-4001-a0ff-f74fd574f870	54fe9134-71d3-4896-9b26-8e54343fe04c	POSTED	\N	{}	2026-11-30 00:54:05.34477	2026-11-30 00:54:05.34477
50bdad88-e41b-4a09-9544-cff4dbf01cd8	2a0a9872-2f3b-4f0d-995e-cede2c352649	72	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 2a0a9872-2f3b-4f0d-995e-cede2c352649	7f700bbe-c11a-4979-a283-7be57edf82d2	POSTED	\N	{}	2026-11-30 00:54:05.84904	2026-11-30 00:54:05.84904
ba712bb1-4156-47b8-b63a-f09dec27c59b	7a03a871-57f5-4e08-ac98-666832f77d76	73	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction 7a03a871-57f5-4e08-ac98-666832f77d76	d8abdb7f-993c-4afb-acae-ec9fafaa4fae	POSTED	\N	{}	2026-11-30 01:18:42.970409	2026-11-30 01:18:42.970409
7e0a22c0-7516-4495-b302-73a8177409a4	fac56e62-f51b-4a9a-be64-ce3038922f82	74	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction fac56e62-f51b-4a9a-be64-ce3038922f82	017f204e-d2b9-4ee7-ab7b-77a0d0d5c01d	POSTED	\N	{}	2026-11-30 01:18:44.260014	2026-11-30 01:18:44.260014
bcce56a7-d4f4-4b02-a530-659e13ed8b62	797367d4-8d42-462a-8916-9c6ea1c0b0b0	76	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 797367d4-8d42-462a-8916-9c6ea1c0b0b0	b9362e82-f4c5-471e-9cb0-d1784522658a	POSTED	\N	{}	2026-11-30 01:18:44.331353	2026-11-30 01:18:44.331353
2ae57f1b-36c5-49ad-abb1-51fac849dd9a	d9b31347-577f-4b6e-837b-889ce1287fcb	78	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction d9b31347-577f-4b6e-837b-889ce1287fcb	465ed732-e1de-48e0-8ed8-68ba9deabc8e	POSTED	\N	{}	2026-11-30 01:19:23.754273	2026-11-30 01:19:23.754273
a8b7f181-2c08-4df4-ba3f-7352ccb9b066	4b61e16b-36ec-4547-93c5-005d0c4018e2	80	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction 4b61e16b-36ec-4547-93c5-005d0c4018e2	42447bb5-611f-4482-8cde-a74ddb4b84f3	POSTED	\N	{}	2026-11-30 01:19:23.832822	2026-11-30 01:19:23.832822
0e428b69-fe63-4582-ab17-41ef9e08b163	3243322a-64a3-4fdb-994a-b1acf23240f7	82	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 3243322a-64a3-4fdb-994a-b1acf23240f7	19ebdbef-039f-4b03-8a9a-5d533f329a06	POSTED	\N	{}	2026-11-30 01:19:24.265395	2026-11-30 01:19:24.265395
60f2da17-5b7d-4e61-ae8c-c703398225b0	ed0a926c-1fae-469d-8c62-a0af11c4c70f	268	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction ed0a926c-1fae-469d-8c62-a0af11c4c70f	a46909d7-adc4-46c5-a0fd-e9f4fdb0b724	POSTED	\N	{}	2026-12-04 05:32:36.725628	2026-12-04 05:32:36.725628
42c7413c-5804-4beb-bd17-201fa6bf3030	0299746d-5431-4a09-bbac-891e1935a4dd	273	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 0299746d-5431-4a09-bbac-891e1935a4dd	361bbf13-1b24-4aaa-81fc-1b437709e641	POSTED	\N	{}	2026-12-04 05:32:37.307147	2026-12-04 05:32:37.307147
2ff66528-2702-4cc4-b72c-8da53c8d0ff8	41aab04e-8bb8-4502-ac47-fc41c602c6b4	83	2026-11-30	Automatic TRANSFER journal posting for transaction 41aab04e-8bb8-4502-ac47-fc41c602c6b4	2c4cfac4-9b6e-43d8-b430-8fb111c52d80	POSTED	\N	{}	2026-11-30 03:00:41.386697	2026-11-30 03:00:41.386697
94451986-aa0c-41a6-9796-1a57be9b01cd	a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	85	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	73264eaf-0ce4-4ad4-bb62-bb8d37e4bb0f	POSTED	\N	{}	2026-11-30 06:03:02.129235	2026-11-30 06:03:02.129235
bf0a1f14-4321-4fb9-b67d-775ba8591a37	730962be-c6e4-4a6b-b334-7398ffedfc7e	86	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction 730962be-c6e4-4a6b-b334-7398ffedfc7e	97f8f95e-6201-4633-9f25-314936e3381d	POSTED	\N	{}	2026-11-30 06:03:02.861546	2026-11-30 06:03:02.861546
934556c3-82aa-4083-9759-5defffbc3cd6	bd6fe262-f6c9-412d-878e-902815944bb9	282	2026-12-04	Automatic TRANSFER journal posting for transaction bd6fe262-f6c9-412d-878e-902815944bb9	4cfe88a6-98cf-41a7-99fc-f3eca34dd476	POSTED	\N	{}	2026-12-04 05:33:00.642372	2026-12-04 05:33:00.642372
9e9cefbf-b998-4e3f-b8f5-9d03e0aaaea3	8ec44a7d-46ea-4064-a720-66e34af79fee	88	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 8ec44a7d-46ea-4064-a720-66e34af79fee	cde1be15-a41d-4525-940b-4239578b2b5f	POSTED	\N	{}	2026-11-30 06:03:02.937565	2026-11-30 06:03:02.937565
5fd16919-9d3d-497e-8d6b-c738a52b2209	fcadd744-4327-408a-94a7-9f546c2d3f67	89	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction fcadd744-4327-408a-94a7-9f546c2d3f67	0a7d7a21-f888-49b1-859c-13f8a151dcf0	POSTED	\N	{}	2026-11-30 06:03:38.641294	2026-11-30 06:03:38.641294
a56c5340-ac18-4de7-a627-c0c9dd617f28	e269d563-8782-4bf0-a4b4-ec9400f0b60a	90	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction e269d563-8782-4bf0-a4b4-ec9400f0b60a	9b714fe6-3d52-4fd4-82ef-a1dd7e25ff3a	POSTED	\N	{}	2026-11-30 06:03:39.226775	2026-11-30 06:03:39.226775
00cf01df-e502-45b4-bd05-147f676468df	e3b5d012-4661-4e60-9eb8-4fdda6622ad6	91	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction e3b5d012-4661-4e60-9eb8-4fdda6622ad6	14395614-6523-4fdb-8124-b18dd792660b	POSTED	\N	{}	2026-11-30 06:03:41.288009	2026-11-30 06:03:41.288009
56136692-95f4-46b6-8c1e-c5763f69b872	0b82359a-4be0-45cf-9a2e-a14f75173f99	284	2026-12-04	Automatic TRANSFER journal posting for transaction 0b82359a-4be0-45cf-9a2e-a14f75173f99	73b74f4c-ff25-4e2a-b924-0754f8f55ce7	POSTED	\N	{}	2026-12-04 05:33:19.382474	2026-12-04 05:33:19.382474
fa719ff2-b659-4c7a-80c1-7e0336a7ae5a	4b58e154-3e44-4277-bc2c-8efed89cc7b3	93	2026-11-30	Automatic TRANSFER journal posting for transaction 4b58e154-3e44-4277-bc2c-8efed89cc7b3	e170b051-64e5-4b87-ad5c-a706dc7a6669	POSTED	\N	{}	2026-11-30 06:17:49.817632	2026-11-30 06:17:49.817632
52759b53-b62b-4d7c-b449-7787c5760a27	c87061a0-d547-441d-8dcc-6085fcd79a6e	94	2026-11-30	Automatic LOAN_DISBURSEMENT journal posting for transaction c87061a0-d547-441d-8dcc-6085fcd79a6e	2d925dfe-e06f-4d25-9772-44edfe4fedd0	POSTED	\N	{}	2026-11-30 06:20:23.340131	2026-11-30 06:20:23.340131
e04a7ff3-f74b-4d17-965a-66c6d02e3569	45adc9c1-7c2c-4395-a8ad-774cb6875169	286	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 45adc9c1-7c2c-4395-a8ad-774cb6875169	507965c6-7ae8-4dd4-8c4b-993012a35a21	POSTED	\N	{}	2026-12-04 05:34:07.06126	2026-12-04 05:34:07.06126
c8e0b3db-167c-4bd8-9eda-632c2f810dd6	589bb671-5000-4b32-b0b2-14d7fae5a773	96	2026-11-30	Automatic LOAN_REPAYMENT journal posting for transaction 589bb671-5000-4b32-b0b2-14d7fae5a773	fbf90545-4eaa-44fe-8e4d-e6f65206306b	POSTED	\N	{}	2026-11-30 06:20:23.859556	2026-11-30 06:20:23.859556
4440ff48-8ab6-4d22-a5f6-66875a27b808	7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	288	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction 7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	d63220e6-fa34-4d2e-a105-0905d2495d27	POSTED	\N	{}	2026-12-04 05:34:07.781616	2026-12-04 05:34:07.781616
c3477f1c-81bb-4c84-a30a-457d2b4b0ee6	6394f281-c6bc-4c12-8665-b1d1b2480bdd	98	2026-11-30	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 6394f281-c6bc-4c12-8665-b1d1b2480bdd	949604c5-690f-4b7f-a844-92494fb64ba2	POSTED	\N	{}	2026-11-30 06:20:24.378082	2026-11-30 06:20:24.378082
93ae58f1-45bf-42eb-838b-632b5693d703	b1f66ac8-fede-4bb9-8803-998d463660be	290	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction b1f66ac8-fede-4bb9-8803-998d463660be	b1b6c097-1b87-4938-b61e-367f2ba14fe7	POSTED	\N	{}	2026-12-04 05:34:08.292536	2026-12-04 05:34:08.292536
1855bdd0-7176-458b-9a5e-01f942b145a4	DEP-1796020841929-595	100	2026-11-30	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796020841929-595	evt-DEP-1796020841929-595	POSTED	\N	{}	2026-11-30 06:40:43.818721	2026-11-30 06:40:43.818721
847366cb-4e00-4e7b-99ed-b830f86d0667	DEP-1796020843988-421	101	2026-11-30	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796020843988-421	evt-DEP-1796020843988-421	POSTED	\N	{}	2026-11-30 06:40:44.299992	2026-11-30 06:40:44.299992
daaff067-c0e3-41e1-bf37-e6b30f6d1e6f	2a5208f8-580d-4051-b462-bf1d8fc202b3	102	2026-11-30	Automatic TRANSFER journal posting for transaction 2a5208f8-580d-4051-b462-bf1d8fc202b3	a6f88917-5b86-4a0b-ba3c-afec47e69d49	POSTED	\N	{}	2026-11-30 06:40:46.581303	2026-11-30 06:40:46.581303
08490856-1104-4c2b-a551-7fb6ad1ad8ce	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	293	2026-12-04	Automatic TRANSFER journal posting for transaction 882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	b5348efa-faf4-4c99-ae75-4bd11bf51127	POSTED	\N	{}	2026-12-04 05:34:18.473067	2026-12-04 05:34:18.473067
9c2860a9-8eb4-4db2-9050-516eb19e2e5e	DEP-1796020948079-244	104	2026-11-30	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796020948079-244	evt-DEP-1796020948079-244	POSTED	\N	{}	2026-11-30 06:42:28.135962	2026-11-30 06:42:28.135962
5ea08b58-a79b-467f-ba05-38c369d1c3ba	a2c3fe7d-52dd-4387-8c85-ba0490df1e89	105	2026-11-30	Automatic DEPOSIT journal posting for transaction a2c3fe7d-52dd-4387-8c85-ba0490df1e89	a5409678-6797-4e5e-8c62-bf59527c1930	POSTED	\N	{}	2026-11-30 06:53:35.253043	2026-11-30 06:53:35.253043
0d431a6c-32ee-4730-bab0-45d2230ebdd9	62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	296	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	10d1c3ca-72ae-4abb-9ffd-b10df191ea1f	POSTED	\N	{}	2026-12-04 05:34:48.596683	2026-12-04 05:34:48.596683
855be75f-b2da-4d5c-a9b1-9710c1e48055	61127dd4-3080-4d89-9633-86b8ead85247	107	2026-11-30	Automatic TRANSFER journal posting for transaction 61127dd4-3080-4d89-9633-86b8ead85247	9cd0e273-83c3-4444-8057-be7a4ee983c7	POSTED	\N	{}	2026-11-30 07:00:12.091603	2026-11-30 07:00:12.091603
9d6422c2-8724-47a5-8441-0320cb9bf3a9	9e26c949-a8c0-4a35-a073-d497bb0cc412	298	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 9e26c949-a8c0-4a35-a073-d497bb0cc412	38e4c865-8141-47d6-bbe1-8e2f6d1e1220	POSTED	\N	{}	2026-12-04 05:34:51.126458	2026-12-04 05:34:51.126458
36ab8994-6bf4-4e7a-9ad8-be0ce9a1b8f4	DEP-1796022412961-343	109	2026-11-30	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796022412961-343	evt-DEP-1796022412961-343	POSTED	\N	{}	2026-11-30 07:06:58.949206	2026-11-30 07:06:58.949206
52fd63a2-65ee-47eb-a952-e5b0cb5b7e09	64945a90-ee59-45a5-a059-41177ccdf0ae	111	2026-12-01	Automatic TRANSFER journal posting for transaction 64945a90-ee59-45a5-a059-41177ccdf0ae	9fd02089-a070-49ad-9da8-5065a385703c	POSTED	\N	{}	2026-12-01 17:34:10.466708	2026-12-01 17:34:10.466708
18e2f41f-c2f5-4fcd-b4d5-5a2416e43046	3d198caf-9e9a-4d73-90d9-ee20ffb293bc	299	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 3d198caf-9e9a-4d73-90d9-ee20ffb293bc	439a324a-1e82-4dc1-94c6-04cc087199f6	POSTED	\N	{}	2026-12-04 05:34:51.644004	2026-12-04 05:34:51.644004
f0bb25f5-ef7a-4918-bef8-c49c98e31791	DEP-1796148559602-737	112	2026-12-01	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796148559602-737	evt-DEP-1796148559602-737	POSTED	\N	{}	2026-12-01 18:09:19.899274	2026-12-01 18:09:19.899274
c55326b9-8219-4b99-bb19-d38baa29c1d2	DEP-1796148560040-458	113	2026-12-01	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796148560040-458	evt-DEP-1796148560040-458	POSTED	\N	{}	2026-12-01 18:09:20.228909	2026-12-01 18:09:20.228909
4f4e3ca3-6368-408f-9cb6-f51d11e1e1e3	e0bfef43-20c4-4e3b-8edf-929738f07111	114	2026-12-01	Automatic TRANSFER journal posting for transaction e0bfef43-20c4-4e3b-8edf-929738f07111	57f2fbcd-c727-4ead-9df6-3303662fe27d	POSTED	\N	{}	2026-12-01 18:09:21.780598	2026-12-01 18:09:21.780598
d62c7f8c-38ab-47f9-b61f-9acd6903ff94	193c0982-00ea-400d-904e-7d22c110f61f	269	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 193c0982-00ea-400d-904e-7d22c110f61f	a67628f8-3692-4408-8dfc-4d1a906058d2	POSTED	\N	{}	2026-12-04 05:32:36.829992	2026-12-04 05:32:36.829992
e006c8af-f19c-4980-98f2-cc3ead1a944f	d0ad7f04-27e2-4961-9a7a-d13a89438481	116	2026-12-01	Automatic LOAN_DISBURSEMENT journal posting for transaction d0ad7f04-27e2-4961-9a7a-d13a89438481	3f56c13f-d46d-4bf2-bc56-2592c1e03efd	POSTED	\N	{}	2026-12-01 18:16:25.71233	2026-12-01 18:16:25.71233
72b8e368-a200-401d-ab75-13af901be8cc	2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	117	2026-12-01	Automatic LOAN_REPAYMENT journal posting for transaction 2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	60f81ab7-3f2e-4b2d-b27b-c9cd2e367134	POSTED	\N	{}	2026-12-01 18:16:26.222254	2026-12-01 18:16:26.222254
8818602b-ac6e-4d9e-bcbf-70587ae8a5a0	177d6176-a985-483b-bc94-46b5497ed7c1	118	2026-12-01	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 177d6176-a985-483b-bc94-46b5497ed7c1	407ab7ea-1616-4533-8a3e-e3b20ce4778d	POSTED	\N	{}	2026-12-01 18:16:26.760832	2026-12-01 18:16:26.760832
bb3631e0-af76-46e6-8532-20b664ab18b7	6f80c2b3-690a-4e0b-bc82-59feabab7197	120	2026-12-01	Automatic LOAN_DISBURSEMENT journal posting for transaction 6f80c2b3-690a-4e0b-bc82-59feabab7197	74ee39e6-647f-466b-8e7f-df339761e548	POSTED	\N	{}	2026-12-01 18:18:41.090332	2026-12-01 18:18:41.090332
7f26d718-dcd0-4b7c-9490-fdfd473e8e2e	8343f9eb-03fb-4461-ac48-fabf094e82f4	122	2026-12-01	Automatic LOAN_DISBURSEMENT journal posting for transaction 8343f9eb-03fb-4461-ac48-fabf094e82f4	4416f089-6031-4824-8ef4-fd7a25f4bcae	POSTED	\N	{}	2026-12-01 18:19:01.670661	2026-12-01 18:19:01.670661
3cd788ae-b1aa-4262-adf2-463b8dcde7e6	8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	307	2026-12-04	Automatic VAS_TELCO journal posting for transaction 8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	11e263d7-3da4-4b7d-9dc9-0fd1e5f8850a	POSTED	\N	{}	2026-12-04 05:35:01.864577	2026-12-04 05:35:01.864577
0494711d-d74b-4586-8873-858fcbc72e39	b7566003-59e9-4d96-a669-838e4651e329	124	2026-12-01	Automatic LOAN_REPAYMENT journal posting for transaction b7566003-59e9-4d96-a669-838e4651e329	f98a958e-b54b-417e-a94d-557f168d13c0	POSTED	\N	{}	2026-12-01 18:19:01.725361	2026-12-01 18:19:01.725361
42a1f093-3867-4e70-8770-4550f486cbb9	22cf183a-cdf3-4306-b7b2-941eecc457d0	125	2026-12-01	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction 22cf183a-cdf3-4306-b7b2-941eecc457d0	f8507a38-955f-42c9-ad9c-14a1f4f6b620	POSTED	\N	{}	2026-12-01 18:19:02.245059	2026-12-01 18:19:02.245059
8c759a96-2a9d-444e-b061-b7dbeb5801ed	ace29003-b06c-44ed-aef8-a9e9b1fae741	318	2026-12-04	Automatic LOAN_DISBURSEMENT journal posting for transaction ace29003-b06c-44ed-aef8-a9e9b1fae741	2647abe6-912c-4532-8c19-1d108e53481f	POSTED	\N	{}	2026-12-04 06:16:26.166073	2026-12-04 06:16:26.166073
e4a10634-d9c8-45a2-a043-91d0641f536a	DEP-1796149549480-169	127	2026-12-01	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796149549480-169	evt-DEP-1796149549480-169	POSTED	\N	{}	2026-12-01 18:25:49.532097	2026-12-01 18:25:49.532097
f11fc8f9-568d-4bf3-8100-7d6987533db0	DEP-1796149549587-893	128	2026-12-01	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796149549587-893	evt-DEP-1796149549587-893	POSTED	\N	{}	2026-12-01 18:25:49.737241	2026-12-01 18:25:49.737241
fdda6ffc-af5b-4abf-9d1d-42f71a977be7	b6be0ad6-3eff-4978-9e82-731cd38f6351	129	2026-12-01	Automatic TRANSFER journal posting for transaction b6be0ad6-3eff-4978-9e82-731cd38f6351	ed192705-3310-4d52-a41f-c421d16fdf1a	POSTED	\N	{}	2026-12-01 18:25:50.572566	2026-12-01 18:25:50.572566
064dc2c3-623e-43b3-821f-b9a0bd6a3b1d	DEP-1796149937806-805	130	2026-12-01	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796149937806-805	evt-DEP-1796149937806-805	POSTED	\N	{}	2026-12-01 18:32:17.861497	2026-12-01 18:32:17.861497
7386b563-0c39-4c62-8979-bd3a0d8c54e6	DEP-1796149937954-997	131	2026-12-01	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796149937954-997	evt-DEP-1796149937954-997	POSTED	\N	{}	2026-12-01 18:32:18.112276	2026-12-01 18:32:18.112276
956e20b0-af07-400c-914f-d205acf3d7c4	8d1a0209-473f-45e2-ab7f-7c1273aa1829	132	2026-12-01	Automatic TRANSFER journal posting for transaction 8d1a0209-473f-45e2-ab7f-7c1273aa1829	b9910946-77ae-46c1-b9c5-2c017ce3ab8e	POSTED	\N	{}	2026-12-01 18:32:19.387607	2026-12-01 18:32:19.387607
294682fb-aba8-4a37-acc9-941fb48bbf92	b688ac4c-9fe6-47e5-9062-223308b3bb88	133	2026-12-02	Automatic TRANSFER journal posting for transaction b688ac4c-9fe6-47e5-9062-223308b3bb88	5cd201cc-473a-44e8-a5ff-515c7be22cdb	POSTED	\N	{}	2026-12-02 16:54:39.778154	2026-12-02 16:54:39.778154
729c6907-e9c5-4dfb-997f-ccacfa6a5e93	b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	321	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	860c4be4-76d7-4626-82ab-2ce2023e41fa	POSTED	\N	{}	2026-12-04 06:16:26.487025	2026-12-04 06:16:26.487025
50617726-c9cc-456d-899c-21f17e27c24f	916843b0-c38e-4947-a078-0e86d524e474	322	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 916843b0-c38e-4947-a078-0e86d524e474	d2622579-df1b-4400-878e-c7551c8caf30	POSTED	\N	{}	2026-12-04 06:16:26.527997	2026-12-04 06:16:26.527997
f0d7c463-87ff-4ff1-b447-2703ba563fd7	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	136	2026-12-03	Automatic TRANSFER journal posting for transaction b8662d84-7e6c-411e-8ea1-a8e2d29678aa	36ec0a69-35f4-4a67-9153-80d95b3e3898	POSTED	\N	{}	2026-12-03 11:57:17.673641	2026-12-03 11:57:17.673641
c8aa9769-5903-4538-ad37-c941effab7d6	1943e5f7-19c5-4504-956f-ccb89deb4f40	137	2026-12-03	Automatic DEPOSIT journal posting for transaction 1943e5f7-19c5-4504-956f-ccb89deb4f40	344f4ea4-c2a2-47de-bca8-1ccbb8617511	POSTED	\N	{}	2026-12-03 12:46:28.731764	2026-12-03 12:46:28.731764
628675ce-b1b7-4022-83c6-cc23652115b3	49a69183-a0a8-4c96-ab63-a29ee9d24264	323	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 49a69183-a0a8-4c96-ab63-a29ee9d24264	e08e4e81-9fe1-43be-8387-c36919a4af23	POSTED	\N	{}	2026-12-04 06:16:26.571497	2026-12-04 06:16:26.571497
3005b529-4d97-4223-a9bc-fdf629455158	1ab619f8-53aa-41d9-8589-9a752ecf9f03	139	2026-12-03	Automatic TRANSFER journal posting for transaction 1ab619f8-53aa-41d9-8589-9a752ecf9f03	5914d87c-ac36-455c-b152-1644a3f1ec4a	POSTED	\N	{}	2026-12-03 14:56:13.209246	2026-12-03 14:56:13.209246
e9174e2d-65af-4244-b906-d21ae41cfdd5	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	140	2026-12-03	Automatic TRANSFER journal posting for transaction 6a2b9b19-65f2-4131-baa2-b34d4aa88a55	2ac6bbbb-04da-4532-a229-1a6b6f5046ad	POSTED	\N	{}	2026-12-03 15:03:04.647191	2026-12-03 15:03:04.647191
8eab6756-3840-464c-80d8-b182c49223c9	5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	324	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	3f06e98e-acc0-402f-88e7-d2840b74f9d0	POSTED	\N	{}	2026-12-04 06:16:26.617367	2026-12-04 06:16:26.617367
25e2e331-04cd-4613-a2be-90d3e1d82d26	25e05e71-f807-4970-ba5d-76d8bee9df19	142	2026-12-03	Automatic TRANSFER journal posting for transaction 25e05e71-f807-4970-ba5d-76d8bee9df19	be66c2d4-26f6-4333-ab27-f45f3f2894d6	POSTED	\N	{}	2026-12-03 17:22:46.130678	2026-12-03 17:22:46.130678
679884ad-7a37-4e16-a546-04ed38fd7f69	e796ca0f-338f-4f4d-9134-a1f10185297c	271	2026-12-04	Automatic VAS_TELCO journal posting for transaction e796ca0f-338f-4f4d-9134-a1f10185297c	8677ab42-e95e-45dc-8fd7-44462d5a3b46	POSTED	\N	{}	2026-12-04 05:32:36.80921	2026-12-04 05:32:36.80921
e6de3419-e32a-4918-9cff-4507fdc21591	3cd18a20-d73b-4a98-b6f9-af72a1041a5e	277	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 3cd18a20-d73b-4a98-b6f9-af72a1041a5e	2ef88a32-5e20-4c01-a7d6-b22c7223b0c8	POSTED	\N	{}	2026-12-04 05:32:37.54644	2026-12-04 05:32:37.54644
5beafb1c-bf0c-4d25-b4a4-c3699fc52dbf	b8bf6bc7-397b-43ee-ba43-0076d20ca873	279	2026-12-04	Automatic VAS_REFUND journal posting for transaction b8bf6bc7-397b-43ee-ba43-0076d20ca873	7e93122e-5d0d-4078-a6c7-aa91436961a0	POSTED	\N	{}	2026-12-04 05:32:37.782862	2026-12-04 05:32:37.782862
047330d0-b41f-4f64-b7d5-aa5a0f00ce9a	ef8f2f76-f64e-491a-a8ba-06369f192926	319	2026-12-04	Automatic LOAN_EARLY_SETTLEMENT journal posting for transaction ef8f2f76-f64e-491a-a8ba-06369f192926	5a6dd0c6-a3a8-4b3e-bda5-2725e113a8bf	POSTED	\N	{}	2026-12-04 06:16:26.300839	2026-12-04 06:16:26.300839
9fd4e3ef-1a2e-476c-95d2-a0ae83ed0c2c	e5eb586e-ceb5-4727-9e87-918627b5d6f1	320	2026-12-04	Automatic LOAN_REPAYMENT journal posting for transaction e5eb586e-ceb5-4727-9e87-918627b5d6f1	6cdb35a4-54cd-4107-9d27-03defa5cb050	POSTED	\N	{}	2026-12-04 06:16:26.429825	2026-12-04 06:16:26.429825
a567046a-b65e-4a7a-9e28-6987bd422cec	8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	327	2026-12-04	Automatic VAS_REFUND journal posting for transaction 8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	3ef8d622-a6cd-44a6-a758-9f6721c0e681	POSTED	\N	{}	2026-12-04 06:16:27.286738	2026-12-04 06:16:27.286738
b1568d0f-89d3-4572-8929-4cdcf1ab3644	4d7241d6-52ad-4c46-b6b1-facae89f8ad7	329	2026-12-04	Automatic VAS_TELCO journal posting for transaction 4d7241d6-52ad-4c46-b6b1-facae89f8ad7	5c5edac2-e341-46d0-8e7b-d74e94b16539	POSTED	\N	{}	2026-12-04 06:16:27.826969	2026-12-04 06:16:27.826969
e7bc3801-578d-4e01-9113-2cfb8ae83ce9	795e015a-a7c5-44da-9903-6eda32d4e330	330	2026-12-04	Automatic VAS_TELCO journal posting for transaction 795e015a-a7c5-44da-9903-6eda32d4e330	fb3df3c5-7b71-4295-8ea4-1a55bf7d22c5	POSTED	\N	{}	2026-12-04 06:16:27.900539	2026-12-04 06:16:27.900539
197e867f-343a-4843-9cf7-f0d0bf0e37a7	73a176f2-77ef-4fe2-8aaa-d92eb0482277	332	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 73a176f2-77ef-4fe2-8aaa-d92eb0482277	99734ce5-0c6a-4013-8bc0-03433a2c7c8a	POSTED	\N	{}	2026-12-04 06:16:29.333381	2026-12-04 06:16:29.333381
ab750e3b-c865-431c-b2a7-200e5840b0cf	a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	333	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	e2d4ecef-1e60-415e-8eef-e7d3a6ed1058	POSTED	\N	{}	2026-12-04 06:16:30.348418	2026-12-04 06:16:30.348418
508d9bef-bd59-437c-a935-2e3a3eac93c5	df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	334	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	83cc7e41-5180-43c2-af47-d07a76f96cfa	POSTED	\N	{}	2026-12-04 06:16:30.855771	2026-12-04 06:16:30.855771
7c4ba569-ed69-4546-82f0-aee2a2eae0fe	9dfed05f-2a6d-4ca5-934f-b7050d77536c	144	2026-12-03	Automatic TRANSFER journal posting for transaction 9dfed05f-2a6d-4ca5-934f-b7050d77536c	bc5d84ff-574b-4922-bba2-ab1d11b1503c	POSTED	\N	{}	2026-12-03 17:28:14.460459	2026-12-03 17:28:14.460459
4476f057-fdac-40f2-ab4d-82ddb6b8d5ca	dd7f8836-4a6e-419c-8240-4216fec61ba3	146	2026-12-03	Automatic TRANSFER journal posting for transaction dd7f8836-4a6e-419c-8240-4216fec61ba3	63a0861e-6ad2-431f-8097-cb46c635080b	POSTED	\N	{}	2026-12-03 17:50:39.930506	2026-12-03 17:50:39.930506
bcadac7c-291d-4c2c-9312-7e52560a5a96	5e35cf70-9251-4f73-b089-93af665475a6	147	2026-12-03	Automatic SWIFT_TRANSFER journal posting for transaction 5e35cf70-9251-4f73-b089-93af665475a6	7399d680-f8a4-4921-aec7-e118bf831a35	POSTED	\N	{}	2026-12-03 18:31:07.165896	2026-12-03 18:31:07.165896
46853bc7-9d1a-4f01-9a6b-fef98c5cd8aa	9d9e156f-0e7f-436a-b58c-b138204a4c77	148	2026-12-03	Automatic SWIFT_REFUND journal posting for transaction 9d9e156f-0e7f-436a-b58c-b138204a4c77	e84b3212-c6e4-49a7-8e71-9e95a2155037	POSTED	\N	{}	2026-12-03 18:31:08.864074	2026-12-03 18:31:08.864074
7c1be95d-819d-42f6-806b-f6b888ed2dad	cefcbd4e-d295-4e51-90ce-04a8a12fdb35	150	2026-12-03	Automatic SWIFT_TRANSFER journal posting for transaction cefcbd4e-d295-4e51-90ce-04a8a12fdb35	aa5bc536-f06d-4687-8270-eb47192e6055	POSTED	\N	{}	2026-12-03 18:31:08.92906	2026-12-03 18:31:08.92906
2c8fd210-3f2a-4ecb-949a-17507199b7cb	4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	151	2026-12-03	Automatic SWIFT_REFUND journal posting for transaction 4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	134162ce-06e0-442f-9c2b-2d167450dcb5	POSTED	\N	{}	2026-12-03 18:31:09.918182	2026-12-03 18:31:09.918182
60a92f75-083f-4287-beec-790614c330c3	61444234-176a-4d14-b511-b378a112222e	274	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 61444234-176a-4d14-b511-b378a112222e	57627076-f9eb-43eb-8243-19299b2711d5	POSTED	\N	{}	2026-12-04 05:32:37.406597	2026-12-04 05:32:37.406597
6a6bba29-373c-40ac-8880-841de5c85bea	b1ffe884-5138-4578-afdc-dd7b74ead7de	153	2026-12-03	Automatic VAS_FLIGHT journal posting for transaction b1ffe884-5138-4578-afdc-dd7b74ead7de	4844f0ea-890f-4214-a59c-7af89827dcf5	POSTED	\N	{}	2026-12-03 18:31:12.943608	2026-12-03 18:31:12.943608
1fde36bc-1dac-475c-8e0d-fce245bc4207	da68c54b-a9d2-4943-97be-40730c3895a3	278	2026-12-04	Automatic VAS_TELCO journal posting for transaction da68c54b-a9d2-4943-97be-40730c3895a3	2d0ea5b5-9e55-4021-98b6-c9cc168eba75	POSTED	\N	{}	2026-12-04 05:32:37.725164	2026-12-04 05:32:37.725164
6c72160d-1f53-4862-88fc-f0d2db16338b	56d06ffe-fb8b-44e3-8134-879ac5fb4e31	155	2026-12-03	Automatic VAS_REFUND journal posting for transaction 56d06ffe-fb8b-44e3-8134-879ac5fb4e31	8ee1e50d-5325-4fd9-b077-ff834c1f1204	POSTED	\N	{}	2026-12-03 18:31:12.993969	2026-12-03 18:31:12.993969
b4c47837-d5af-4efa-bc84-161db46ab24f	70f889a8-d570-44e3-9e7f-5c6eb4433f32	156	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 70f889a8-d570-44e3-9e7f-5c6eb4433f32	3d024b8e-c869-4b86-a566-0875e563096f	POSTED	\N	{}	2026-12-04 04:36:22.35125	2026-12-04 04:36:22.35125
d12df62c-4ec6-40e9-aa51-2047a5c5b549	63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	280	2026-12-04	Automatic VAS_GAMECARD journal posting for transaction 63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	1f5926aa-c653-46f1-9eb0-471d40aa10b0	POSTED	\N	{}	2026-12-04 05:32:37.985855	2026-12-04 05:32:37.985855
fdc1c827-1459-40d2-8ff9-425d9d039ce1	36cdd826-57c4-46d5-aaf0-199fa0f207d1	158	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 36cdd826-57c4-46d5-aaf0-199fa0f207d1	b8f243ff-12a7-4817-af46-6794e9393db7	POSTED	\N	{}	2026-12-04 04:36:26.51732	2026-12-04 04:36:26.51732
fa57e3ce-200d-466e-abbb-81580ac86e7a	b1edcc55-3b00-4e81-8851-ae774ee72e4f	160	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction b1edcc55-3b00-4e81-8851-ae774ee72e4f	4a6eaf79-6ac5-4481-9cfc-ce465c1b0cc9	POSTED	\N	{}	2026-12-04 04:36:26.563333	2026-12-04 04:36:26.563333
c0bab4bc-3370-4173-bb18-dfc7da46ffcf	a5af796d-8d26-41cd-a411-c0ff763f4fea	162	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction a5af796d-8d26-41cd-a411-c0ff763f4fea	189bb709-3313-4fdb-b815-b2cf6ce1eed5	POSTED	\N	{}	2026-12-04 04:36:28.065999	2026-12-04 04:36:28.065999
5767ef09-e360-4e60-a050-237fdfd15648	834da544-6cf3-4179-8258-b1902e31e874	163	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 834da544-6cf3-4179-8258-b1902e31e874	e570213a-8b06-4f43-88f8-b25c8c7ea9f7	POSTED	\N	{}	2026-12-04 04:36:33.649397	2026-12-04 04:36:33.649397
0aae5a30-23a9-4c3b-9624-3aa2841f8697	a3ce3644-bc18-452d-a90d-a23dc9ef359b	165	2026-12-04	Automatic VAS_REFUND journal posting for transaction a3ce3644-bc18-452d-a90d-a23dc9ef359b	7721fc62-3fd6-4688-8321-8f9a0048666c	POSTED	\N	{}	2026-12-04 04:36:34.175142	2026-12-04 04:36:34.175142
44d04833-648e-4184-a8ff-dd33e9a80104	ea78fe7a-901c-42e5-9c90-91110b8f3d7a	167	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction ea78fe7a-901c-42e5-9c90-91110b8f3d7a	b06cc7ec-abab-4205-982b-75dc6a380765	POSTED	\N	{}	2026-12-04 04:50:34.052666	2026-12-04 04:50:34.052666
53b65675-89fc-4f3a-b791-b2a90238c470	6102a13d-dc6b-4387-bbdf-341228a3bf39	168	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 6102a13d-dc6b-4387-bbdf-341228a3bf39	50de6d53-7c4f-4233-a239-eb8419b6433f	POSTED	\N	{}	2026-12-04 04:50:38.139346	2026-12-04 04:50:38.139346
023c2cab-6383-477b-bd08-8db03762fccd	7b4637a1-d9f2-4f69-b25e-10218ae1cc71	169	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 7b4637a1-d9f2-4f69-b25e-10218ae1cc71	e399f759-6a6a-4bd2-8c89-043cc0b7fea9	POSTED	\N	{}	2026-12-04 04:50:38.179366	2026-12-04 04:50:38.179366
b8107bfb-e875-4b13-ba7d-9fb573394329	4695407a-4330-41f9-8606-4442fc7563b7	304	2026-12-04	Automatic VAS_REFUND journal posting for transaction 4695407a-4330-41f9-8606-4442fc7563b7	01347887-37e1-41e4-b5b2-3b777d7391a7	POSTED	\N	{}	2026-12-04 05:35:01.800166	2026-12-04 05:35:01.800166
5867fcbc-4461-4e6a-bbf2-5f11d0c91e3b	2df1ba01-1bec-4689-91a6-428b469a4d5a	171	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 2df1ba01-1bec-4689-91a6-428b469a4d5a	7fab1576-25bb-4893-bf0e-ebf3d572a6b4	POSTED	\N	{}	2026-12-04 04:50:40.180782	2026-12-04 04:50:40.180782
135d10da-ac71-4a90-a711-9cd80dfc9eb2	20f04279-60ab-4a08-8099-9287ab728800	172	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 20f04279-60ab-4a08-8099-9287ab728800	e3d40fb8-3e0f-4fbe-ac7d-71a3ccb71ed1	POSTED	\N	{}	2026-12-04 04:50:47.240087	2026-12-04 04:50:47.240087
c0fb34c4-9a29-40d8-b909-e107b2fd1c1c	8b0b8de9-8583-4aac-983d-aa70e747aa32	306	2026-12-04	Automatic VAS_TELCO journal posting for transaction 8b0b8de9-8583-4aac-983d-aa70e747aa32	c8bc262c-29f2-4941-9eb1-d7e00aa57d35	POSTED	\N	{}	2026-12-04 05:35:01.860547	2026-12-04 05:35:01.860547
99cfd241-1b10-427a-aff3-61522dd8e627	2f63b873-76d0-4125-b5a6-01945c5c7bea	174	2026-12-04	Automatic VAS_REFUND journal posting for transaction 2f63b873-76d0-4125-b5a6-01945c5c7bea	1cae35b0-12c3-4962-bff2-f6381673dcae	POSTED	\N	{}	2026-12-04 04:50:47.751941	2026-12-04 04:50:47.751941
a37e9188-5885-481d-8e07-5ea3bbe9cb90	a5ec9fa0-ed38-4b34-9ef7-1bebd0bac4c2	272	2026-12-04	Automatic CARD_PAYMENT journal posting for transaction a5ec9fa0-ed38-4b34-9ef7-1bebd0bac4c2	5f54df88-1aab-4c46-b08e-cbb129e1c4bb	POSTED	\N	{}	2026-12-04 05:32:36.789699	2026-12-04 05:32:36.789699
d6c582b8-6d39-426c-ba0e-f7832beaf19b	198aa864-49d9-4b4b-a863-b458173d9c21	325	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 198aa864-49d9-4b4b-a863-b458173d9c21	67c772ae-112a-4cba-83f8-580274f5ce45	POSTED	\N	{}	2026-12-04 06:16:26.744766	2026-12-04 06:16:26.744766
2c9c764a-654d-4c63-aef2-8a58fabe478c	46151022-b768-464f-bdd5-8a6b16202a02	331	2026-12-04	Automatic VAS_GAMECARD journal posting for transaction 46151022-b768-464f-bdd5-8a6b16202a02	f66e3e47-cbe3-4201-96cc-23b964b3fe14	POSTED	\N	{}	2026-12-04 06:16:27.96204	2026-12-04 06:16:27.96204
ad87b2b7-4d74-49d0-8d3f-fbb8d4153744	5ed2d7d2-511b-4eec-af87-eb31c107dfad	176	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 5ed2d7d2-511b-4eec-af87-eb31c107dfad	290611f4-581a-45d4-8b07-584596e2417a	POSTED	\N	{}	2026-12-04 04:51:15.870171	2026-12-04 04:51:15.870171
b824bac8-cc0a-460a-a128-429226e12d4e	aef702a0-9c16-472b-9c0c-254e989e7045	178	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction aef702a0-9c16-472b-9c0c-254e989e7045	a7995e0f-9a50-4a84-9e99-d0380000b3b0	POSTED	\N	{}	2026-12-04 04:51:20.917917	2026-12-04 04:51:20.917917
9fc342c1-c717-4dd0-87e9-60addf56e377	119038cf-7f71-416f-92a4-9c65d51d61cb	180	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 119038cf-7f71-416f-92a4-9c65d51d61cb	59a48f57-e96f-422f-899e-13d5f2d1deed	POSTED	\N	{}	2026-12-04 04:51:21.43163	2026-12-04 04:51:21.43163
3f699c1d-8968-4fa6-a0f4-f2773dc6507e	328bca36-a098-4330-a65a-9568b75869b6	181	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 328bca36-a098-4330-a65a-9568b75869b6	042f1b04-8b9f-4464-b136-6a81baf09914	POSTED	\N	{}	2026-12-04 04:51:24.974949	2026-12-04 04:51:24.974949
ddd06405-69e0-4ac3-8b94-3d07bbdefcb4	c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	182	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	fdc85b1a-f499-4f0b-92a5-c4f032e46273	POSTED	\N	{}	2026-12-04 04:51:32.530659	2026-12-04 04:51:32.530659
f7c6746e-28e2-49d9-b7a9-6026e806ec9b	03f2422b-19bf-4465-be46-bb0cc451343b	184	2026-12-04	Automatic VAS_REFUND journal posting for transaction 03f2422b-19bf-4465-be46-bb0cc451343b	57ba4cd8-3bc0-465c-ae38-64313d012d29	POSTED	\N	{}	2026-12-04 04:51:35.119768	2026-12-04 04:51:35.119768
cd13f3fb-353d-4666-b6ec-7ab7b076a396	0a9357f6-9e1f-428a-8268-285ea06316cf	281	2026-12-04	Automatic CARD_PAYMENT journal posting for transaction 0a9357f6-9e1f-428a-8268-285ea06316cf	55189d40-9f31-4803-a0c5-6ea49febb500	POSTED	\N	{}	2026-12-04 05:32:57.952719	2026-12-04 05:32:57.952719
7873aac3-9de8-4826-9838-ded23c5ad5be	a265a6df-1e5d-4eed-971e-7a7cc47a27d1	283	2026-12-04	Automatic CARD_PAYMENT journal posting for transaction a265a6df-1e5d-4eed-971e-7a7cc47a27d1	a71338a5-4506-4f4f-994c-9079ef7651a4	POSTED	\N	{}	2026-12-04 05:33:18.069687	2026-12-04 05:33:18.069687
c6e38a0e-ec4a-4065-ae18-a93f1db112e9	050d4752-c3af-4bf8-9dd0-f6a85f4e7152	292	2026-12-04	Automatic CARD_PAYMENT journal posting for transaction 050d4752-c3af-4bf8-9dd0-f6a85f4e7152	cd801d58-d56e-4cd3-90f2-d012bb3b134b	POSTED	\N	{}	2026-12-04 05:34:17.03622	2026-12-04 05:34:17.03622
eb5c56f0-03c2-451f-a0b3-436d51fecea7	527327a5-7f8a-40a5-8d62-d0fce606e37a	295	2026-12-04	Automatic CARD_PAYMENT journal posting for transaction 527327a5-7f8a-40a5-8d62-d0fce606e37a	97d0bde4-a511-47c7-819d-09649d2eba38	POSTED	\N	{}	2026-12-04 05:34:38.294658	2026-12-04 05:34:38.294658
1d1a520a-c65c-4c88-8023-e394a6e32a24	b9c0f755-cf4c-3386-8d40-93b36d5a4e3f	336	2026-12-04	Automatic ACCOUNT_CLOSURE journal posting for transaction b9c0f755-cf4c-3386-8d40-93b36d5a4e3f	5e44804e-4a33-4198-851d-e08b353d220e	POSTED	\N	{}	2026-12-04 07:11:06.449141	2026-12-04 07:11:06.449141
01a6523f-fdec-4ea7-8e3f-a5d1c59cd91f	8ae7f0cb-c70e-4274-946e-c4db6b002076	301	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 8ae7f0cb-c70e-4274-946e-c4db6b002076	baa9bcfe-22db-410c-95e5-38a7af3c40f6	POSTED	\N	{}	2026-12-04 05:34:53.680918	2026-12-04 05:34:53.680918
a0b17b25-ff2c-460b-a385-7b6318664475	797bc92f-8c6c-4de6-9df2-f812ecea907f	302	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 797bc92f-8c6c-4de6-9df2-f812ecea907f	d656bdf6-409c-46bc-8336-bf35178259c1	POSTED	\N	{}	2026-12-04 05:35:00.766311	2026-12-04 05:35:00.766311
1b63adc7-3e46-4784-8de8-d14f3052437e	123fdf09-df98-4a07-8e4c-379dee417e1a	185	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 123fdf09-df98-4a07-8e4c-379dee417e1a	88344f7c-38bd-45e0-b005-dcb373983799	POSTED	\N	{}	2026-12-04 04:58:16.589851	2026-12-04 04:58:16.589851
5e36c79e-c29c-46db-befe-17dabff6978b	4ca8a694-1b84-4b99-ac70-e2bab8953103	187	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction 4ca8a694-1b84-4b99-ac70-e2bab8953103	230409c7-0bdb-49f7-b153-8163b51a2a0e	POSTED	\N	{}	2026-12-04 04:58:16.765693	2026-12-04 04:58:16.765693
3a43f75e-bf4c-4f96-8a46-194b509bb80e	3b20c3f0-fe5f-4865-9246-9d25d67a3879	188	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction 3b20c3f0-fe5f-4865-9246-9d25d67a3879	688a34be-b944-4d71-b0cc-aaca2845ff11	POSTED	\N	{}	2026-12-04 04:58:17.014814	2026-12-04 04:58:17.014814
5f8e235a-e3b8-4761-b7d0-ea6740995bb2	3b2ea04f-2475-47d4-89c7-aecd1de36900	189	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 3b2ea04f-2475-47d4-89c7-aecd1de36900	d8e1cdd2-af59-4cd8-ab76-30cebeb6f89c	POSTED	\N	{}	2026-12-04 05:00:50.945873	2026-12-04 05:00:50.945873
30f8afbc-72d0-41e1-9d44-575a8aed809f	c1965bab-dc3b-4b52-b359-3cae82b25fb9	309	2026-12-04	Automatic TRANSFER journal posting for transaction c1965bab-dc3b-4b52-b359-3cae82b25fb9	d32ce05b-9e8e-4a82-be20-8db9ec025538	POSTED	\N	{}	2026-12-04 05:38:13.013214	2026-12-04 05:38:13.013214
81905e3a-44d3-4091-a272-7329c1b0f4bc	a68d508b-a8f9-4e70-8479-babcfe6a8266	191	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction a68d508b-a8f9-4e70-8479-babcfe6a8266	788997db-b146-4b4c-a758-2e5602c2b0e4	POSTED	\N	{}	2026-12-04 05:00:52.956415	2026-12-04 05:00:52.956415
2089044e-05ca-4d95-90a1-df74265a629d	b78dbd62-2e94-3015-8d1a-75618e393aef	337	2026-12-04	Automatic ACCOUNT_CLOSURE journal posting for transaction b78dbd62-2e94-3015-8d1a-75618e393aef	822615ea-d11a-47a3-a02f-0e6f4d61a9cf	POSTED	\N	{}	2026-12-04 07:11:13.440722	2026-12-04 07:11:13.440722
cf73a2db-6334-49b0-b3fa-cb3f4b606d7d	f79fae93-2285-48ab-be40-52caaefb7266	193	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction f79fae93-2285-48ab-be40-52caaefb7266	42c1541a-9b39-4dee-a6a9-30ef2d313262	POSTED	\N	{}	2026-12-04 05:00:53.470824	2026-12-04 05:00:53.470824
a30b5ae9-58c7-4c33-af17-31160831ef49	169b2b22-fe91-340f-824f-4273cfedae2d	338	2026-12-04	Automatic ACCOUNT_CLOSURE journal posting for transaction 169b2b22-fe91-340f-824f-4273cfedae2d	d0dc9a70-cc30-4262-affc-b7919bf9e501	POSTED	\N	{}	2026-12-04 07:17:56.064687	2026-12-04 07:17:56.064687
8f02a35c-c0da-4c50-95b5-d781f79fc819	1e94c36e-c898-4e06-8c66-4f1b50d5c122	195	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 1e94c36e-c898-4e06-8c66-4f1b50d5c122	7c37996a-8aeb-4918-95f6-577a4e37198c	POSTED	\N	{}	2026-12-04 05:00:54.483055	2026-12-04 05:00:54.483055
6220dbfc-5b77-4188-b83d-dce4e22543e9	3049d81f-a538-424d-9db8-fe9c2dfeb7ce	197	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 3049d81f-a538-424d-9db8-fe9c2dfeb7ce	d9e7f4fa-9fa5-4823-83bc-bf721d258afd	POSTED	\N	{}	2026-12-04 05:00:57.505372	2026-12-04 05:00:57.505372
8da42bef-7086-4379-92f7-2e7aca2caccd	671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	199	2026-12-04	Automatic VAS_REFUND journal posting for transaction 671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	067e3e14-c29f-4ad1-8600-eb3a3cf08c6e	POSTED	\N	{}	2026-12-04 05:00:58.029263	2026-12-04 05:00:58.029263
c5de04db-9f09-4d37-9064-c17de76f7592	344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	200	2026-12-04	Automatic VAS_TELCO journal posting for transaction 344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	fdf9b3a8-9ee1-4b96-ae77-dd58d057f7f6	POSTED	\N	{}	2026-12-04 05:00:58.073744	2026-12-04 05:00:58.073744
8db5319e-1670-4d7e-bbfb-400be6fd6ae5	ad770a83-610d-4078-8af5-12be98c791b9	201	2026-12-04	Automatic VAS_TELCO journal posting for transaction ad770a83-610d-4078-8af5-12be98c791b9	534110cc-ad84-4924-b8d8-155b459116eb	POSTED	\N	{}	2026-12-04 05:00:58.562792	2026-12-04 05:00:58.562792
10840bf7-7d9f-45bb-9be4-08175232e946	01ec14bb-c19d-491c-86cd-5165dffa3df8	202	2026-12-04	Automatic VAS_GAMECARD journal posting for transaction 01ec14bb-c19d-491c-86cd-5165dffa3df8	e0bf3f97-a1d4-418d-8ae5-402abb041e4a	POSTED	\N	{}	2026-12-04 05:00:58.688455	2026-12-04 05:00:58.688455
4a94f76e-bcb3-47c3-90e4-7a5b6f134f88	add4e903-e1b4-4257-8651-4604b72f1499	203	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction add4e903-e1b4-4257-8651-4604b72f1499	a4990190-f4b0-48ba-8ec3-57c84a1fa603	POSTED	\N	{}	2026-12-04 05:01:49.289537	2026-12-04 05:01:49.289537
3a3db78e-5364-4c28-98a0-c7d53f88ca10	c264949b-2242-4689-9f9b-43ff331acb53	204	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction c264949b-2242-4689-9f9b-43ff331acb53	8dfd89c2-789b-436d-bbe5-ddea5dd6c445	POSTED	\N	{}	2026-12-04 05:01:49.804175	2026-12-04 05:01:49.804175
d7c03a71-c0df-47fd-b1ca-19d09fcb8b35	a5dcf5e8-e2ed-4130-9a36-720aff34818d	206	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction a5dcf5e8-e2ed-4130-9a36-720aff34818d	5bbcee76-7678-466f-bce7-1a59700afeb1	POSTED	\N	{}	2026-12-04 05:01:50.312802	2026-12-04 05:01:50.312802
96cd4e3b-c32d-4caf-88c1-8ff661dceeee	b00bd721-ca33-4bca-b127-69f7a7f0efa7	208	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction b00bd721-ca33-4bca-b127-69f7a7f0efa7	b62ee74d-d7a1-4a55-a58d-bba05b72061d	POSTED	\N	{}	2026-12-04 05:01:51.827149	2026-12-04 05:01:51.827149
aa66c7a7-0c30-4123-a720-0e7be0e2dc44	76359619-a986-471e-86bf-69e3b51c9f79	210	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 76359619-a986-471e-86bf-69e3b51c9f79	bf00fd43-9506-44d2-86e6-c98b5eee60e9	POSTED	\N	{}	2026-12-04 05:01:53.844841	2026-12-04 05:01:53.844841
5e58fc5d-a40e-48d2-ae8b-b7a3b8d086d8	0cda8077-1fb3-458e-8a02-87f265dc0c1f	212	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 0cda8077-1fb3-458e-8a02-87f265dc0c1f	57636ae3-675b-460e-8c04-6553d4e8ddb7	POSTED	\N	{}	2026-12-04 05:01:53.872876	2026-12-04 05:01:53.872876
06f799e1-28f2-4175-b044-12141d56430e	9e96c974-2dc0-4c25-9c8c-1116ecd479aa	308	2026-12-04	Automatic VAS_GAMECARD journal posting for transaction 9e96c974-2dc0-4c25-9c8c-1116ecd479aa	9eaa0908-62d2-41d0-b99a-c3e0ed1234a6	POSTED	\N	{}	2026-12-04 05:35:02.337567	2026-12-04 05:35:02.337567
2d28fc7e-7de3-402a-a4ec-4c4c657b11ef	2d7654b8-c255-4e1d-8592-6fcd3ced4dca	215	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 2d7654b8-c255-4e1d-8592-6fcd3ced4dca	30693c1a-a030-499f-8ff1-78c6ed1027a7	POSTED	\N	{}	2026-12-04 05:01:57.885438	2026-12-04 05:01:57.885438
418ddc69-2339-4495-913b-96f47c6a2c30	95f8cf4c-540a-485d-b55f-8416022fb474	217	2026-12-04	Automatic VAS_REFUND journal posting for transaction 95f8cf4c-540a-485d-b55f-8416022fb474	95738540-3a98-470b-88b7-b7da952e1f1a	POSTED	\N	{}	2026-12-04 05:01:57.912726	2026-12-04 05:01:57.912726
a89aeffd-4ee9-4dfb-82c5-ecae9ff0c79b	bd69a54a-4ebd-4acf-b313-e6d86313b0f4	218	2026-12-04	Automatic VAS_TELCO journal posting for transaction bd69a54a-4ebd-4acf-b313-e6d86313b0f4	65d97681-eb6e-4c93-92d7-161e43012e90	POSTED	\N	{}	2026-12-04 05:01:58.399529	2026-12-04 05:01:58.399529
3cc52eb9-2065-4dc5-bead-9c72b6fe3c3c	DEP-1796370299266-971	339	2026-12-04	Automatic CASH_DEPOSIT journal posting for transaction DEP-1796370299266-971	evt-DEP-1796370299266-971	POSTED	\N	{}	2026-12-04 07:45:06.390184	2026-12-04 07:45:06.390184
52021954-9c49-4820-a4bb-0957f919ba8d	31f9dabe-4d6c-417f-aa10-d62eb7ab8099	223	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 31f9dabe-4d6c-417f-aa10-d62eb7ab8099	202046c7-6b7a-4c52-ab37-9a6e87fbbb87	POSTED	\N	{}	2026-12-04 05:07:06.295686	2026-12-04 05:07:06.295686
2a9f0547-c873-440b-af1d-4c6b8d6da34a	e6c6f52e-134d-4ff7-8883-47f54ea252a0	225	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction e6c6f52e-134d-4ff7-8883-47f54ea252a0	4761d3cb-9507-48bc-b147-fbcae85f4a26	POSTED	\N	{}	2026-12-04 05:07:06.833617	2026-12-04 05:07:06.833617
c3cb0849-2034-42a6-af1a-d7276b53b4d6	0a8b4483-88eb-4231-a888-e934217a1c87	227	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 0a8b4483-88eb-4231-a888-e934217a1c87	2ea83cd4-cff1-4161-acc3-23224cddae79	POSTED	\N	{}	2026-12-04 05:13:58.409381	2026-12-04 05:13:58.409381
51cb8dc0-fb5e-490a-b7fa-f6339664483c	a21db971-6adf-4b8e-8482-935ceddd896a	229	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction a21db971-6adf-4b8e-8482-935ceddd896a	97b6d72e-f2e3-42b4-bf63-dcd654eb7e66	POSTED	\N	{}	2026-12-04 05:13:58.915574	2026-12-04 05:13:58.915574
c1bcf8e9-ab7f-4902-9fff-5fc523ccdd14	9dfa0d6d-2420-48d1-930b-0c3d34fa6699	233	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 9dfa0d6d-2420-48d1-930b-0c3d34fa6699	f1255cd2-43ce-4ce4-93f2-9bd19e2e3aaf	POSTED	\N	{}	2026-12-04 05:16:03.836734	2026-12-04 05:16:03.836734
ac392935-d5f6-4ba9-bd69-15c119342019	0f466077-1df2-435e-9753-281eb2eb1339	235	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction 0f466077-1df2-435e-9753-281eb2eb1339	1afab30e-5081-484c-90a0-00693e0ddbe2	POSTED	\N	{}	2026-12-04 05:16:04.350361	2026-12-04 05:16:04.350361
1a9348bb-e122-4898-a115-73a0a22faa6e	82c9a97e-711a-41ea-bb01-106985d71836	214	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 82c9a97e-711a-41ea-bb01-106985d71836	eb6bc4d5-c533-4058-944f-a4ead50ebfe4	POSTED	\N	{}	2026-12-04 05:01:54.873525	2026-12-04 05:01:54.873525
ae2d6970-d7a0-4a36-9a81-0ace0feadd96	63b57e58-b206-4722-87e4-8916011d68d8	311	2026-12-04	Automatic CARD_PAYMENT journal posting for transaction 63b57e58-b206-4722-87e4-8916011d68d8	750a2c32-ad66-4b70-973e-b064e3b4b04b	POSTED	\N	{}	2026-12-04 06:15:22.559997	2026-12-04 06:15:22.559997
887eb4d7-b3cf-4a67-930f-7b815f3262ab	198ab8fa-8291-4251-9581-c038b6ba06f7	220	2026-12-04	Automatic VAS_TELCO journal posting for transaction 198ab8fa-8291-4251-9581-c038b6ba06f7	8317dfa2-4b8e-4377-9f9a-60b8498769ab	POSTED	\N	{}	2026-12-04 05:01:58.423655	2026-12-04 05:01:58.423655
c49b3bf0-ad78-4dc7-9a79-ac868cee24a5	ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	222	2026-12-04	Automatic VAS_GAMECARD journal posting for transaction ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	2dddec16-454f-4629-98e0-f6eed1750331	POSTED	\N	{}	2026-12-04 05:01:58.472885	2026-12-04 05:01:58.472885
acf0aabe-ebc4-4d48-832b-4a437706ec72	bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	231	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	97edaae1-fac5-4d55-bd95-0a7e16e2ef58	POSTED	\N	{}	2026-12-04 05:13:58.93759	2026-12-04 05:13:58.93759
f0f1ce37-ca96-4857-a38f-244b3e40eace	34afd391-fb9c-4cb7-8153-a92b91c406c4	312	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 34afd391-fb9c-4cb7-8153-a92b91c406c4	d882c0e2-d233-4011-86ac-d443d5adf046	POSTED	\N	{}	2026-12-04 06:15:26.934128	2026-12-04 06:15:26.934128
6f3ae934-05d3-40eb-8601-29ee55fc63b7	5814da1e-9adb-436d-a51c-389f41cbfc38	313	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction 5814da1e-9adb-436d-a51c-389f41cbfc38	a3c1249c-93f6-4a7b-b51d-a8c5d2dfccad	POSTED	\N	{}	2026-12-04 06:15:27.606541	2026-12-04 06:15:27.606541
216cf7ab-2946-47bb-b102-0c78251a3f0c	b4538474-d1af-4a20-b2ff-a90476590dd7	237	2026-12-04	Automatic SAVINGS_DEPOSIT journal posting for transaction b4538474-d1af-4a20-b2ff-a90476590dd7	89e7a303-51a6-458c-86d9-dca5c96f875d	POSTED	\N	{}	2026-12-04 05:22:07.947434	2026-12-04 05:22:07.947434
c8e07411-88f5-49ea-ac8f-f430a87e237d	88490ae6-874e-42ae-b91b-2897167ac787	238	2026-12-04	Automatic SAVINGS_PARTIAL_WITHDRAW journal posting for transaction 88490ae6-874e-42ae-b91b-2897167ac787	9cd84502-5cca-407e-8a52-3c7d3f07dae4	POSTED	\N	{}	2026-12-04 05:22:08.617977	2026-12-04 05:22:08.617977
bf9a1df5-ca67-4410-90fe-7d088d395f40	6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	240	2026-12-04	Automatic SAVINGS_SETTLE journal posting for transaction 6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	02999f56-2288-46b7-aa80-77167f766c08	POSTED	\N	{}	2026-12-04 05:22:09.137908	2026-12-04 05:22:09.137908
3bfaa9a1-5089-4057-acb2-590e4b42f98b	6e640267-5be3-495f-a0c7-6b2568cfc837	242	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction 6e640267-5be3-495f-a0c7-6b2568cfc837	aa8ea9ad-a121-4ff8-a90e-eb45b162c002	POSTED	\N	{}	2026-12-04 05:22:10.166352	2026-12-04 05:22:10.166352
30932486-5ead-48a5-8f9c-98d7c4d57a39	0a5389b5-9d97-4042-957e-3996ccee3eb7	244	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 0a5389b5-9d97-4042-957e-3996ccee3eb7	cbafc3d3-4f4f-48c5-9b22-6f4c112244b9	POSTED	\N	{}	2026-12-04 05:22:12.693869	2026-12-04 05:22:12.693869
92f0bb88-8c03-4cf8-b374-9884b9273137	d939b0a1-1767-477b-8a1d-6a202b45f68e	246	2026-12-04	Automatic SWIFT_TRANSFER journal posting for transaction d939b0a1-1767-477b-8a1d-6a202b45f68e	3a396d1d-aff4-4f7b-a399-5dcde23e22c2	POSTED	\N	{}	2026-12-04 05:22:12.72394	2026-12-04 05:22:12.72394
a296ffbf-1415-4381-b2c4-3c3ae6d25c89	0c499f4a-6ecb-46d3-ace6-2020f38a32af	248	2026-12-04	Automatic SWIFT_REFUND journal posting for transaction 0c499f4a-6ecb-46d3-ace6-2020f38a32af	ec8b5d0a-da32-42e5-b5b5-14ec43b90fe5	POSTED	\N	{}	2026-12-04 05:22:14.236287	2026-12-04 05:22:14.236287
a7cafea7-ec68-4eff-94e0-969c84c79881	38408074-fe23-47af-b6c2-39d74a0e1a7e	250	2026-12-04	Automatic VAS_FLIGHT journal posting for transaction 38408074-fe23-47af-b6c2-39d74a0e1a7e	6a7c1181-79e9-478a-b0f6-fdfe8ab8e032	POSTED	\N	{}	2026-12-04 05:22:18.286255	2026-12-04 05:22:18.286255
99120a69-be18-4573-a026-f7cac3e4bb96	8548e072-e63d-4003-b9b6-8e6bce9359c2	252	2026-12-04	Automatic VAS_REFUND journal posting for transaction 8548e072-e63d-4003-b9b6-8e6bce9359c2	71caa77d-e046-45ff-a530-88b833cf1e61	POSTED	\N	{}	2026-12-04 05:22:18.813481	2026-12-04 05:22:18.813481
1fbd7f43-50c8-48b5-8fcf-ee9fff1a01f5	747894f3-e312-455f-b158-c6b0b5b8ee15	254	2026-12-04	Automatic VAS_TELCO journal posting for transaction 747894f3-e312-455f-b158-c6b0b5b8ee15	29c16423-9a54-4aa6-9283-b6292cf82128	POSTED	\N	{}	2026-12-04 05:22:18.857332	2026-12-04 05:22:18.857332
00a9b52a-6b65-434c-901b-f8f136e9b703	9e1ce6e1-9761-47b4-bec3-d6af16641304	256	2026-12-04	Automatic VAS_TELCO journal posting for transaction 9e1ce6e1-9761-47b4-bec3-d6af16641304	e77d5b43-7576-4614-b1d5-1f03bc8413a9	POSTED	\N	{}	2026-12-04 05:22:19.354687	2026-12-04 05:22:19.354687
3ed346f6-aa29-4be1-9ca0-7a55d5b42ec7	e9bc8c63-b24f-4463-a2b8-aff030335e7a	257	2026-12-04	Automatic VAS_GAMECARD journal posting for transaction e9bc8c63-b24f-4463-a2b8-aff030335e7a	599b2624-fc2a-4923-89c1-16db680c6e49	POSTED	\N	{}	2026-12-04 05:22:19.365021	2026-12-04 05:22:19.365021
\.


--
-- Data for Name: ledger_accounts; Type: TABLE DATA; Schema: public; Owner: ledger_app_user
--

COPY public.ledger_accounts (id, code, name, type, parent_id, balance, currency, is_active, description, created_at, updated_at) FROM stdin;
62ad0d0d-9949-437b-8e8b-00216d7ef3a1	W:b2222222-2222-2222-2222-222222222222	CUSTOMER_DEPOSITS:b2222222-2222-2222-2222-222222222222	LIABILITY	\N	100000.00	VND	t	\N	2026-11-30 06:17:49.817632	2026-11-30 06:17:49.817632
12dae33e-ad3a-4512-91af-9b147c13396f	W:9bb51c1e-6a50-4a82-a2fe-b8383937974c	CUSTOMER_DEPOSITS:9bb51c1e-6a50-4a82-a2fe-b8383937974c	LIABILITY	\N	97000.00	VND	t	\N	2026-11-27 07:58:10.607404	2026-11-27 07:58:10.607404
abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	W:33333333-3333-3333-3333-333333333333	CUSTOMER_DEPOSITS:33333333-3333-3333-3333-333333333333	LIABILITY	\N	-7745000.00	VND	t	\N	2026-11-30 00:49:03.579465	2026-11-30 00:49:03.579465
50257a68-66ea-4406-81ee-8c2a98bd8f24	W:67b93b63-179c-4a5e-8532-a7cfbbb4baab	CUSTOMER_DEPOSITS:67b93b63-179c-4a5e-8532-a7cfbbb4baab	LIABILITY	\N	0.00	VND	t	\N	2026-11-27 08:06:47.572787	2026-11-27 08:06:47.572787
a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	SUSPENSE_ACCOUNT_CLOSURE	Tài khoản treo chờ giải quyết - số dư tài khoản đã đóng (Suspense)	LIABILITY	\N	701997995.00	VND	t	\N	2026-11-27 07:24:50.594358	2026-11-27 07:24:50.594358
4fe4398e-3140-4bc1-8efd-6e17fadc3d7d	W:092f2a19-3a29-472f-a339-389553f8ab63	CUSTOMER_DEPOSITS:092f2a19-3a29-472f-a339-389553f8ab63	LIABILITY	\N	0.00	VND	t	\N	2026-11-27 05:28:12.984582	2026-11-27 05:28:12.984582
b3524b79-092d-416d-8e7a-b1506da8796f	W:58ff04b7-5ea4-4393-ba6a-e876bb2ba993	CUSTOMER_DEPOSITS:58ff04b7-5ea4-4393-ba6a-e876bb2ba993	LIABILITY	\N	-15000000.00	VND	t	\N	2026-11-26 10:40:08.707537	2026-11-26 10:40:08.707537
ad3c64a2-059b-4c21-abb0-25468459a452	W:CARD-dc16bc3a-f7cd-4138-ba7b-c6c1b5f01349	CUSTOMER_DEPOSITS:CARD-dc16bc3a-f7cd-4138-ba7b-c6c1b5f01349	LIABILITY	\N	-1500000.00	VND	t	\N	2026-12-04 06:15:22.559997	2026-12-04 06:15:22.559997
b4e8dfa3-9520-4267-a339-4cd8909568b9	1011	1011 - Quỹ tiền mặt mặt đất	ASSET	\N	1382500000.00	VND	t	\N	2026-11-26 10:40:08.707537	2026-11-26 10:40:08.707537
10db2a16-4689-4151-9f76-90690138135d	W:70bfa254-2482-4536-bb22-27ade7be7690	CUSTOMER_DEPOSITS:70bfa254-2482-4536-bb22-27ade7be7690	LIABILITY	\N	200000000.00	VND	t	\N	2026-12-04 07:45:06.390184	2026-12-04 07:45:06.390184
450970f0-c580-4269-84f6-01073e185717	W:CARD-6d75b297-e414-4997-bf51-7144c91e1887	CUSTOMER_DEPOSITS:CARD-6d75b297-e414-4997-bf51-7144c91e1887	LIABILITY	\N	-370000.00	VND	t	\N	2026-12-04 05:33:18.069687	2026-12-04 05:33:18.069687
173365d2-2bcc-4164-8776-2604ee1ba4c7	W:CARD-16e30974-63da-4646-827d-4376f3059577	CUSTOMER_DEPOSITS:CARD-16e30974-63da-4646-827d-4376f3059577	LIABILITY	\N	-185000.00	VND	t	\N	2026-12-04 05:32:57.952719	2026-12-04 05:32:57.952719
9234c1f5-2c6f-4feb-8bbe-366825714516	W:baadf17e-43c3-4a67-9f25-3897ad658c14	CUSTOMER_DEPOSITS:baadf17e-43c3-4a67-9f25-3897ad658c14	LIABILITY	\N	500000.00	VND	t	\N	2026-11-30 06:42:28.135962	2026-11-30 06:42:28.135962
3ed7b883-fc7a-4713-89f5-c4aacc8498a6	W:CARD-3d552f9b-9bb3-4aa4-bf9b-fbc4ae3538f1	CUSTOMER_DEPOSITS:CARD-3d552f9b-9bb3-4aa4-bf9b-fbc4ae3538f1	LIABILITY	\N	-185000.00	VND	t	\N	2026-12-04 05:32:36.789699	2026-12-04 05:32:36.789699
476bc95e-50aa-4d6a-a59b-93a0d3c5834f	W:f1c61588-fe48-4103-a550-d1b84b642777	CUSTOMER_DEPOSITS:f1c61588-fe48-4103-a550-d1b84b642777	LIABILITY	\N	19000000.00	VND	t	\N	2026-11-27 08:12:18.869057	2026-11-27 08:12:18.869057
c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	W:11111111-1111-1111-1111-111111111111	CUSTOMER_DEPOSITS:11111111-1111-1111-1111-111111111111	LIABILITY	\N	105000000.00	VND	t	\N	2026-11-28 01:55:08.406255	2026-11-28 01:55:08.406255
6587e488-e06b-4325-932b-103384c2222b	W:22222222-2222-2222-2222-222222222222	CUSTOMER_DEPOSITS:22222222-2222-2222-2222-222222222222	LIABILITY	\N	404600005.00	VND	t	\N	2026-11-28 18:24:40.132152	2026-11-28 18:24:40.132152
e0000000-0000-0000-0000-000000000003	BANK_SETTLEMENT	BANK_SETTLEMENT	ASSET	\N	8232888.00	VND	t	Bank Settlement Asset Account	2026-11-27 09:52:55.793591	2026-11-27 09:52:55.793591
9ce3b4ce-2291-43c7-bc9d-cf2bdb3ffe63	W:a1111111-1111-1111-1111-111111111111	CUSTOMER_DEPOSITS:a1111111-1111-1111-1111-111111111111	LIABILITY	\N	-100000.00	VND	t	\N	2026-11-30 06:17:49.817632	2026-11-30 06:17:49.817632
9fdea670-9c54-4ed2-ac40-62918f46a9a3	W:44444444-4444-4444-4444-444444444444	CUSTOMER_DEPOSITS:44444444-4444-4444-4444-444444444444	LIABILITY	\N	-15827112.00	VND	t	\N	2026-12-03 18:31:07.165896	2026-12-03 18:31:07.165896
817a95b7-f606-48fc-815d-fcd92d476e1e	W:a9d85907-f1a4-4935-ae6a-4edd6298d2de	CUSTOMER_DEPOSITS:a9d85907-f1a4-4935-ae6a-4edd6298d2de	LIABILITY	\N	0.00	VND	t	\N	2026-11-28 12:37:43.173847	2026-11-28 12:37:43.173847
c355aff5-e2b8-49b0-915c-1afa5c410313	W:55555555-5555-5555-5555-555555555555	CUSTOMER_DEPOSITS:55555555-5555-5555-5555-555555555555	LIABILITY	\N	450000.00	VND	t	\N	2026-12-04 05:33:00.642372	2026-12-04 05:33:00.642372
b0000000-0000-0000-0000-000000000002	W:bob	CUSTOMER_DEPOSITS:bob	LIABILITY	\N	21000000.00	VND	t	Bob Personal Wallet Liability Account	2026-11-27 09:52:55.792772	2026-11-27 09:52:55.792772
b50d1b59-84dc-4ed6-be6d-ee90dbf4dbb7	W:CARD-c47ff4de-8aa9-44a4-a622-4f0b1652398e	CUSTOMER_DEPOSITS:CARD-c47ff4de-8aa9-44a4-a622-4f0b1652398e	LIABILITY	\N	-100000.00	VND	t	\N	2026-12-04 05:34:38.294658	2026-12-04 05:34:38.294658
a0000000-0000-0000-0000-000000000001	W:alice	CUSTOMER_DEPOSITS:alice	LIABILITY	\N	-21000000.00	VND	t	Alice Personal Wallet Liability Account	2026-11-27 09:52:55.789713	2026-11-27 09:52:55.789713
07e61bb0-9fad-4129-b98a-9e0af4b1cb37	W:36e8a5fd-09b2-4398-b27f-cc6448b6036f	CUSTOMER_DEPOSITS:36e8a5fd-09b2-4398-b27f-cc6448b6036f	LIABILITY	\N	0.00	VND	t	\N	2026-12-03 14:56:13.209246	2026-12-03 14:56:13.209246
\.


--
-- Data for Name: ledger_postings; Type: TABLE DATA; Schema: public; Owner: ledger_app_user
--

COPY public.ledger_postings (id, journal_entry_id, account_id, side, amount, currency, description, created_at) FROM stdin;
e03437f3-9042-4612-9312-b255cc45e43d	9e3796be-69e8-4b1b-9020-c9c67d02b3a4	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	20000000.00	VND	\N	2026-11-26 10:40:08.707537
c8d51a5c-619f-4edb-a68e-0e42ba6c81e0	9e3796be-69e8-4b1b-9020-c9c67d02b3a4	b3524b79-092d-416d-8e7a-b1506da8796f	CREDIT	20000000.00	VND	\N	2026-11-26 10:40:08.707537
449d697c-0a1a-4b1f-bd8c-ac6c3051f9c0	379188c5-c675-40ba-bdb5-15cc4e00535d	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	2000000.00	VND	\N	2026-11-26 10:41:36.998732
5a0844f0-970b-473b-b356-b84f439f573a	379188c5-c675-40ba-bdb5-15cc4e00535d	b3524b79-092d-416d-8e7a-b1506da8796f	CREDIT	2000000.00	VND	\N	2026-11-26 10:41:36.998732
8fb64a25-011e-4215-8d21-a3fc5ae7ad08	f810ab53-6abd-4f09-a2af-bd32879a8e0e	b3524b79-092d-416d-8e7a-b1506da8796f	DEBIT	100000.00	VND	\N	2026-11-27 05:28:12.984582
a9d9bf98-3324-41b2-879d-3c7768ccf022	f810ab53-6abd-4f09-a2af-bd32879a8e0e	4fe4398e-3140-4bc1-8efd-6e17fadc3d7d	CREDIT	100000.00	VND	\N	2026-11-27 05:28:12.984582
ba8b13e1-34b1-440c-a419-1f563c6bd858	7687054f-d703-4fa1-80d4-dea9ecdac58a	b3524b79-092d-416d-8e7a-b1506da8796f	DEBIT	2000000.00	VND	\N	2026-11-27 05:52:57.992072
e274ec69-9e98-4b7b-83b0-774b41e8fe48	7687054f-d703-4fa1-80d4-dea9ecdac58a	4fe4398e-3140-4bc1-8efd-6e17fadc3d7d	CREDIT	2000000.00	VND	\N	2026-11-27 05:52:57.992072
d3a309bc-5872-4650-b385-32635974562c	2de0276d-6f27-48e2-9c12-f6c6fce4e8e5	4fe4398e-3140-4bc1-8efd-6e17fadc3d7d	DEBIT	2100000.00	VND	\N	2026-11-27 07:24:50.594358
deecc110-7c1a-44aa-8b90-26b4bea2874d	2de0276d-6f27-48e2-9c12-f6c6fce4e8e5	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	2100000.00	VND	\N	2026-11-27 07:24:50.594358
7ff2c74b-864b-4b8d-8682-6bff02762b2b	b8731aea-3b18-4a14-b5a4-c638eed90669	b3524b79-092d-416d-8e7a-b1506da8796f	DEBIT	34900000.00	VND	\N	2026-11-27 07:38:07.698775
8fd907b3-6181-42c2-856d-9b07f61918c7	b8731aea-3b18-4a14-b5a4-c638eed90669	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	34900000.00	VND	\N	2026-11-27 07:38:07.698775
a508bae9-3ebc-4a84-92e6-9732269923f6	e3c95654-3364-4074-892c-a2a4331f6992	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	50000000.00	VND	\N	2026-11-27 07:58:10.607404
2604233d-2943-4c05-b41e-b4d9cde11325	e3c95654-3364-4074-892c-a2a4331f6992	12dae33e-ad3a-4512-91af-9b147c13396f	CREDIT	50000000.00	VND	\N	2026-11-27 07:58:10.607404
7b7d020d-d7ef-4305-b372-b30c19e54e0b	69109527-c8ea-4048-b1b9-0a5b023c715a	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	200000000.00	VND	\N	2026-11-27 07:58:59.512115
aa73cf5f-498f-4e57-811e-b25298c5a1d1	69109527-c8ea-4048-b1b9-0a5b023c715a	12dae33e-ad3a-4512-91af-9b147c13396f	CREDIT	200000000.00	VND	\N	2026-11-27 07:58:59.512115
651ece1a-68fa-4063-ace1-7a32f6f0f956	cc599712-decf-44aa-afe1-581c5e32842d	12dae33e-ad3a-4512-91af-9b147c13396f	DEBIT	200000.00	VND	\N	2026-11-27 08:06:47.572787
12e545c9-802c-4b0d-883a-dd780ab7f3fd	cc599712-decf-44aa-afe1-581c5e32842d	50257a68-66ea-4406-81ee-8c2a98bd8f24	CREDIT	200000.00	VND	\N	2026-11-27 08:06:47.572787
426452cf-182a-4f4a-ab0b-9d55739397a9	319ec6d8-5d59-4a9a-8ca5-ce01a784846b	12dae33e-ad3a-4512-91af-9b147c13396f	DEBIT	20000000.00	VND	\N	2026-11-27 08:12:18.869057
58f4e0c8-8d46-4c8d-b2cd-509250cc1b80	319ec6d8-5d59-4a9a-8ca5-ce01a784846b	476bc95e-50aa-4d6a-a59b-93a0d3c5834f	CREDIT	20000000.00	VND	\N	2026-11-27 08:12:18.869057
e360b541-bf66-423e-a37e-64f92e6721fb	0e15e2f5-a119-4dd6-80d3-91f291b284ea	50257a68-66ea-4406-81ee-8c2a98bd8f24	DEBIT	100000.00	VND	\N	2026-11-28 01:55:08.406255
7dd8ce75-3f1d-4e55-a70c-998ab1da9405	0e15e2f5-a119-4dd6-80d3-91f291b284ea	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	100000.00	VND	\N	2026-11-28 01:55:08.406255
c758a0e4-c89d-48d4-951e-e669fa748495	7cdcfe69-61bf-48ce-a55c-e83c08a64826	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	200000000.00	VND	\N	2026-11-28 02:19:14.402717
8f6b9aa6-b2f0-4d39-a1b6-ab12ee503722	7cdcfe69-61bf-48ce-a55c-e83c08a64826	50257a68-66ea-4406-81ee-8c2a98bd8f24	CREDIT	200000000.00	VND	\N	2026-11-28 02:19:14.402717
28845f79-9529-4d17-948a-26dc20276eb9	8758e3a4-4976-4f58-8e93-1dc3adf237b4	12dae33e-ad3a-4512-91af-9b147c13396f	DEBIT	229703000.00	VND	\N	2026-11-28 02:43:41.61688
6330aac7-1a8d-474f-bd66-d4dc54d6dd9d	8758e3a4-4976-4f58-8e93-1dc3adf237b4	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	229703000.00	VND	\N	2026-11-28 02:43:41.61688
b250b770-e6d5-4a89-8ef5-926f19462678	8bca8ad1-e5c3-49b9-b940-328470780d93	50257a68-66ea-4406-81ee-8c2a98bd8f24	DEBIT	200100000.00	VND	\N	2026-11-28 02:43:45.62544
af2a7f75-9c83-4a51-bce6-94dbdf4b5c29	8bca8ad1-e5c3-49b9-b940-328470780d93	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	200100000.00	VND	\N	2026-11-28 02:43:45.62544
60b0ab27-6774-4979-9ef4-c6c2c2942b8a	57ca9888-e743-4043-b583-110314a68071	a0000000-0000-0000-0000-000000000001	DEBIT	2000000.00	VND	Debit Alice Wallet 2,000,000 VND	2026-11-28 07:12:19.353648
13a6760c-6206-47fe-a681-c9b98f47165d	57ca9888-e743-4043-b583-110314a68071	b0000000-0000-0000-0000-000000000002	CREDIT	2000000.00	VND	Credit Bob Wallet 2,000,000 VND	2026-11-28 07:12:19.353648
e4d7de15-d22d-411e-8293-9f7c992f1535	f877455f-25a6-4418-aeb7-4a487734755d	b0000000-0000-0000-0000-000000000002	DEBIT	2000000.00	VND	Reversal Debit Bob 2M	2026-11-28 07:12:19.512938
08fb7250-060c-48ab-a1af-25ebd309c56e	f877455f-25a6-4418-aeb7-4a487734755d	a0000000-0000-0000-0000-000000000001	CREDIT	2000000.00	VND	Reversal Credit Alice 2M	2026-11-28 07:12:19.512938
39aa6046-61d5-44b1-99dc-8f5156021530	8e5bc6fa-e162-4713-9d05-51846d121fb6	a0000000-0000-0000-0000-000000000001	DEBIT	100000.00	VND	Stress Debit Alice	2026-11-28 07:12:19.673663
d322904b-8ec0-4c4b-b51d-409af66ada15	8e5bc6fa-e162-4713-9d05-51846d121fb6	b0000000-0000-0000-0000-000000000002	CREDIT	100000.00	VND	Stress Credit Bob	2026-11-28 07:12:19.673663
8313ecc0-d1b4-4d44-9eec-c80c702553cd	b359731f-2c54-4b17-9208-f72ff0e0fd98	a0000000-0000-0000-0000-000000000001	DEBIT	200000.00	VND	Stress Debit Alice	2026-11-28 07:12:19.756715
dde70c12-574d-4135-b9d6-c68f1a62296f	b359731f-2c54-4b17-9208-f72ff0e0fd98	b0000000-0000-0000-0000-000000000002	CREDIT	200000.00	VND	Stress Credit Bob	2026-11-28 07:12:19.756715
82580250-477b-4a25-af9f-aea4e61c828d	f592728e-cfcc-40ed-9a3b-d7ef3116ccd5	a0000000-0000-0000-0000-000000000001	DEBIT	300000.00	VND	Stress Debit Alice	2026-11-28 07:12:19.84047
a426a74a-68ae-467e-a0b3-9bf682594101	f592728e-cfcc-40ed-9a3b-d7ef3116ccd5	b0000000-0000-0000-0000-000000000002	CREDIT	300000.00	VND	Stress Credit Bob	2026-11-28 07:12:19.84047
a7edcbb7-45f4-4d03-afc5-e1f9db242b0b	60ca5bba-e6d3-4135-a119-f05cfa00ecc9	a0000000-0000-0000-0000-000000000001	DEBIT	400000.00	VND	Stress Debit Alice	2026-11-28 07:12:19.918875
aff590d1-f23d-4ef1-a54e-90a619edc589	60ca5bba-e6d3-4135-a119-f05cfa00ecc9	b0000000-0000-0000-0000-000000000002	CREDIT	400000.00	VND	Stress Credit Bob	2026-11-28 07:12:19.918875
1e10a005-202a-4eea-8bb0-d1a3397cb169	8419c5ef-31be-4b6e-a4e4-bec9e924abfc	a0000000-0000-0000-0000-000000000001	DEBIT	500000.00	VND	Stress Debit Alice	2026-11-28 07:12:19.994326
ee0a7570-e8d0-486e-90db-35a616da4df3	8419c5ef-31be-4b6e-a4e4-bec9e924abfc	b0000000-0000-0000-0000-000000000002	CREDIT	500000.00	VND	Stress Credit Bob	2026-11-28 07:12:19.994326
5182cf66-b489-4019-9a13-238074d801af	84c92d03-121e-410a-939b-d07b2d3d1e9e	a0000000-0000-0000-0000-000000000001	DEBIT	600000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.094841
fc504079-44eb-442d-a7e1-b38baea91891	84c92d03-121e-410a-939b-d07b2d3d1e9e	b0000000-0000-0000-0000-000000000002	CREDIT	600000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.094841
12b66687-1799-4bc8-b3d1-36616bcc4fa7	6c7b8163-e1d3-46ea-b3cb-0c0873c70108	a0000000-0000-0000-0000-000000000001	DEBIT	700000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.188181
8ac822cd-aff1-4ba8-8091-00ab59b490c8	6c7b8163-e1d3-46ea-b3cb-0c0873c70108	b0000000-0000-0000-0000-000000000002	CREDIT	700000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.188181
691f4504-1ed1-4ce1-b86e-ac435056e1a6	fece82a1-b434-4ea7-983a-36244148c2be	a0000000-0000-0000-0000-000000000001	DEBIT	800000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.282109
c570576a-b56a-4428-a27b-d38379bd18da	fece82a1-b434-4ea7-983a-36244148c2be	b0000000-0000-0000-0000-000000000002	CREDIT	800000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.282109
7e1bfa74-2ca1-4ae8-9027-b6e695d08141	80118549-b273-4f84-b1ef-398066306ef0	a0000000-0000-0000-0000-000000000001	DEBIT	900000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.372313
d350b50e-ee8a-45cf-a1e6-97d90f679a58	80118549-b273-4f84-b1ef-398066306ef0	b0000000-0000-0000-0000-000000000002	CREDIT	900000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.372313
fd103987-d7d8-4302-b0d0-31ace66c753b	e7f672ad-7b7f-44d6-b897-82225568a306	a0000000-0000-0000-0000-000000000001	DEBIT	1000000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.450815
03ee22e3-d103-4b11-8918-7273dc841536	e7f672ad-7b7f-44d6-b897-82225568a306	b0000000-0000-0000-0000-000000000002	CREDIT	1000000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.450815
d2c0bbd9-d8fa-483a-8357-1068fd8a491f	69a86a3a-20e4-4344-834a-09c469f41a45	a0000000-0000-0000-0000-000000000001	DEBIT	1100000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.538338
1e60b308-dc90-426f-89b2-97184640e1b6	69a86a3a-20e4-4344-834a-09c469f41a45	b0000000-0000-0000-0000-000000000002	CREDIT	1100000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.538338
6e2d30cb-ced4-492c-96f0-c11017f68c81	1363d035-b4a7-48a4-8e9e-7f8b70113cb4	a0000000-0000-0000-0000-000000000001	DEBIT	1200000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.631287
68eaa6ab-9f56-43db-a920-df5534ec9210	1363d035-b4a7-48a4-8e9e-7f8b70113cb4	b0000000-0000-0000-0000-000000000002	CREDIT	1200000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.631287
7fb767e0-1c60-494f-82d2-7be4abb9db7e	f552f4f7-99cd-49e9-b0bd-3f520e5ed9f3	a0000000-0000-0000-0000-000000000001	DEBIT	1300000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.722719
5c7e3100-b0f3-4a75-8dbf-bfe0ac90d47a	f552f4f7-99cd-49e9-b0bd-3f520e5ed9f3	b0000000-0000-0000-0000-000000000002	CREDIT	1300000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.722719
2f72868e-27b7-4feb-96a4-6b2ba748a3e0	7dd90179-16bd-4b20-80c8-570247a78868	a0000000-0000-0000-0000-000000000001	DEBIT	1400000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.82327
284afb67-b541-40b7-a988-5acd9ca6b0ec	7dd90179-16bd-4b20-80c8-570247a78868	b0000000-0000-0000-0000-000000000002	CREDIT	1400000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.82327
15df8ca4-b584-4567-b96e-710ed0d79120	2c3b359c-e049-45fb-9ba2-5a4106aed018	a0000000-0000-0000-0000-000000000001	DEBIT	1500000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.910823
89debe0e-87a9-436a-add1-306466e251a4	2c3b359c-e049-45fb-9ba2-5a4106aed018	b0000000-0000-0000-0000-000000000002	CREDIT	1500000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.910823
2ebcca65-c427-4d0e-8846-b6b0665047c5	c775bf51-2f8d-4219-9fd0-cda66398eef5	a0000000-0000-0000-0000-000000000001	DEBIT	1600000.00	VND	Stress Debit Alice	2026-11-28 07:12:20.985311
96e9085d-355d-4ac4-ada8-840be28e1f58	c775bf51-2f8d-4219-9fd0-cda66398eef5	b0000000-0000-0000-0000-000000000002	CREDIT	1600000.00	VND	Stress Credit Bob	2026-11-28 07:12:20.985311
81e978ce-8797-493e-a8fb-7addb82c54f4	4d9251b4-1329-4de1-9d23-2a7a4f1dd2f3	a0000000-0000-0000-0000-000000000001	DEBIT	1700000.00	VND	Stress Debit Alice	2026-11-28 07:12:21.082984
40e89535-fd95-48bf-9f29-0c4202c5e6ed	4d9251b4-1329-4de1-9d23-2a7a4f1dd2f3	b0000000-0000-0000-0000-000000000002	CREDIT	1700000.00	VND	Stress Credit Bob	2026-11-28 07:12:21.082984
76044db8-d0ac-427e-a8ea-994355d9409e	1142c36e-d11d-49d2-8ec4-b8b6618e1aab	a0000000-0000-0000-0000-000000000001	DEBIT	1800000.00	VND	Stress Debit Alice	2026-11-28 07:12:21.168257
06e9635c-f25c-4d79-9077-2b4f0bf486cf	1142c36e-d11d-49d2-8ec4-b8b6618e1aab	b0000000-0000-0000-0000-000000000002	CREDIT	1800000.00	VND	Stress Credit Bob	2026-11-28 07:12:21.168257
433a6e16-98a7-4355-b13f-e77003acd33c	55ba3a58-e673-4fbe-8705-38da804efae9	a0000000-0000-0000-0000-000000000001	DEBIT	1900000.00	VND	Stress Debit Alice	2026-11-28 07:12:21.265644
76bbf4df-7302-498d-a86f-268fca98f2b6	55ba3a58-e673-4fbe-8705-38da804efae9	b0000000-0000-0000-0000-000000000002	CREDIT	1900000.00	VND	Stress Credit Bob	2026-11-28 07:12:21.265644
4b0f27f3-1fae-4379-bc0e-6cb33c1a7b55	97e0382f-b449-4e6b-8d59-770fbefa6042	a0000000-0000-0000-0000-000000000001	DEBIT	2000000.00	VND	Stress Debit Alice	2026-11-28 07:12:21.353124
eadc21af-c3af-4fde-b40b-48c08d314cdf	97e0382f-b449-4e6b-8d59-770fbefa6042	b0000000-0000-0000-0000-000000000002	CREDIT	2000000.00	VND	Stress Credit Bob	2026-11-28 07:12:21.353124
27dd558f-5c6e-47ac-bd37-a2d752377422	341d410f-5bf6-4c93-aac9-765697ebd17c	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	10000000.00	VND	\N	2026-11-28 07:30:41.221615
9bd30e8f-0abf-47c3-b65a-90679dc44a53	341d410f-5bf6-4c93-aac9-765697ebd17c	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	10000000.00	VND	\N	2026-11-28 07:30:41.221615
a835e052-2dc7-41ce-93d6-1b9745c27732	5d662c6b-08f4-431f-bf27-4b4f7d85f015	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	60000000.00	VND	\N	2026-11-28 07:38:02.815857
0df7b45c-a1ce-460b-af89-7ce7ef09d1a7	5d662c6b-08f4-431f-bf27-4b4f7d85f015	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	60000000.00	VND	\N	2026-11-28 07:38:02.815857
5f754b0d-b9cd-4206-a19b-17cd722f40b9	e6541784-7d7e-4200-9b4c-2f31e4924b4f	476bc95e-50aa-4d6a-a59b-93a0d3c5834f	DEBIT	1000000.00	VND	\N	2026-11-28 08:00:09.609219
1f441e23-252f-4412-93e0-19abc799cb19	e6541784-7d7e-4200-9b4c-2f31e4924b4f	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	1000000.00	VND	\N	2026-11-28 08:00:09.609219
34dc1210-5cee-48db-82c5-a2650ab31f5b	de7c8f79-abdf-4131-b134-2ecdd9dde539	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	50000000.00	VND	\N	2026-11-28 12:37:43.173847
1d02d5d6-c01a-45dc-9592-6cd88167cf59	de7c8f79-abdf-4131-b134-2ecdd9dde539	817a95b7-f606-48fc-815d-fcd92d476e1e	CREDIT	50000000.00	VND	\N	2026-11-28 12:37:43.173847
76230196-856c-4d6b-adff-bf9d4ea18061	b000cd8d-b80f-4ac5-908b-6c9ab1aaf40c	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	50000000.00	VND	\N	2026-11-28 12:37:59.272133
1a3724e8-ad4d-4745-945c-d54efa73d8d0	b000cd8d-b80f-4ac5-908b-6c9ab1aaf40c	817a95b7-f606-48fc-815d-fcd92d476e1e	CREDIT	50000000.00	VND	\N	2026-11-28 12:37:59.272133
6504dc98-19ae-47a8-9fe7-f67eb0299195	a1d9da7c-8627-46c2-b816-a4ee633e711a	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-11-28 13:01:56.735401
cef542ba-26fa-4fd1-a23f-be9321e0a46e	a1d9da7c-8627-46c2-b816-a4ee633e711a	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-11-28 13:01:56.735401
c042324f-9da7-46d8-b580-0ee6d74d73ec	b557ec4e-3347-480f-b7b8-8f536e2fb30c	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-11-28 13:16:28.833807
68176369-05a6-4a6e-bfd2-6221ede510df	b557ec4e-3347-480f-b7b8-8f536e2fb30c	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-11-28 13:16:28.833807
958d8673-4f02-4d65-b8a7-a5f3963e0474	5298c453-68b7-4e1a-b713-46e531b7f734	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-11-28 13:18:24.453966
3b63ddfc-7f36-4cf0-be23-1ca1b790b468	5298c453-68b7-4e1a-b713-46e531b7f734	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-11-28 13:18:24.453966
fecdd435-0a95-4342-948c-4743763d6e2a	9f621a08-2c6f-4934-ba6f-e9fae6542016	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	500000.00	VND	\N	2026-11-28 18:24:40.132152
a8954b70-2982-46ea-9c23-5fd963dc8975	9f621a08-2c6f-4934-ba6f-e9fae6542016	6587e488-e06b-4325-932b-103384c2222b	CREDIT	500000.00	VND	\N	2026-11-28 18:24:40.132152
a15fd3d4-bcd2-4ef7-8fd9-31f0d3871ba1	591dd12f-f593-4d36-bfc3-4ecf47281e81	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	1000000.00	VND	\N	2026-11-28 19:08:53.331496
5ccfe9c9-fb13-4e37-9bd6-0f30ffc5377b	591dd12f-f593-4d36-bfc3-4ecf47281e81	6587e488-e06b-4325-932b-103384c2222b	CREDIT	1000000.00	VND	\N	2026-11-28 19:08:53.331496
a29da877-1175-4ce0-a802-e5a28a95aebc	583649fa-0ec7-4c37-bf21-18f873b0ecac	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-11-30 00:28:48.151716
3bedafc8-ff93-4ccf-a93e-a5ca2c8f2d5a	583649fa-0ec7-4c37-bf21-18f873b0ecac	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-11-30 00:28:48.151716
7ff45284-c708-4617-95cc-d3fbfcf9438d	5a1d1648-016a-4391-8710-9abafd89e1c5	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-11-30 00:31:15.502205
bda7d799-ce05-417d-8c7a-9d5d19ded36a	5a1d1648-016a-4391-8710-9abafd89e1c5	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-11-30 00:31:15.502205
747bdd81-d074-4073-94ff-98559adbc288	d9e32283-61e1-4d84-909a-5a1b7ff885dc	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 00:49:03.579465
ed06e68e-1b19-4264-9480-c5b22b68aaa0	d9e32283-61e1-4d84-909a-5a1b7ff885dc	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 00:49:03.579465
bfe7bb48-61d5-42a4-a50b-5ce982337cfc	b17a5db3-39f5-402c-972c-1a79081a4f4d	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 00:49:04.32665
9341444f-4ebf-48f3-987f-b0b7226c8f16	b17a5db3-39f5-402c-972c-1a79081a4f4d	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 00:49:04.32665
4d9831f9-a317-4b41-9131-db23bb7a789c	2bee8d09-611f-499c-bc2b-d0dddd6cc0d0	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 00:49:04.392473
3e2fe63b-9ffe-4abd-b0fb-773aa699fcd7	2bee8d09-611f-499c-bc2b-d0dddd6cc0d0	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 00:49:04.392473
cd5db6d2-1def-40a2-af56-9ec686a59dbb	0883f88e-1211-4d83-85db-4b2bbfd0c6b5	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 00:54:05.313261
819b8d82-2d4f-4152-a029-5a876be0fd3b	0883f88e-1211-4d83-85db-4b2bbfd0c6b5	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 00:54:05.313261
55ab17d7-b50c-4ae8-89de-e2c939bc2e27	09ca3a86-19ee-46bc-b41e-970e00a9c365	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 00:54:05.34477
5b2b660d-809b-4e35-b2a0-53b263bb123e	09ca3a86-19ee-46bc-b41e-970e00a9c365	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 00:54:05.34477
aa3b8adc-6af4-44c8-9cab-884fd6ec57af	50bdad88-e41b-4a09-9544-cff4dbf01cd8	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 00:54:05.84904
82332c2e-132b-428f-9e56-406c3e34a702	50bdad88-e41b-4a09-9544-cff4dbf01cd8	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 00:54:05.84904
572465de-b284-44c9-a31d-b06cd9e8f182	ba712bb1-4156-47b8-b63a-f09dec27c59b	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 01:18:42.970409
86b15c94-b6fe-4830-b52a-caf8e3ae5309	ba712bb1-4156-47b8-b63a-f09dec27c59b	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 01:18:42.970409
19a51d54-ecb4-4822-9dae-574a46d6ab35	7e0a22c0-7516-4495-b302-73a8177409a4	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 01:18:44.260014
fb8fab9a-4f5f-4bcc-b66d-e166ba90e982	7e0a22c0-7516-4495-b302-73a8177409a4	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 01:18:44.260014
41020e61-4a26-4a43-b4fe-fd53ab4871e2	bcce56a7-d4f4-4b02-a530-659e13ed8b62	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 01:18:44.331353
28ec9c97-73d9-46d7-82c8-c5032a7014c5	bcce56a7-d4f4-4b02-a530-659e13ed8b62	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 01:18:44.331353
a86f7c45-dc35-44e1-b973-3ee52b9375d1	2ae57f1b-36c5-49ad-abb1-51fac849dd9a	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 01:19:23.754273
f2830884-ab80-46c9-a28c-4defc6760097	2ae57f1b-36c5-49ad-abb1-51fac849dd9a	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 01:19:23.754273
20af94dc-f6a5-40df-868e-238fe4795256	a8b7f181-2c08-4df4-ba3f-7352ccb9b066	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 01:19:23.832822
5642149f-3452-44f5-af44-b82633d43458	a8b7f181-2c08-4df4-ba3f-7352ccb9b066	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 01:19:23.832822
3af1fa25-6ebc-4ff4-9822-6ebcdc6f558f	0e428b69-fe63-4582-ab17-41ef9e08b163	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 01:19:24.265395
21ef9ce3-e7d8-462b-b9e0-cbcf8b2eeb32	0e428b69-fe63-4582-ab17-41ef9e08b163	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 01:19:24.265395
b9b22829-b94f-413e-8256-24419b22734a	2ff66528-2702-4cc4-b72c-8da53c8d0ff8	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	2000000.00	VND	\N	2026-11-30 03:00:41.386697
0f48cccf-9851-450a-8d0e-79fb0083e298	2ff66528-2702-4cc4-b72c-8da53c8d0ff8	6587e488-e06b-4325-932b-103384c2222b	CREDIT	2000000.00	VND	\N	2026-11-30 03:00:41.386697
81977a0a-e002-45d1-8876-e404dca8bce1	94451986-aa0c-41a6-9796-1a57be9b01cd	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 06:03:02.129235
9e2d7eff-3ec8-4d97-99f0-151fd12ce489	94451986-aa0c-41a6-9796-1a57be9b01cd	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 06:03:02.129235
e45150b9-0fb6-42f0-a475-cd3f045f11e3	bf0a1f14-4321-4fb9-b67d-775ba8591a37	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 06:03:02.861546
6880d390-73ee-47d6-a8c5-dcfab81b1b21	bf0a1f14-4321-4fb9-b67d-775ba8591a37	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 06:03:02.861546
876cea9d-c9cd-44e3-add7-d9acdbea16d3	9e9cefbf-b998-4e3f-b8f5-9d03e0aaaea3	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 06:03:02.937565
03d9ea9e-2a14-43f4-83e9-404b360c93a1	9e9cefbf-b998-4e3f-b8f5-9d03e0aaaea3	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 06:03:02.937565
bfbb24c2-cd75-4b05-8caf-cf940181b206	5fd16919-9d3d-497e-8d6b-c738a52b2209	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 06:03:38.641294
64c8c78c-8121-4434-89b1-1a8394b2f311	5fd16919-9d3d-497e-8d6b-c738a52b2209	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 06:03:38.641294
ba409f35-1b12-474f-a558-f77e4feaa4fd	a56c5340-ac18-4de7-a627-c0c9dd617f28	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 06:03:39.226775
1aa65f4c-0be1-4b48-aff4-48d2611dd0af	a56c5340-ac18-4de7-a627-c0c9dd617f28	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 06:03:39.226775
06d4e6c4-5a00-425a-ac71-b33fe5cdd018	00cf01df-e502-45b4-bd05-147f676468df	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 06:03:41.288009
704f26d7-6808-4ab0-9f09-9d23c6b26779	00cf01df-e502-45b4-bd05-147f676468df	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 06:03:41.288009
da9286b2-d9b1-4435-bf5a-f6eaab145508	fa719ff2-b659-4c7a-80c1-7e0336a7ae5a	9ce3b4ce-2291-43c7-bc9d-cf2bdb3ffe63	DEBIT	100000.00	VND	\N	2026-11-30 06:17:49.817632
65359a9d-ac50-43e9-84c1-337204e80d7c	fa719ff2-b659-4c7a-80c1-7e0336a7ae5a	62ad0d0d-9949-437b-8e8b-00216d7ef3a1	CREDIT	100000.00	VND	\N	2026-11-30 06:17:49.817632
815156b2-8488-4e96-b809-a726ea1ba115	52759b53-b62b-4d7c-b449-7787c5760a27	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-11-30 06:20:23.340131
bee8568c-3854-4cef-aebb-cc1b1ef6aede	52759b53-b62b-4d7c-b449-7787c5760a27	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-11-30 06:20:23.340131
405f7238-ca1c-4578-890f-88e8f5c95b8a	c8e0b3db-167c-4bd8-9eda-632c2f810dd6	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-11-30 06:20:23.859556
d9a68561-5dad-4fa7-b81f-4ef2777007c2	c8e0b3db-167c-4bd8-9eda-632c2f810dd6	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-11-30 06:20:23.859556
c055733f-c5a6-4162-a369-5b289618cf28	c3477f1c-81bb-4c84-a30a-457d2b4b0ee6	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-11-30 06:20:24.378082
a85df19e-a4f4-4be6-8c7d-c0875990bd6e	c3477f1c-81bb-4c84-a30a-457d2b4b0ee6	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-11-30 06:20:24.378082
c75ad2cd-fca7-4d7d-ba8c-1fe7d665ebc2	1855bdd0-7176-458b-9a5e-01f942b145a4	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	5000000.00	VND	\N	2026-11-30 06:40:43.818721
2b1ab467-ad35-4d6a-8cc0-093533819aed	1855bdd0-7176-458b-9a5e-01f942b145a4	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	5000000.00	VND	\N	2026-11-30 06:40:43.818721
01304e11-b0b8-4e9f-8b64-7ef0f995eea5	847366cb-4e00-4e7b-99ed-b830f86d0667	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	80000000.00	VND	\N	2026-11-30 06:40:44.299992
0feb587a-0218-4d8e-99bb-3d90be316689	847366cb-4e00-4e7b-99ed-b830f86d0667	6587e488-e06b-4325-932b-103384c2222b	CREDIT	80000000.00	VND	\N	2026-11-30 06:40:44.299992
a9f2a0e9-6e32-4c43-b1ff-923c6b98da43	daaff067-c0e3-41e1-bf37-e6b30f6d1e6f	6587e488-e06b-4325-932b-103384c2222b	DEBIT	100000.00	VND	\N	2026-11-30 06:40:46.581303
4907e8d8-00d4-4eab-9df9-e9c72bde084f	daaff067-c0e3-41e1-bf37-e6b30f6d1e6f	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	100000.00	VND	\N	2026-11-30 06:40:46.581303
8b3fa731-9363-4054-9d4b-f4d7a233ae41	9c2860a9-8eb4-4db2-9050-516eb19e2e5e	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	500000.00	VND	\N	2026-11-30 06:42:28.135962
1b7ed249-189d-498c-9fec-df261a9d90ca	9c2860a9-8eb4-4db2-9050-516eb19e2e5e	9234c1f5-2c6f-4feb-8bbe-366825714516	CREDIT	500000.00	VND	\N	2026-11-30 06:42:28.135962
c5dc9581-6f70-4275-8592-76fb9cb2d428	5ea08b58-a79b-467f-ba05-38c369d1c3ba	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-11-30 06:53:35.253043
61c775d7-8bd6-452e-9d9f-7720a23c95b1	5ea08b58-a79b-467f-ba05-38c369d1c3ba	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-11-30 06:53:35.253043
7302e90b-04a3-4892-969b-ca4ea31b7d23	855be75f-b2da-4d5c-a9b1-9710c1e48055	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	20000000.00	VND	\N	2026-11-30 07:00:12.091603
b9202dcd-c8d0-48ca-9cf7-ce678fad1c51	855be75f-b2da-4d5c-a9b1-9710c1e48055	6587e488-e06b-4325-932b-103384c2222b	CREDIT	20000000.00	VND	\N	2026-11-30 07:00:12.091603
f0caed63-7c94-4264-a4c9-4f4370a91b73	36ab8994-6bf4-4e7a-9ad8-be0ce9a1b8f4	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	200000000.00	VND	\N	2026-11-30 07:06:58.949206
8c0ccce0-0499-4311-95de-526f7fb8cfb5	36ab8994-6bf4-4e7a-9ad8-be0ce9a1b8f4	817a95b7-f606-48fc-815d-fcd92d476e1e	CREDIT	200000000.00	VND	\N	2026-11-30 07:06:58.949206
3df24e99-b636-46bf-acc2-5fdd61f77e4c	52fd63a2-65ee-47eb-a952-e5b0cb5b7e09	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	20000000.00	VND	\N	2026-12-01 17:34:10.466708
e53e84f7-05ae-4d60-ae69-40c5a554061c	52fd63a2-65ee-47eb-a952-e5b0cb5b7e09	6587e488-e06b-4325-932b-103384c2222b	CREDIT	20000000.00	VND	\N	2026-12-01 17:34:10.466708
2eff9781-08d9-4653-98b6-51906c82f2a6	f0bb25f5-ef7a-4918-bef8-c49c98e31791	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	5000000.00	VND	\N	2026-12-01 18:09:19.899274
2ba330e1-0c47-4e94-b0a5-5c3565d071ad	f0bb25f5-ef7a-4918-bef8-c49c98e31791	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	5000000.00	VND	\N	2026-12-01 18:09:19.899274
712c2b08-2a4b-4a81-969f-6e35b7331f6a	c55326b9-8219-4b99-bb19-d38baa29c1d2	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	80000000.00	VND	\N	2026-12-01 18:09:20.228909
4fd400d8-86fa-4c07-a507-92de407f767e	c55326b9-8219-4b99-bb19-d38baa29c1d2	6587e488-e06b-4325-932b-103384c2222b	CREDIT	80000000.00	VND	\N	2026-12-01 18:09:20.228909
c87234ae-ae19-4938-856d-f52aac758332	4f4e3ca3-6368-408f-9cb6-f51d11e1e1e3	6587e488-e06b-4325-932b-103384c2222b	DEBIT	100000.00	VND	\N	2026-12-01 18:09:21.780598
cf670164-9004-4a09-9abb-aa970c679d42	4f4e3ca3-6368-408f-9cb6-f51d11e1e1e3	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	100000.00	VND	\N	2026-12-01 18:09:21.780598
69a37fdd-51cc-4238-b7e9-3061cacc5638	e006c8af-f19c-4980-98f2-cc3ead1a944f	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-12-01 18:16:25.71233
67618faf-4a7d-4142-ac83-c65cdd520b20	e006c8af-f19c-4980-98f2-cc3ead1a944f	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-12-01 18:16:25.71233
ccfd5a7f-d36a-4f0b-9423-0d9651ab2594	72b8e368-a200-401d-ab75-13af901be8cc	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-12-01 18:16:26.222254
2d3dbe36-00ed-423a-a723-643cacd3e5ba	72b8e368-a200-401d-ab75-13af901be8cc	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-12-01 18:16:26.222254
35533de4-8a71-4162-ae34-dd03e913ba75	8818602b-ac6e-4d9e-bcbf-70587ae8a5a0	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-12-01 18:16:26.760832
ba171703-1a99-4222-b29a-25b636da1596	8818602b-ac6e-4d9e-bcbf-70587ae8a5a0	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-12-01 18:16:26.760832
e3d720e0-33b0-49c2-a10d-c1ec20764a38	bb3631e0-af76-46e6-8532-20b664ab18b7	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-12-01 18:18:41.090332
1669ef17-65f4-4ce0-a0dc-80a306bf7d25	bb3631e0-af76-46e6-8532-20b664ab18b7	817a95b7-f606-48fc-815d-fcd92d476e1e	CREDIT	15000000.00	VND	\N	2026-12-01 18:18:41.090332
6b99ca16-a0e9-4599-a80f-2390f9a01af3	7f26d718-dcd0-4b7c-9490-fdfd473e8e2e	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-12-01 18:19:01.670661
5df29d40-5f6b-4834-b714-6ce7a81f1c72	7f26d718-dcd0-4b7c-9490-fdfd473e8e2e	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-12-01 18:19:01.670661
a9315756-8ead-46f5-8067-a21b46fdca4c	0494711d-d74b-4586-8873-858fcbc72e39	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-12-01 18:19:01.725361
92e2c2de-e3e7-4097-ab91-db61d137b77c	0494711d-d74b-4586-8873-858fcbc72e39	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-12-01 18:19:01.725361
cd8b8b75-b691-4e33-a5a4-3482beb6241f	42a1f093-3867-4e70-8770-4550f486cbb9	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-12-01 18:19:02.245059
61782786-9b3b-42da-8115-d52019673fbe	42a1f093-3867-4e70-8770-4550f486cbb9	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-12-01 18:19:02.245059
70d87d93-a066-4d7f-b1aa-a6257ac3a73e	e4a10634-d9c8-45a2-a043-91d0641f536a	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	5000000.00	VND	\N	2026-12-01 18:25:49.532097
812d14a8-3ad9-428e-bed6-c9d49c1b2493	e4a10634-d9c8-45a2-a043-91d0641f536a	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	5000000.00	VND	\N	2026-12-01 18:25:49.532097
06a574e0-02bb-44cd-8e85-dfe6f047b856	f11fc8f9-568d-4bf3-8100-7d6987533db0	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	80000000.00	VND	\N	2026-12-01 18:25:49.737241
88782e2f-ab4c-474b-9aa4-5ccb0b5e9bf9	f11fc8f9-568d-4bf3-8100-7d6987533db0	6587e488-e06b-4325-932b-103384c2222b	CREDIT	80000000.00	VND	\N	2026-12-01 18:25:49.737241
9e6ae07f-7e67-4ab9-9ad2-9865ef245a85	fdda6ffc-af5b-4abf-9d1d-42f71a977be7	6587e488-e06b-4325-932b-103384c2222b	DEBIT	100000.00	VND	\N	2026-12-01 18:25:50.572566
473b69d3-38a1-441e-9dac-f60642fbb97c	fdda6ffc-af5b-4abf-9d1d-42f71a977be7	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	100000.00	VND	\N	2026-12-01 18:25:50.572566
c1176859-3b72-47e8-a25f-97bbafbed19c	064dc2c3-623e-43b3-821f-b9a0bd6a3b1d	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	5000000.00	VND	\N	2026-12-01 18:32:17.861497
19a8d5f0-cda9-4d3d-b0d2-d901d1455c6c	064dc2c3-623e-43b3-821f-b9a0bd6a3b1d	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	5000000.00	VND	\N	2026-12-01 18:32:17.861497
9458fd4e-f271-47a6-919d-61bd292c44d4	7386b563-0c39-4c62-8979-bd3a0d8c54e6	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	80000000.00	VND	\N	2026-12-01 18:32:18.112276
f324f16e-6faa-480f-889b-5a5d2643948a	7386b563-0c39-4c62-8979-bd3a0d8c54e6	6587e488-e06b-4325-932b-103384c2222b	CREDIT	80000000.00	VND	\N	2026-12-01 18:32:18.112276
e7be9735-3415-4381-8c81-53c5c77b6491	956e20b0-af07-400c-914f-d205acf3d7c4	6587e488-e06b-4325-932b-103384c2222b	DEBIT	100000.00	VND	\N	2026-12-01 18:32:19.387607
208b2bea-1f4f-4f68-90c7-27d2d43133f1	956e20b0-af07-400c-914f-d205acf3d7c4	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	100000.00	VND	\N	2026-12-01 18:32:19.387607
c8a6502a-c897-42ec-a35d-eee931600326	294682fb-aba8-4a37-acc9-941fb48bbf92	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	1000005.00	VND	\N	2026-12-02 16:54:39.778154
50b82837-c6f8-4daa-8637-c7c7020e9940	294682fb-aba8-4a37-acc9-941fb48bbf92	6587e488-e06b-4325-932b-103384c2222b	CREDIT	1000005.00	VND	\N	2026-12-02 16:54:39.778154
25110d2e-b5b2-415b-8892-bf443e102c81	f0d7c463-87ff-4ff1-b447-2703ba563fd7	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	20000000.00	VND	\N	2026-12-03 11:57:17.673641
0aa620d3-a8a9-413f-bc3a-5e15d141846e	f0d7c463-87ff-4ff1-b447-2703ba563fd7	6587e488-e06b-4325-932b-103384c2222b	CREDIT	20000000.00	VND	\N	2026-12-03 11:57:17.673641
65c5de6b-2db0-4266-a2bd-d5e58ce0128a	c8aa9769-5903-4538-ad37-c941effab7d6	e0000000-0000-0000-0000-000000000003	DEBIT	2000000.00	VND	\N	2026-12-03 12:46:28.731764
f609c146-34ac-455c-9ac5-20755de3ed07	c8aa9769-5903-4538-ad37-c941effab7d6	c4cc8e34-6cc3-42ff-bb74-bdc23bb26509	CREDIT	2000000.00	VND	\N	2026-12-03 12:46:28.731764
74d63f2d-0201-4035-a1f9-59a1de5ca1f6	3005b529-4d97-4223-a9bc-fdf629455158	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	20000000.00	VND	\N	2026-12-03 14:56:13.209246
45f487c4-e3f0-4bde-8fb8-f1911088ca98	3005b529-4d97-4223-a9bc-fdf629455158	07e61bb0-9fad-4129-b98a-9e0af4b1cb37	CREDIT	20000000.00	VND	\N	2026-12-03 14:56:13.209246
efc23df1-4e45-44ce-8d4d-d66755be98b4	e9174e2d-65af-4244-b906-d21ae41cfdd5	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	20000000.00	VND	\N	2026-12-03 15:03:04.647191
32fe185d-cd2c-43aa-b286-545190396584	e9174e2d-65af-4244-b906-d21ae41cfdd5	6587e488-e06b-4325-932b-103384c2222b	CREDIT	20000000.00	VND	\N	2026-12-03 15:03:04.647191
e785e918-ada1-455f-bc9e-64c6f79ee435	25e2e331-04cd-4613-a2be-90d3e1d82d26	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	20000000.00	VND	\N	2026-12-03 17:22:46.130678
45b4f4c1-1e19-475f-a1fb-b4be96b3f6b8	25e2e331-04cd-4613-a2be-90d3e1d82d26	07e61bb0-9fad-4129-b98a-9e0af4b1cb37	CREDIT	20000000.00	VND	\N	2026-12-03 17:22:46.130678
c265c8c8-3a66-4bb4-ad43-6907f11e7362	7c4ba569-ed69-4546-82f0-aee2a2eae0fe	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	2000000.00	VND	\N	2026-12-03 17:28:14.460459
09e9508a-7948-406f-9e84-a9df368c80e6	7c4ba569-ed69-4546-82f0-aee2a2eae0fe	07e61bb0-9fad-4129-b98a-9e0af4b1cb37	CREDIT	2000000.00	VND	\N	2026-12-03 17:28:14.460459
cccf7d93-7f9e-4a43-ba8f-6e3ca67f531f	4476f057-fdac-40f2-ab4d-82ddb6b8d5ca	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	2000000.00	VND	\N	2026-12-03 17:50:39.930506
75a8dc1d-7908-45d7-befe-e87edebde2db	4476f057-fdac-40f2-ab4d-82ddb6b8d5ca	07e61bb0-9fad-4129-b98a-9e0af4b1cb37	CREDIT	2000000.00	VND	\N	2026-12-03 17:50:39.930506
e2218ff8-ba2b-475a-bdb6-efef43a342d1	bcadac7c-291d-4c2c-9312-7e52560a5a96	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-03 18:31:07.165896
436262f2-caca-4a87-8b02-e6586456a0ac	bcadac7c-291d-4c2c-9312-7e52560a5a96	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-03 18:31:07.165896
a30e7c12-ccb1-4e45-a621-4725fbc89733	46853bc7-9d1a-4f01-9a6b-fef98c5cd8aa	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-03 18:31:08.864074
39cc566c-c520-4fa9-bc58-73d90be037cf	46853bc7-9d1a-4f01-9a6b-fef98c5cd8aa	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-03 18:31:08.864074
d95c7a68-f1ef-431e-b6c2-115d4b5416c3	7c1be95d-819d-42f6-806b-f6b888ed2dad	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-03 18:31:08.92906
8e3874e4-9bb6-4a66-9cf3-b263b7393792	7c1be95d-819d-42f6-806b-f6b888ed2dad	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-03 18:31:08.92906
84fd6172-bbd2-4380-8424-7d03919280e5	2c8fd210-3f2a-4ecb-949a-17507199b7cb	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-03 18:31:09.918182
872578e3-b084-4952-82b1-4b723e3ed39d	2c8fd210-3f2a-4ecb-949a-17507199b7cb	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-03 18:31:09.918182
b87e0f01-f0b5-47d0-8b99-d31f54e108d5	6a6bba29-373c-40ac-8880-841de5c85bea	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-03 18:31:12.943608
8febc29f-ecfb-4516-970d-efc4b28e9c06	6a6bba29-373c-40ac-8880-841de5c85bea	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-03 18:31:12.943608
1a82e8a4-5b2a-4ed3-bf90-2434ae014b79	6c72160d-1f53-4862-88fc-f0d2db16338b	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-03 18:31:12.993969
538f3095-1da6-4738-a419-43425c6e73fd	6c72160d-1f53-4862-88fc-f0d2db16338b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-03 18:31:12.993969
59fc4244-1972-4a34-9a2f-bacdc1f748b6	b4c47837-d5af-4efa-bc84-161db46ab24f	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 04:36:22.35125
b110e69d-9546-406c-9361-ab8c7a7edc69	b4c47837-d5af-4efa-bc84-161db46ab24f	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 04:36:22.35125
26b2beb3-208d-4791-90c9-a1436366661a	fdc1c827-1459-40d2-8ff9-425d9d039ce1	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 04:36:26.51732
d1b0c0ee-5039-4593-857a-2f7b7d9ddfb4	fdc1c827-1459-40d2-8ff9-425d9d039ce1	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 04:36:26.51732
603cabcf-6dba-427c-8c8b-e712ceb5aa8d	fa57e3ce-200d-466e-abbb-81580ac86e7a	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 04:36:26.563333
ce6100b7-3ed8-4c55-ad42-d30d9a89edcc	fa57e3ce-200d-466e-abbb-81580ac86e7a	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 04:36:26.563333
b155091a-80fc-4555-9016-ee4743e2f75b	c0bab4bc-3370-4173-bb18-dfc7da46ffcf	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 04:36:28.065999
7bdbce46-6725-4f67-9534-d40e31cb4fea	c0bab4bc-3370-4173-bb18-dfc7da46ffcf	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 04:36:28.065999
73ed9eda-a849-486b-ba08-96de8d69fbbd	5767ef09-e360-4e60-a050-237fdfd15648	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 04:36:33.649397
c3cf35a5-96c3-4dd2-933b-fb1fe85a7a30	5767ef09-e360-4e60-a050-237fdfd15648	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 04:36:33.649397
77b8f474-9894-4c03-8d01-de54de1876a5	0aae5a30-23a9-4c3b-9624-3aa2841f8697	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 04:36:34.175142
a889c401-a51c-4d9e-802f-40ef566da4b9	0aae5a30-23a9-4c3b-9624-3aa2841f8697	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 04:36:34.175142
9171af75-792d-4d00-bd38-1b2504fb7100	44d04833-648e-4184-a8ff-dd33e9a80104	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 04:50:34.052666
10825924-59dd-4d0f-a72f-06da619d4dcf	44d04833-648e-4184-a8ff-dd33e9a80104	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 04:50:34.052666
fee44823-e803-4138-b2be-2e9a5c47f07f	53b65675-89fc-4f3a-b791-b2a90238c470	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 04:50:38.139346
7ccdb600-edf8-4164-807e-b7712523752d	53b65675-89fc-4f3a-b791-b2a90238c470	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 04:50:38.139346
0613a251-caf6-4474-83a9-3e570ca85a77	023c2cab-6383-477b-bd08-8db03762fccd	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 04:50:38.179366
54e6a93a-4de9-45e0-9788-29f878b8b5b7	023c2cab-6383-477b-bd08-8db03762fccd	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 04:50:38.179366
1d638ff0-ce8b-4df3-8631-72341e9fde81	5867fcbc-4461-4e6a-bbf2-5f11d0c91e3b	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 04:50:40.180782
d78dec00-8ef2-4b91-82d5-656abd42220f	5867fcbc-4461-4e6a-bbf2-5f11d0c91e3b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 04:50:40.180782
6fbd8db9-030a-4b66-97b4-e2e8a65dab3b	135d10da-ac71-4a90-a711-9cd80dfc9eb2	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 04:50:47.240087
31342b1c-2d32-4078-9591-2086029a6865	135d10da-ac71-4a90-a711-9cd80dfc9eb2	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 04:50:47.240087
db7e23e3-7489-4444-9222-81ff0ff6cb91	99cfd241-1b10-427a-aff3-61522dd8e627	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 04:50:47.751941
86868fd5-b9b5-4b0c-8182-60b32b79221b	99cfd241-1b10-427a-aff3-61522dd8e627	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 04:50:47.751941
ff731fdd-ff89-4799-a0b1-ca79a1e06b54	ad87b2b7-4d74-49d0-8d3f-fbb8d4153744	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 04:51:15.870171
091204d1-f834-442d-a066-37912d7f9f27	ad87b2b7-4d74-49d0-8d3f-fbb8d4153744	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 04:51:15.870171
a58a93df-764a-4951-8790-33ceb3ce0d3c	b824bac8-cc0a-460a-a128-429226e12d4e	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 04:51:20.917917
856b47ed-2670-4268-9d98-c3ab056b3dda	b824bac8-cc0a-460a-a128-429226e12d4e	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 04:51:20.917917
ec1abc53-854e-4dc0-9fa2-12a4bb800770	9fc342c1-c717-4dd0-87e9-60addf56e377	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 04:51:21.43163
280659a4-dd39-4671-8460-2ba3f9ad6bba	9fc342c1-c717-4dd0-87e9-60addf56e377	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 04:51:21.43163
397c0a0e-14bc-429a-830b-f9073ce49ded	3f699c1d-8968-4fa6-a0f4-f2773dc6507e	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 04:51:24.974949
12ba1c76-591e-499a-b7f3-c575ca05ced7	3f699c1d-8968-4fa6-a0f4-f2773dc6507e	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 04:51:24.974949
21259a49-3f0a-422f-9436-72e1bba1f0c1	ddd06405-69e0-4ac3-8b94-3d07bbdefcb4	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 04:51:32.530659
4ef56b20-df3f-4a46-af53-9e5a9475d448	ddd06405-69e0-4ac3-8b94-3d07bbdefcb4	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 04:51:32.530659
7f9a0049-2993-48a8-bc7a-5f976ff09bb4	f7c6746e-28e2-49d9-b7a9-6026e806ec9b	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 04:51:35.119768
5ce987e2-79cc-4ce6-8a3c-3b6fbee7b034	f7c6746e-28e2-49d9-b7a9-6026e806ec9b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 04:51:35.119768
164353b8-f890-41fd-81a1-6c3c920fa223	1b63adc7-3e46-4784-8de8-d14f3052437e	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 04:58:16.589851
32178329-4262-413a-a7e4-f74119588d7e	1b63adc7-3e46-4784-8de8-d14f3052437e	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 04:58:16.589851
f4d19540-4424-4f9c-956a-f77ca772b88f	5e36c79e-c29c-46db-befe-17dabff6978b	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 04:58:16.765693
3c96d22e-c6f6-4b7b-907f-a32b7c5d8369	5e36c79e-c29c-46db-befe-17dabff6978b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 04:58:16.765693
db93d647-6778-4fd6-8da0-eb0e5f5f8eb6	3a43f75e-bf4c-4f96-8a46-194b509bb80e	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 04:58:17.014814
809ea778-104d-4e0d-82d2-d7078884bdc1	3a43f75e-bf4c-4f96-8a46-194b509bb80e	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 04:58:17.014814
ffabb466-dae8-4e79-9ea5-df2f6bb9c17c	5f8e235a-e3b8-4761-b7d0-ea6740995bb2	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 05:00:50.945873
9e350645-42b6-4f75-9c10-cc00e07ac173	5f8e235a-e3b8-4761-b7d0-ea6740995bb2	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 05:00:50.945873
d5b91de7-65d0-4e48-8334-fb036c012767	81905e3a-44d3-4091-a272-7329c1b0f4bc	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 05:00:52.956415
8af9d594-1a4e-4b73-bb84-cfb6ba026f69	81905e3a-44d3-4091-a272-7329c1b0f4bc	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 05:00:52.956415
5e7555dd-842a-40d5-b68a-c75d0e55678f	cf73a2db-6334-49b0-b3fa-cb3f4b606d7d	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 05:00:53.470824
9718a910-3a8b-4e16-8401-493580ec4da8	cf73a2db-6334-49b0-b3fa-cb3f4b606d7d	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 05:00:53.470824
6ba85487-7e38-458e-bc12-54315b1b1fd0	8f02a35c-c0da-4c50-95b5-d781f79fc819	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 05:00:54.483055
7a9b5a7d-6b5d-4cc3-9634-e79bf8e45dcd	8f02a35c-c0da-4c50-95b5-d781f79fc819	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 05:00:54.483055
89e6a991-7043-42f0-95af-df1ad42e19c6	6220dbfc-5b77-4188-b83d-dce4e22543e9	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 05:00:57.505372
a62e7b13-6b30-4bb4-a000-83560059b465	6220dbfc-5b77-4188-b83d-dce4e22543e9	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 05:00:57.505372
4a0eee29-ef8c-4da8-905f-b0214b82ce3e	8da42bef-7086-4379-92f7-2e7aca2caccd	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 05:00:58.029263
757a4515-c3c6-423c-8c6c-834ff90dfbb9	8da42bef-7086-4379-92f7-2e7aca2caccd	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 05:00:58.029263
2299b4c5-48fa-496f-8187-c395e71de908	c5de04db-9f09-4d37-9064-c17de76f7592	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	70000.00	VND	\N	2026-12-04 05:00:58.073744
27ee215a-f299-417a-9b90-8eef148080cf	c5de04db-9f09-4d37-9064-c17de76f7592	e0000000-0000-0000-0000-000000000003	CREDIT	70000.00	VND	\N	2026-12-04 05:00:58.073744
273b38cd-539d-4eb6-9f98-46420ad4a7a7	8db5319e-1670-4d7e-bbfb-400be6fd6ae5	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	50000.00	VND	\N	2026-12-04 05:00:58.562792
f34b0837-89ff-4b35-8252-fe5116d7ca7c	8db5319e-1670-4d7e-bbfb-400be6fd6ae5	e0000000-0000-0000-0000-000000000003	CREDIT	50000.00	VND	\N	2026-12-04 05:00:58.562792
56eb4325-409c-49a2-929c-0999bc43256b	10840bf7-7d9f-45bb-9be4-08175232e946	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	100000.00	VND	\N	2026-12-04 05:00:58.688455
eacc0079-3fb1-4344-8ce6-f6cb39643038	10840bf7-7d9f-45bb-9be4-08175232e946	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 05:00:58.688455
9a6e5339-4d53-4bf3-91d7-47d41cdcf77d	4a94f76e-bcb3-47c3-90e4-7a5b6f134f88	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 05:01:49.289537
f9558014-edb0-4460-a2f5-06663ed7375e	4a94f76e-bcb3-47c3-90e4-7a5b6f134f88	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 05:01:49.289537
8c9def18-f35c-49f8-8af7-b2eb719fde1e	3a3db78e-5364-4c28-98a0-c7d53f88ca10	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 05:01:49.804175
22b89077-3c0b-40dd-8e51-ea560c81c8ee	3a3db78e-5364-4c28-98a0-c7d53f88ca10	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 05:01:49.804175
1e90d7f9-1b8a-4b5c-a03b-96a8d3524a78	d7c03a71-c0df-47fd-b1ca-19d09fcb8b35	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 05:01:50.312802
8cca692b-0a5f-4efd-beae-2df5750c83ec	d7c03a71-c0df-47fd-b1ca-19d09fcb8b35	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 05:01:50.312802
553909f3-b891-430b-8cec-8e010b8af9a8	96cd4e3b-c32d-4caf-88c1-8ff661dceeee	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 05:01:51.827149
cbfa7401-d2e6-46ce-ac93-94bf4622e81f	96cd4e3b-c32d-4caf-88c1-8ff661dceeee	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 05:01:51.827149
86274257-8d51-4e3c-b2b2-21f4eefcea19	aa66c7a7-0c30-4123-a720-0e7be0e2dc44	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 05:01:53.844841
29e866d2-576e-4de6-adae-174546bd2d08	aa66c7a7-0c30-4123-a720-0e7be0e2dc44	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 05:01:53.844841
12232f10-17e3-45af-aa75-fec8384e33d2	5e58fc5d-a40e-48d2-ae8b-b7a3b8d086d8	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 05:01:53.872876
c99b0f23-3bcc-4140-ba70-b0c2d2b16032	5e58fc5d-a40e-48d2-ae8b-b7a3b8d086d8	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 05:01:53.872876
46332d14-47e2-4bde-ba31-bb669df9aa2d	1a9348bb-e122-4898-a115-73a0a22faa6e	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 05:01:54.873525
03ccfe43-314d-46f0-aa87-6fa8bf14c95e	1a9348bb-e122-4898-a115-73a0a22faa6e	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 05:01:54.873525
20c5a15d-fcb9-4da5-ac11-c8e8baed8155	2d28fc7e-7de3-402a-a4ec-4c4c657b11ef	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 05:01:57.885438
447a9629-3f6a-4c75-8762-f5ad0c276981	2d28fc7e-7de3-402a-a4ec-4c4c657b11ef	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 05:01:57.885438
a5033822-0f62-4515-a63e-78b24b70ce8e	418ddc69-2339-4495-913b-96f47c6a2c30	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 05:01:57.912726
08245f14-2858-4ade-b7e4-6c22eb032b84	418ddc69-2339-4495-913b-96f47c6a2c30	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 05:01:57.912726
ac1658c0-5abe-4042-9743-35226269a1c7	a89aeffd-4ee9-4dfb-82c5-ecae9ff0c79b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	70000.00	VND	\N	2026-12-04 05:01:58.399529
caaa713a-a61e-424c-b14a-05b43cd160d5	a89aeffd-4ee9-4dfb-82c5-ecae9ff0c79b	e0000000-0000-0000-0000-000000000003	CREDIT	70000.00	VND	\N	2026-12-04 05:01:58.399529
40dbbdd6-c556-42eb-972e-2971474bff8e	887eb4d7-b3cf-4a67-930f-7b815f3262ab	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	50000.00	VND	\N	2026-12-04 05:01:58.423655
530bb69f-2e18-463b-b05e-52d607513e61	887eb4d7-b3cf-4a67-930f-7b815f3262ab	e0000000-0000-0000-0000-000000000003	CREDIT	50000.00	VND	\N	2026-12-04 05:01:58.423655
7676cfd2-036e-45a0-bf81-9aad6608a6d0	c49b3bf0-ad78-4dc7-9a79-ac868cee24a5	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	100000.00	VND	\N	2026-12-04 05:01:58.472885
a06da39b-ba5b-44a1-b474-7925ea30ee92	c49b3bf0-ad78-4dc7-9a79-ac868cee24a5	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 05:01:58.472885
fefe905a-2641-4d7e-b742-fd9fb8170ab8	52021954-9c49-4820-a4bb-0957f919ba8d	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1000000.00	VND	\N	2026-12-04 05:07:06.295686
51ccc1d9-e712-4eff-9ba1-34b93cf5bc02	52021954-9c49-4820-a4bb-0957f919ba8d	e0000000-0000-0000-0000-000000000003	CREDIT	1000000.00	VND	\N	2026-12-04 05:07:06.295686
2e86d8db-c170-475c-bda9-962928f7ea3a	2a9f0547-c873-440b-af1d-4c6b8d6da34a	e0000000-0000-0000-0000-000000000003	DEBIT	1000005.00	VND	\N	2026-12-04 05:07:06.833617
f3d1af93-29e9-42f3-9398-27cdb50f41ba	2a9f0547-c873-440b-af1d-4c6b8d6da34a	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1000005.00	VND	\N	2026-12-04 05:07:06.833617
fca2bd9e-3a99-4411-8954-11a2183e5c3e	c3cb0849-2034-42a6-af1a-d7276b53b4d6	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 05:13:58.409381
f4b6080a-ecbe-41f5-8551-c2cda7a8988a	c3cb0849-2034-42a6-af1a-d7276b53b4d6	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 05:13:58.409381
fee127d9-b0ff-4e6c-ba10-187b0c254b38	51cb8dc0-fb5e-490a-b7fa-f6339664483c	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 05:13:58.915574
12216958-5073-4074-838f-cc298f7ab0f8	51cb8dc0-fb5e-490a-b7fa-f6339664483c	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 05:13:58.915574
923ad094-4dd5-475f-89e8-f28bc3d263b3	acf0aabe-ebc4-4d48-832b-4a437706ec72	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 05:13:58.93759
69c43c64-0c94-4eba-a22b-cd5d81a5dddd	acf0aabe-ebc4-4d48-832b-4a437706ec72	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 05:13:58.93759
97baa3cd-15a7-4eb7-b176-c078bc148823	c1bcf8e9-ab7f-4902-9fff-5fc523ccdd14	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1000000.00	VND	\N	2026-12-04 05:16:03.836734
d38c8026-793e-4a31-a289-fb9cf0dd12f2	c1bcf8e9-ab7f-4902-9fff-5fc523ccdd14	e0000000-0000-0000-0000-000000000003	CREDIT	1000000.00	VND	\N	2026-12-04 05:16:03.836734
b2eb24f8-0b33-4441-a46a-725c291be9e1	ac392935-d5f6-4ba9-bd69-15c119342019	e0000000-0000-0000-0000-000000000003	DEBIT	1000005.00	VND	\N	2026-12-04 05:16:04.350361
c4589780-3c89-4d41-ace5-1427da28c84d	ac392935-d5f6-4ba9-bd69-15c119342019	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1000005.00	VND	\N	2026-12-04 05:16:04.350361
5988a984-d590-4edc-aae4-9f5a648ebd13	216cf7ab-2946-47bb-b102-0c78251a3f0c	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 05:22:07.947434
7f712d48-d322-41f4-b72e-25cca650fd2e	216cf7ab-2946-47bb-b102-0c78251a3f0c	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 05:22:07.947434
3af874cf-22c7-4396-a916-b48951a957ae	c8e07411-88f5-49ea-ac8f-f430a87e237d	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 05:22:08.617977
a888ce75-bce7-4697-873b-c45fa1998385	c8e07411-88f5-49ea-ac8f-f430a87e237d	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 05:22:08.617977
99729636-b990-4bf6-916a-5ed9568f810c	bf9a1df5-ca67-4410-90fe-7d088d395f40	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 05:22:09.137908
ad725a2b-af0a-439a-b06a-871755234ceb	bf9a1df5-ca67-4410-90fe-7d088d395f40	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 05:22:09.137908
83211845-c400-4a35-b5a3-5baee340e5be	3bfaa9a1-5089-4057-acb2-590e4b42f98b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 05:22:10.166352
a29f0cb5-d632-4e1b-a749-ae1d9caac19a	3bfaa9a1-5089-4057-acb2-590e4b42f98b	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 05:22:10.166352
358f1b03-6aed-4e5c-8134-1f64b1ac65ab	30932486-5ead-48a5-8f9c-98d7c4d57a39	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 05:22:12.693869
de77bd79-f43a-4827-8a2a-5e323283ad78	30932486-5ead-48a5-8f9c-98d7c4d57a39	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 05:22:12.693869
89b6ccef-5ad2-4f11-8545-fbb4fbe1f657	92f0bb88-8c03-4cf8-b374-9884b9273137	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 05:22:12.72394
6c0aa270-e6e9-4481-8ac3-74870b0da45b	92f0bb88-8c03-4cf8-b374-9884b9273137	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 05:22:12.72394
e1dcdc9a-0178-408d-8432-e2511c4e1b9d	a296ffbf-1415-4381-b2c4-3c3ae6d25c89	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 05:22:14.236287
2e500c30-04be-4f4d-8b5c-993f59ac513c	a296ffbf-1415-4381-b2c4-3c3ae6d25c89	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 05:22:14.236287
2469beda-6222-4a87-8a75-7b1ef3b12c7b	a7cafea7-ec68-4eff-94e0-969c84c79881	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 05:22:18.286255
b7278249-2529-4083-bfce-65ffe0bf96cf	a7cafea7-ec68-4eff-94e0-969c84c79881	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 05:22:18.286255
868be9c0-29fc-4060-9683-91b0f0ecc622	99120a69-be18-4573-a026-f7cac3e4bb96	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 05:22:18.813481
c9fb18ac-fd76-42d3-b776-f6a3507608b6	99120a69-be18-4573-a026-f7cac3e4bb96	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 05:22:18.813481
7b36406d-e128-49f8-8c21-e9bde084fd5e	1fbd7f43-50c8-48b5-8fcf-ee9fff1a01f5	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	70000.00	VND	\N	2026-12-04 05:22:18.857332
5527dd14-4d9d-4623-85d4-aa15c69e54eb	1fbd7f43-50c8-48b5-8fcf-ee9fff1a01f5	e0000000-0000-0000-0000-000000000003	CREDIT	70000.00	VND	\N	2026-12-04 05:22:18.857332
15c71c4c-8673-4217-9b06-5a2e22b5f8d8	00a9b52a-6b65-434c-901b-f8f136e9b703	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	50000.00	VND	\N	2026-12-04 05:22:19.354687
6c73d85b-d0bd-4550-aa15-4f7089566730	00a9b52a-6b65-434c-901b-f8f136e9b703	e0000000-0000-0000-0000-000000000003	CREDIT	50000.00	VND	\N	2026-12-04 05:22:19.354687
1db98ab6-441c-4283-9792-08b5773d901d	3ed346f6-aa29-4be1-9ca0-7a55d5b42ec7	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	100000.00	VND	\N	2026-12-04 05:22:19.365021
1fdb97d6-eb3f-43a2-8514-35ec842a1e9c	3ed346f6-aa29-4be1-9ca0-7a55d5b42ec7	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 05:22:19.365021
893e4d62-cab1-40f6-903c-d6d0a1c63112	ab16c231-abe3-431c-a2a1-3d7b6d57f549	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 05:30:57.245191
00a37ce0-7570-461d-bfbc-ca37cb88be14	ab16c231-abe3-431c-a2a1-3d7b6d57f549	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 05:30:57.245191
98a13b32-a421-4e85-adf1-1fb9b0823b57	71081548-d39b-4c15-829e-02d9181a12e2	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 05:30:58.872325
e0645ad9-b0d6-497e-bd24-7827160eadfc	71081548-d39b-4c15-829e-02d9181a12e2	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 05:30:58.872325
92a7397d-1748-49d3-8c7e-f29305fcdbe2	7dbc2102-a6c0-4fd2-8618-9729eae3c751	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 05:30:59.500914
aae387b3-4186-45b1-84e3-62505a7f70da	7dbc2102-a6c0-4fd2-8618-9729eae3c751	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 05:30:59.500914
8c3c05e2-71c6-4f63-bd47-92d2e400c943	070837f6-e7d4-455d-afc2-11a90b498eea	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 05:31:05.697536
fea4b2de-8d45-47bd-9b7b-c61a30cd8bf9	070837f6-e7d4-455d-afc2-11a90b498eea	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 05:31:05.697536
647f4221-33a0-4c9b-bd8d-4d159db41e82	664c39b2-ecf9-4210-a94e-b1e83fa82052	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 05:31:47.820613
5947c3c6-8d66-4f06-aede-b36307853c46	664c39b2-ecf9-4210-a94e-b1e83fa82052	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 05:31:47.820613
5f3238e3-86c5-4559-997c-a040e467bf9d	70bdbdad-08ee-4913-be42-1e59cf1d98af	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 05:31:50.374255
cef374ab-d950-4dcb-9164-6c81842045cd	70bdbdad-08ee-4913-be42-1e59cf1d98af	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 05:31:50.374255
b1bd56c1-af88-49d0-b3aa-bbb5b89961ed	d62c7f8c-38ab-47f9-b61f-9acd6903ff94	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 05:32:36.829992
ccd3b551-3adf-438f-9496-15676aa7c768	60f2da17-5b7d-4e61-ae8c-c703398225b0	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 05:32:36.725628
03668e9c-e456-4985-8f23-915643791bd5	679884ad-7a37-4e16-a546-04ed38fd7f69	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	70000.00	VND	\N	2026-12-04 05:32:36.80921
afaf85b4-956e-4950-af62-efccbd1ed567	d62c7f8c-38ab-47f9-b61f-9acd6903ff94	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 05:32:36.829992
5bf34105-9476-4083-acd1-59b249560f8f	a37e9188-5885-481d-8e07-5ea3bbe9cb90	3ed7b883-fc7a-4713-89f5-c4aacc8498a6	DEBIT	185000.00	VND	\N	2026-12-04 05:32:36.789699
e92c8e16-3c12-427e-8984-3a1ba2ef8208	a37e9188-5885-481d-8e07-5ea3bbe9cb90	e0000000-0000-0000-0000-000000000003	CREDIT	185000.00	VND	\N	2026-12-04 05:32:36.789699
af33ae6c-7a4e-4bc3-8500-13666c71a2ee	60f2da17-5b7d-4e61-ae8c-c703398225b0	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 05:32:36.725628
18b2c9c5-6e84-46cb-89c7-94087a82ec20	679884ad-7a37-4e16-a546-04ed38fd7f69	e0000000-0000-0000-0000-000000000003	CREDIT	70000.00	VND	\N	2026-12-04 05:32:36.80921
067835b8-d2cf-484c-a520-f53f8074dd93	42c7413c-5804-4beb-bd17-201fa6bf3030	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 05:32:37.307147
45eefb4d-781c-4cdb-946a-ab29ea519d0a	42c7413c-5804-4beb-bd17-201fa6bf3030	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 05:32:37.307147
5f772c2b-a4a8-47a3-949e-b27d81b952c7	60a92f75-083f-4287-beec-790614c330c3	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 05:32:37.406597
aa3bc42f-7a1f-4139-946d-cba72e33f454	60a92f75-083f-4287-beec-790614c330c3	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 05:32:37.406597
5743d999-8e6b-4dff-99b9-655b97899c9a	e6de3419-e32a-4918-9cff-4507fdc21591	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 05:32:37.54644
c3d3f6ce-b4d5-4c70-a487-1f92d2d2a877	e6de3419-e32a-4918-9cff-4507fdc21591	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 05:32:37.54644
dcd64333-e918-444f-ac49-000e871ed149	1fde36bc-1dac-475c-8e0d-fce245bc4207	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	50000.00	VND	\N	2026-12-04 05:32:37.725164
17911a89-13e5-4bb3-8565-2dba8280b47a	1fde36bc-1dac-475c-8e0d-fce245bc4207	e0000000-0000-0000-0000-000000000003	CREDIT	50000.00	VND	\N	2026-12-04 05:32:37.725164
930c0aec-80ca-4316-b4bb-5c2b5ff8f18c	5beafb1c-bf0c-4d25-b4a4-c3699fc52dbf	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 05:32:37.782862
8ab2c78a-c039-4cea-89d7-3e1efc870a90	5beafb1c-bf0c-4d25-b4a4-c3699fc52dbf	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 05:32:37.782862
c6d57a02-f991-4836-8730-e3c70f234774	d12df62c-4ec6-40e9-aa51-2047a5c5b549	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	100000.00	VND	\N	2026-12-04 05:32:37.985855
a48297f9-a70e-48db-8ef0-c69f775b0633	d12df62c-4ec6-40e9-aa51-2047a5c5b549	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 05:32:37.985855
3a879382-05d1-4641-aa46-8d64c63774c2	cd13f3fb-353d-4666-b6ec-7ab7b076a396	173365d2-2bcc-4164-8776-2604ee1ba4c7	DEBIT	185000.00	VND	\N	2026-12-04 05:32:57.952719
ab549869-20a3-41fd-b2d0-eabdf3bc1e49	cd13f3fb-353d-4666-b6ec-7ab7b076a396	e0000000-0000-0000-0000-000000000003	CREDIT	185000.00	VND	\N	2026-12-04 05:32:57.952719
c8c21a74-2a41-44fd-84aa-ea8d5b7d14d9	934556c3-82aa-4083-9759-5defffbc3cd6	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	150000.00	VND	\N	2026-12-04 05:33:00.642372
3892b509-4657-4104-ae8e-cebc1d112461	934556c3-82aa-4083-9759-5defffbc3cd6	c355aff5-e2b8-49b0-915c-1afa5c410313	CREDIT	150000.00	VND	\N	2026-12-04 05:33:00.642372
627a58f2-b474-4173-886a-fcf15a932624	7873aac3-9de8-4826-9838-ded23c5ad5be	450970f0-c580-4269-84f6-01073e185717	DEBIT	185000.00	VND	\N	2026-12-04 05:33:18.069687
c10fbc55-e1f4-48e5-93cb-067aba867554	7873aac3-9de8-4826-9838-ded23c5ad5be	e0000000-0000-0000-0000-000000000003	CREDIT	185000.00	VND	\N	2026-12-04 05:33:18.069687
d9901f29-ffdd-4b66-91f0-4deec642a217	c6e38a0e-ec4a-4065-ae18-a93f1db112e9	450970f0-c580-4269-84f6-01073e185717	DEBIT	185000.00	VND	\N	2026-12-04 05:34:17.03622
b85d4af6-f1b9-40d0-854a-e411acc889e4	c6e38a0e-ec4a-4065-ae18-a93f1db112e9	e0000000-0000-0000-0000-000000000003	CREDIT	185000.00	VND	\N	2026-12-04 05:34:17.03622
748a0822-2d5a-449c-9d5d-4eea14be0a4d	56136692-95f4-46b6-8c1e-c5763f69b872	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	150000.00	VND	\N	2026-12-04 05:33:19.382474
05997478-f102-4e1a-a790-11140bd6e5dd	56136692-95f4-46b6-8c1e-c5763f69b872	c355aff5-e2b8-49b0-915c-1afa5c410313	CREDIT	150000.00	VND	\N	2026-12-04 05:33:19.382474
268a405d-cefb-4728-a7fa-862720fa3605	e04a7ff3-f74b-4d17-965a-66c6d02e3569	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 05:34:07.06126
2486ff69-dc8f-4372-821b-a69c7fee824e	e04a7ff3-f74b-4d17-965a-66c6d02e3569	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 05:34:07.06126
5156b0e7-689f-49e2-945e-fadce55a95ee	4440ff48-8ab6-4d22-a5f6-66875a27b808	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 05:34:07.781616
88b30a4c-f956-4e82-b9e0-0df753dfc9b2	4440ff48-8ab6-4d22-a5f6-66875a27b808	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 05:34:07.781616
74f7bf05-ebe8-42fa-ab2a-8974cfc8e220	93ae58f1-45bf-42eb-838b-632b5693d703	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 05:34:08.292536
fb8ae46b-80be-4609-8f42-d17902c3de62	93ae58f1-45bf-42eb-838b-632b5693d703	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 05:34:08.292536
18fb9615-a089-4847-8a46-451636fa4f39	08490856-1104-4c2b-a551-7fb6ad1ad8ce	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	150000.00	VND	\N	2026-12-04 05:34:18.473067
29b32570-de14-43f8-8ac9-bb484c009c53	08490856-1104-4c2b-a551-7fb6ad1ad8ce	c355aff5-e2b8-49b0-915c-1afa5c410313	CREDIT	150000.00	VND	\N	2026-12-04 05:34:18.473067
213d98e2-b055-40c4-b526-28fbf856cc08	eb5c56f0-03c2-451f-a0b3-436d51fecea7	b50d1b59-84dc-4ed6-be6d-ee90dbf4dbb7	DEBIT	100000.00	VND	\N	2026-12-04 05:34:38.294658
0cb87daf-0c5c-48a9-9bd0-7847d28dc7fd	eb5c56f0-03c2-451f-a0b3-436d51fecea7	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 05:34:38.294658
70651097-3ecf-47b0-869c-04f3cbcd2179	0d431a6c-32ee-4730-bab0-45d2230ebdd9	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 05:34:48.596683
e0ee407e-692e-4b58-88a4-ab68b72aa455	0d431a6c-32ee-4730-bab0-45d2230ebdd9	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 05:34:48.596683
49141fdf-aa5d-40d3-b2d7-7b59d1548cfe	9d6422c2-8724-47a5-8441-0320cb9bf3a9	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 05:34:51.126458
987fcd20-104a-43c0-8fe8-8f8ba6bf87ad	9d6422c2-8724-47a5-8441-0320cb9bf3a9	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 05:34:51.126458
040f4d56-916f-49cf-9cbb-d7ffb79d540b	18e2f41f-c2f5-4fcd-b4d5-5a2416e43046	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 05:34:51.644004
26a4cba8-bbb1-417d-8efa-1d6b82b37196	18e2f41f-c2f5-4fcd-b4d5-5a2416e43046	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 05:34:51.644004
0ed1a487-1e99-4523-8d4d-13fd9e98b6ee	01a6523f-fdec-4ea7-8e3f-a5d1c59cd91f	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 05:34:53.680918
acaa0adc-070d-413e-85cc-49d7eef4c6d0	01a6523f-fdec-4ea7-8e3f-a5d1c59cd91f	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 05:34:53.680918
20b2b320-ba50-4341-b264-551864a4246c	a0b17b25-ff2c-460b-a385-7b6318664475	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 05:35:00.766311
c32fbcfc-d11d-41ef-b502-e3714557eea2	a0b17b25-ff2c-460b-a385-7b6318664475	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 05:35:00.766311
5f1e5227-3218-4f04-97fe-a53eb1076f48	b8107bfb-e875-4b13-ba7d-9fb573394329	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 05:35:01.800166
b6351462-bd59-4ff5-a50b-aeab8480023c	b8107bfb-e875-4b13-ba7d-9fb573394329	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 05:35:01.800166
886b7e50-d11e-452e-b0c6-af78ba6dae12	c0fb34c4-9a29-40d8-b909-e107b2fd1c1c	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	70000.00	VND	\N	2026-12-04 05:35:01.860547
bc1a1bf5-c083-422a-80b3-d7aaf71e0ac9	c0fb34c4-9a29-40d8-b909-e107b2fd1c1c	e0000000-0000-0000-0000-000000000003	CREDIT	70000.00	VND	\N	2026-12-04 05:35:01.860547
68b9cc87-5318-41b7-b2fc-0841b08498e6	3cd788ae-b1aa-4262-adf2-463b8dcde7e6	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	50000.00	VND	\N	2026-12-04 05:35:01.864577
8dd94d79-6a1f-473c-9b7a-7006282090ba	3cd788ae-b1aa-4262-adf2-463b8dcde7e6	e0000000-0000-0000-0000-000000000003	CREDIT	50000.00	VND	\N	2026-12-04 05:35:01.864577
21a4953b-dae0-4adc-9b8e-2f611e258735	06f799e1-28f2-4175-b044-12141d56430e	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	100000.00	VND	\N	2026-12-04 05:35:02.337567
54ff5275-71cc-48d2-a5dc-dc889bb2d331	06f799e1-28f2-4175-b044-12141d56430e	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 05:35:02.337567
c3ae63ed-22c5-45f5-b051-6c1edd855060	30f8afbc-72d0-41e1-9d44-575a8aed809f	07e61bb0-9fad-4129-b98a-9e0af4b1cb37	DEBIT	2000000.00	VND	\N	2026-12-04 05:38:13.013214
81ebec59-1243-44f5-9bb0-4c5df4fe69e5	30f8afbc-72d0-41e1-9d44-575a8aed809f	817a95b7-f606-48fc-815d-fcd92d476e1e	CREDIT	2000000.00	VND	\N	2026-12-04 05:38:13.013214
7a152042-44dc-44a1-9c0f-073ca3a75928	ae2d6970-d7a0-4a36-9a81-0ace0feadd96	ad3c64a2-059b-4c21-abb0-25468459a452	DEBIT	1500000.00	VND	\N	2026-12-04 06:15:22.559997
75cc24e7-2f3c-438b-b444-0a10629e46f4	ae2d6970-d7a0-4a36-9a81-0ace0feadd96	e0000000-0000-0000-0000-000000000003	CREDIT	1500000.00	VND	\N	2026-12-04 06:15:22.559997
db47df92-a8d4-4a5e-b20a-acb83ddd224b	f0f1ce37-ca96-4857-a38f-244b3e40eace	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 06:15:26.934128
d880acb1-44ec-4433-9434-947109df03b2	f0f1ce37-ca96-4857-a38f-244b3e40eace	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 06:15:26.934128
e7dcd96c-8c6b-44c2-a0bb-4d1621ead023	6f3ae934-05d3-40eb-8601-29ee55fc63b7	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 06:15:27.606541
43523159-b5b5-4e6d-9da8-478f8d898337	6f3ae934-05d3-40eb-8601-29ee55fc63b7	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 06:15:27.606541
a2890e78-28f5-421d-90bc-2210c53bad4f	db6f5c63-7231-4200-86d2-cb65ec63386e	a0000000-0000-0000-0000-000000000001	DEBIT	500000.00	VND	Debit Alice Wallet 500,000 VND	2026-12-04 06:16:08.48055
49363826-034b-4c22-a2d1-31f22f30cf69	db6f5c63-7231-4200-86d2-cb65ec63386e	b0000000-0000-0000-0000-000000000002	CREDIT	500000.00	VND	Credit Bob Wallet 500,000 VND	2026-12-04 06:16:08.48055
9079a2ae-f33a-4cdc-a9dc-2a9437e02980	05a528e1-86a8-403d-a0b8-bc991f4b7bd2	b0000000-0000-0000-0000-000000000002	DEBIT	500000.00	VND	Debit Bob Wallet 500,000 VND (reversal)	2026-12-04 06:16:08.485854
65dd329d-a689-41eb-be55-a5a23bf5849e	05a528e1-86a8-403d-a0b8-bc991f4b7bd2	a0000000-0000-0000-0000-000000000001	CREDIT	500000.00	VND	Credit Alice Wallet 500,000 VND (reversal)	2026-12-04 06:16:08.485854
fc48a9ee-adf1-4e89-8096-42e26bd2999b	8c759a96-2a9d-444e-b061-b7dbeb5801ed	e0000000-0000-0000-0000-000000000003	DEBIT	15000000.00	VND	\N	2026-12-04 06:16:26.166073
d93bc939-a783-401f-9dac-a3163a4426cf	8c759a96-2a9d-444e-b061-b7dbeb5801ed	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	CREDIT	15000000.00	VND	\N	2026-12-04 06:16:26.166073
3df99587-6230-4432-9c24-78a77a879364	047330d0-b41f-4f64-b7d5-aa5a0f00ce9a	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	12625000.00	VND	\N	2026-12-04 06:16:26.300839
e67c9431-378d-49e9-b671-acff9e6021e5	047330d0-b41f-4f64-b7d5-aa5a0f00ce9a	e0000000-0000-0000-0000-000000000003	CREDIT	12625000.00	VND	\N	2026-12-04 06:16:26.300839
382a7767-6c1b-436e-876d-d75e7128dfae	9fd4e3ef-1a2e-476c-95d2-a0ae83ed0c2c	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	2680000.00	VND	\N	2026-12-04 06:16:26.429825
cfc9f870-56d7-4dab-9d60-dfa65f1fb26d	9fd4e3ef-1a2e-476c-95d2-a0ae83ed0c2c	e0000000-0000-0000-0000-000000000003	CREDIT	2680000.00	VND	\N	2026-12-04 06:16:26.429825
b910ec82-e8a5-41ae-97e4-ef04522738cc	729c6907-e9c5-4dfb-997f-ccacfa6a5e93	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	2665000.00	VND	\N	2026-12-04 06:16:26.487025
1070bc87-4db7-41f9-b695-98c2ec58cec9	729c6907-e9c5-4dfb-997f-ccacfa6a5e93	e0000000-0000-0000-0000-000000000003	CREDIT	2665000.00	VND	\N	2026-12-04 06:16:26.487025
c8527469-43d1-4b89-8516-d13fb0d66b96	50617726-c9cc-456d-899c-21f17e27c24f	e0000000-0000-0000-0000-000000000003	DEBIT	2665000.00	VND	\N	2026-12-04 06:16:26.527997
d055526f-7595-4d34-b71d-f7055a97f85c	50617726-c9cc-456d-899c-21f17e27c24f	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	2665000.00	VND	\N	2026-12-04 06:16:26.527997
aa7d6824-017f-49c1-a6d5-8a8e7818866e	628675ce-b1b7-4022-83c6-cc23652115b3	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	1392500.00	VND	\N	2026-12-04 06:16:26.571497
57b4c3c7-a672-48fa-913c-159390cb4854	628675ce-b1b7-4022-83c6-cc23652115b3	e0000000-0000-0000-0000-000000000003	CREDIT	1392500.00	VND	\N	2026-12-04 06:16:26.571497
5ab3c4b2-a876-4ab8-a1d5-f1bf61c60240	8eab6756-3840-464c-80d8-b182c49223c9	e0000000-0000-0000-0000-000000000003	DEBIT	1392500.00	VND	\N	2026-12-04 06:16:26.617367
11a985a6-a47b-4b62-87ed-a83e417ac8a8	8eab6756-3840-464c-80d8-b182c49223c9	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	1392500.00	VND	\N	2026-12-04 06:16:26.617367
508f8e90-e22f-432b-b99b-c0e5d95c668d	d6c582b8-6d39-426c-ba0e-f7832beaf19b	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	945000.00	VND	\N	2026-12-04 06:16:26.744766
cbac5cbd-f728-4295-84be-20f5923effd8	d6c582b8-6d39-426c-ba0e-f7832beaf19b	e0000000-0000-0000-0000-000000000003	CREDIT	945000.00	VND	\N	2026-12-04 06:16:26.744766
f8e50506-f78a-4526-af6f-1e8734835f98	a567046a-b65e-4a7a-9e28-6987bd422cec	e0000000-0000-0000-0000-000000000003	DEBIT	945000.00	VND	\N	2026-12-04 06:16:27.286738
8aa4c4a1-78b9-4a65-a5f0-93505aadde09	a567046a-b65e-4a7a-9e28-6987bd422cec	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	945000.00	VND	\N	2026-12-04 06:16:27.286738
fcc12484-0ede-4b1f-bc5b-97c91548602a	b1568d0f-89d3-4572-8929-4cdcf1ab3644	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	70000.00	VND	\N	2026-12-04 06:16:27.826969
ab128dfa-c2db-4679-8d74-9227785466e7	b1568d0f-89d3-4572-8929-4cdcf1ab3644	e0000000-0000-0000-0000-000000000003	CREDIT	70000.00	VND	\N	2026-12-04 06:16:27.826969
173e3faa-4c7f-4a25-84ee-582274ab3d85	e7bc3801-578d-4e01-9113-2cfb8ae83ce9	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	50000.00	VND	\N	2026-12-04 06:16:27.900539
63f37c8b-d273-46ce-8af4-ce0dad4165bf	e7bc3801-578d-4e01-9113-2cfb8ae83ce9	e0000000-0000-0000-0000-000000000003	CREDIT	50000.00	VND	\N	2026-12-04 06:16:27.900539
83c533b0-33d8-49f5-bc7b-ab8a3337a4d4	2c9c764a-654d-4c63-aef2-8a58fabe478c	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	100000.00	VND	\N	2026-12-04 06:16:27.96204
5caece0d-2d4a-4590-b0cc-c5ff8967b20a	2c9c764a-654d-4c63-aef2-8a58fabe478c	e0000000-0000-0000-0000-000000000003	CREDIT	100000.00	VND	\N	2026-12-04 06:16:27.96204
63ea0b9d-5382-4936-91e9-b06ec3dc2544	197e867f-343a-4843-9cf7-f0d0bf0e37a7	9fdea670-9c54-4ed2-ac40-62918f46a9a3	DEBIT	10000000.00	VND	\N	2026-12-04 06:16:29.333381
c1979604-609b-4913-9dba-3d2d12780606	197e867f-343a-4843-9cf7-f0d0bf0e37a7	e0000000-0000-0000-0000-000000000003	CREDIT	10000000.00	VND	\N	2026-12-04 06:16:29.333381
6da448c8-743f-4956-b453-c6836322eac1	ab750e3b-c865-431c-b2a7-200e5840b0cf	e0000000-0000-0000-0000-000000000003	DEBIT	3000016.00	VND	\N	2026-12-04 06:16:30.348418
8fe4b086-b0d8-4731-a10b-59507d3ed26a	ab750e3b-c865-431c-b2a7-200e5840b0cf	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	3000016.00	VND	\N	2026-12-04 06:16:30.348418
85752352-e955-4c2b-8692-3cf764b84330	508d9bef-bd59-437c-a935-2e3a3eac93c5	e0000000-0000-0000-0000-000000000003	DEBIT	7000038.00	VND	\N	2026-12-04 06:16:30.855771
453e394c-eaac-4885-a437-1230a5068479	508d9bef-bd59-437c-a935-2e3a3eac93c5	9fdea670-9c54-4ed2-ac40-62918f46a9a3	CREDIT	7000038.00	VND	\N	2026-12-04 06:16:30.855771
f42092df-669a-473e-b106-e78ef2116c26	1d1a520a-c65c-4c88-8023-e394a6e32a24	817a95b7-f606-48fc-815d-fcd92d476e1e	DEBIT	188499995.00	VND	\N	2026-12-04 07:11:06.449141
7267b3a9-0cb8-438a-ad21-d18c06460793	1d1a520a-c65c-4c88-8023-e394a6e32a24	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	188499995.00	VND	\N	2026-12-04 07:11:06.449141
f28390f5-3873-48fd-90ee-b17e9fdaab4f	2089044e-05ca-4d95-90a1-df74265a629d	07e61bb0-9fad-4129-b98a-9e0af4b1cb37	DEBIT	42000000.00	VND	\N	2026-12-04 07:11:13.440722
f30016e9-f45a-494b-ad2f-2fcaa9962650	2089044e-05ca-4d95-90a1-df74265a629d	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	42000000.00	VND	\N	2026-12-04 07:11:13.440722
cf8556ea-03cc-4b97-9989-e3e0d9082e7d	a30b5ae9-58c7-4c33-af17-31160831ef49	abb2b6f0-c855-44e3-8ade-33b9b0dad9d7	DEBIT	4695000.00	VND	\N	2026-12-04 07:17:56.064687
b5034d13-8a4a-4332-8baf-87207384de5c	a30b5ae9-58c7-4c33-af17-31160831ef49	a4a4666a-30ba-47de-95ad-d7cfdb50eb2c	CREDIT	4695000.00	VND	\N	2026-12-04 07:17:56.064687
602f14f7-b39d-4fa6-b377-0b110051e8ce	3cc52eb9-2065-4dc5-bead-9c72b6fe3c3c	b4e8dfa3-9520-4267-a339-4cd8909568b9	DEBIT	200000000.00	VND	\N	2026-12-04 07:45:06.390184
70e128ce-871f-4473-b867-08ee5076e992	3cc52eb9-2065-4dc5-bead-9c72b6fe3c3c	10db2a16-4689-4151-9f76-90690138135d	CREDIT	200000000.00	VND	\N	2026-12-04 07:45:06.390184
\.


--
-- Name: journal_entries_entry_number_seq; Type: SEQUENCE SET; Schema: public; Owner: ledger_app_user
--

SELECT pg_catalog.setval('public.journal_entries_entry_number_seq', 339, true);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (id);


--
-- Name: eod_batches eod_batches_batch_id_key; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.eod_batches
    ADD CONSTRAINT eod_batches_batch_id_key UNIQUE (batch_id);


--
-- Name: eod_batches eod_batches_pkey; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.eod_batches
    ADD CONSTRAINT eod_batches_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: journal_entries journal_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.journal_entries
    ADD CONSTRAINT journal_entries_pkey PRIMARY KEY (id);


--
-- Name: ledger_accounts ledger_accounts_code_key; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.ledger_accounts
    ADD CONSTRAINT ledger_accounts_code_key UNIQUE (code);


--
-- Name: ledger_accounts ledger_accounts_pkey; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.ledger_accounts
    ADD CONSTRAINT ledger_accounts_pkey PRIMARY KEY (id);


--
-- Name: ledger_postings ledger_postings_pkey; Type: CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.ledger_postings
    ADD CONSTRAINT ledger_postings_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: idx_audit_logs_actor; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_audit_logs_actor ON public.audit_logs USING btree (performed_by, performed_at DESC);


--
-- Name: idx_audit_logs_branch; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_audit_logs_branch ON public.audit_logs USING btree (branch_id, performed_at DESC);


--
-- Name: idx_audit_logs_correlation; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_audit_logs_correlation ON public.audit_logs USING btree (correlation_id);


--
-- Name: idx_audit_logs_entity; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_audit_logs_entity ON public.audit_logs USING btree (entity_type, entity_id);


--
-- Name: idx_audit_logs_event_type; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_audit_logs_event_type ON public.audit_logs USING btree (event_type);


--
-- Name: idx_audit_logs_performed_at; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_audit_logs_performed_at ON public.audit_logs USING btree (performed_at DESC);


--
-- Name: idx_eod_batches_status; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_eod_batches_status ON public.eod_batches USING btree (status);


--
-- Name: idx_eod_batches_value_date; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_eod_batches_value_date ON public.eod_batches USING btree (value_date DESC);


--
-- Name: idx_journal_entries_entry_date; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_journal_entries_entry_date ON public.journal_entries USING btree (entry_date DESC);


--
-- Name: idx_journal_entries_status; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_journal_entries_status ON public.journal_entries USING btree (status);


--
-- Name: idx_journal_entries_transaction_id; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_journal_entries_transaction_id ON public.journal_entries USING btree (transaction_id);


--
-- Name: idx_ledger_accounts_code; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_ledger_accounts_code ON public.ledger_accounts USING btree (code);


--
-- Name: idx_ledger_accounts_name; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_ledger_accounts_name ON public.ledger_accounts USING btree (name);


--
-- Name: idx_ledger_accounts_type; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_ledger_accounts_type ON public.ledger_accounts USING btree (type, is_active);


--
-- Name: idx_ledger_postings_account; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_ledger_postings_account ON public.ledger_postings USING btree (account_id, side);


--
-- Name: idx_ledger_postings_journal_entry; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE INDEX idx_ledger_postings_journal_entry ON public.ledger_postings USING btree (journal_entry_id);


--
-- Name: uq_journal_entries_reference; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE UNIQUE INDEX uq_journal_entries_reference ON public.journal_entries USING btree (reference_number) WHERE (reference_number IS NOT NULL);


--
-- Name: uq_journal_entries_transaction_posted; Type: INDEX; Schema: public; Owner: ledger_app_user
--

CREATE UNIQUE INDEX uq_journal_entries_transaction_posted ON public.journal_entries USING btree (transaction_id) WHERE ((status)::text = 'POSTED'::text);


--
-- Name: ledger_postings trg_recalculate_account_balance; Type: TRIGGER; Schema: public; Owner: ledger_app_user
--

CREATE TRIGGER trg_recalculate_account_balance AFTER INSERT ON public.ledger_postings FOR EACH ROW EXECUTE FUNCTION public.recalculate_account_balance();


--
-- Name: journal_entries journal_entries_reversal_of_fkey; Type: FK CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.journal_entries
    ADD CONSTRAINT journal_entries_reversal_of_fkey FOREIGN KEY (reversal_of) REFERENCES public.journal_entries(id);


--
-- Name: ledger_accounts ledger_accounts_parent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.ledger_accounts
    ADD CONSTRAINT ledger_accounts_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES public.ledger_accounts(id) ON DELETE SET NULL;


--
-- Name: ledger_postings ledger_postings_account_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.ledger_postings
    ADD CONSTRAINT ledger_postings_account_id_fkey FOREIGN KEY (account_id) REFERENCES public.ledger_accounts(id);


--
-- Name: ledger_postings ledger_postings_journal_entry_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: ledger_app_user
--

ALTER TABLE ONLY public.ledger_postings
    ADD CONSTRAINT ledger_postings_journal_entry_id_fkey FOREIGN KEY (journal_entry_id) REFERENCES public.journal_entries(id);


--
-- PostgreSQL database dump complete
--

\unrestrict qykyTGzxzuCWQLs6Rd7bHJJ7mI4vMPqJXN4hMKgl6HvT04WvPKnUhnVKUsd3Kn8

--
-- Database "postgres" dump
--

--
-- PostgreSQL database dump
--

\restrict PqIe3IWxzPR9ZHogKlnF8ZN2ooPrD3Z7bflD2rEbRxc8eBfeHMzaMOmrAdyp3sL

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
-- Name: postgres; Type: DATABASE; Schema: -; Owner: ledger_app_user
--

CREATE DATABASE postgres WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE postgres OWNER TO ledger_app_user;

\unrestrict PqIe3IWxzPR9ZHogKlnF8ZN2ooPrD3Z7bflD2rEbRxc8eBfeHMzaMOmrAdyp3sL
\connect postgres
\restrict PqIe3IWxzPR9ZHogKlnF8ZN2ooPrD3Z7bflD2rEbRxc8eBfeHMzaMOmrAdyp3sL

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
-- Name: DATABASE postgres; Type: COMMENT; Schema: -; Owner: ledger_app_user
--

COMMENT ON DATABASE postgres IS 'default administrative connection database';


--
-- PostgreSQL database dump complete
--

\unrestrict PqIe3IWxzPR9ZHogKlnF8ZN2ooPrD3Z7bflD2rEbRxc8eBfeHMzaMOmrAdyp3sL

--
-- PostgreSQL database cluster dump complete
--

