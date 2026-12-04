--
-- PostgreSQL database cluster dump
--

\restrict Fbga3uEQMH5b6fMpOTzRCar3T68NREhOcLiRNFONvHQUDqkOTajyJBpOh4IQKrW

SET default_transaction_read_only = off;

SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;

--
-- Drop databases (except postgres and template1)
--

DROP DATABASE IF EXISTS ewallet_payment_db;




--
-- Drop roles
--

DROP ROLE IF EXISTS payment_db_user;


--
-- Roles
--

CREATE ROLE payment_db_user;
ALTER ROLE payment_db_user WITH SUPERUSER INHERIT CREATEROLE CREATEDB LOGIN REPLICATION BYPASSRLS PASSWORD 'SCRAM-SHA-256$4096:ySVNdseYeRWPyqZ5l03oJg==$KTlDr48B8LwwgGteUtP1OGjroYSaV61k0Xb1eB7L5lU=:hh73Z1PbAKiPRzEz01brqWwdPM6N088HXBlz+pz7P5k=';

--
-- User Configurations
--








\unrestrict Fbga3uEQMH5b6fMpOTzRCar3T68NREhOcLiRNFONvHQUDqkOTajyJBpOh4IQKrW

--
-- Databases
--

--
-- Database "template1" dump
--

--
-- PostgreSQL database dump
--

\restrict 2wc1uyqwtm0xZNFbfh5xpCNOFB0xkNrOa5fGEPTThLwT8En22fFegksTaOeYLbg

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
-- Name: template1; Type: DATABASE; Schema: -; Owner: payment_db_user
--

CREATE DATABASE template1 WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE template1 OWNER TO payment_db_user;

\unrestrict 2wc1uyqwtm0xZNFbfh5xpCNOFB0xkNrOa5fGEPTThLwT8En22fFegksTaOeYLbg
\connect template1
\restrict 2wc1uyqwtm0xZNFbfh5xpCNOFB0xkNrOa5fGEPTThLwT8En22fFegksTaOeYLbg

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
-- Name: DATABASE template1; Type: COMMENT; Schema: -; Owner: payment_db_user
--

COMMENT ON DATABASE template1 IS 'default template for new databases';


--
-- Name: template1; Type: DATABASE PROPERTIES; Schema: -; Owner: payment_db_user
--

ALTER DATABASE template1 IS_TEMPLATE = true;


\unrestrict 2wc1uyqwtm0xZNFbfh5xpCNOFB0xkNrOa5fGEPTThLwT8En22fFegksTaOeYLbg
\connect template1
\restrict 2wc1uyqwtm0xZNFbfh5xpCNOFB0xkNrOa5fGEPTThLwT8En22fFegksTaOeYLbg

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
-- Name: DATABASE template1; Type: ACL; Schema: -; Owner: payment_db_user
--

REVOKE CONNECT,TEMPORARY ON DATABASE template1 FROM PUBLIC;
GRANT CONNECT ON DATABASE template1 TO PUBLIC;


--
-- PostgreSQL database dump complete
--

\unrestrict 2wc1uyqwtm0xZNFbfh5xpCNOFB0xkNrOa5fGEPTThLwT8En22fFegksTaOeYLbg

--
-- Database "ewallet_payment_db" dump
--

--
-- PostgreSQL database dump
--

\restrict XLJDZT0iW1yHgE6a2nvoqgR0LzGgwyucvJnA3Wi8EMJAJYg1eT79fUeqYkrnfOS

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
-- Name: ewallet_payment_db; Type: DATABASE; Schema: -; Owner: payment_db_user
--

CREATE DATABASE ewallet_payment_db WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE ewallet_payment_db OWNER TO payment_db_user;

\unrestrict XLJDZT0iW1yHgE6a2nvoqgR0LzGgwyucvJnA3Wi8EMJAJYg1eT79fUeqYkrnfOS
\connect ewallet_payment_db
\restrict XLJDZT0iW1yHgE6a2nvoqgR0LzGgwyucvJnA3Wi8EMJAJYg1eT79fUeqYkrnfOS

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


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: aml_case_events; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.aml_case_events (
    id uuid NOT NULL,
    case_id uuid NOT NULL,
    actor_id character varying(100) NOT NULL,
    action character varying(32) NOT NULL,
    reason character varying(1000) NOT NULL,
    created_at timestamp with time zone NOT NULL
);


ALTER TABLE public.aml_case_events OWNER TO payment_db_user;

--
-- Name: aml_cases; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.aml_cases (
    id uuid NOT NULL,
    transaction_id character varying(100) NOT NULL,
    customer_id character varying(100),
    status character varying(32) NOT NULL,
    reason character varying(1000) NOT NULL,
    assigned_to character varying(100),
    created_by character varying(100) NOT NULL,
    sla_due_at timestamp with time zone NOT NULL,
    created_at timestamp with time zone NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    closed_at timestamp with time zone,
    version bigint DEFAULT 0 NOT NULL
);


ALTER TABLE public.aml_cases OWNER TO payment_db_user;

--
-- Name: bank_accounts; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.bank_accounts (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    bank_id character varying(36) NOT NULL,
    account_number character varying(50) NOT NULL,
    account_holder_name character varying(100) NOT NULL,
    is_verified boolean DEFAULT false NOT NULL,
    is_default boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.bank_accounts OWNER TO payment_db_user;

--
-- Name: banks; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.banks (
    id character varying(36) NOT NULL,
    code character varying(20) NOT NULL,
    name character varying(100) NOT NULL,
    short_name character varying(50) NOT NULL,
    bin character varying(10) NOT NULL,
    logo_url character varying(255),
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.banks OWNER TO payment_db_user;

--
-- Name: beneficiaries; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.beneficiaries (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    beneficiary_user_id character varying(36),
    beneficiary_phone character varying(15),
    nickname character varying(100),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    full_name character varying(100),
    bank_code character varying(20),
    account_number character varying(50),
    beneficiary_wallet_id character varying(36)
);


ALTER TABLE public.beneficiaries OWNER TO payment_db_user;

--
-- Name: bill_subscriptions; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.bill_subscriptions (
    id uuid NOT NULL,
    user_id character varying(36) NOT NULL,
    wallet_id character varying(36) NOT NULL,
    bill_type character varying(50) NOT NULL,
    customer_code character varying(100) NOT NULL,
    provider_code character varying(50) NOT NULL,
    auto_debit_day integer DEFAULT 5 NOT NULL,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    last_deducted_at timestamp without time zone,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.bill_subscriptions OWNER TO payment_db_user;

--
-- Name: bills; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.bills (
    id character varying(36) NOT NULL,
    user_id character varying(36),
    bill_id character varying(64) NOT NULL,
    service_type character varying(30) NOT NULL,
    provider_code character varying(50) NOT NULL,
    customer_code character varying(50) NOT NULL,
    customer_name character varying(100) NOT NULL,
    customer_address character varying(255),
    period character varying(30) NOT NULL,
    amount numeric(19,4) NOT NULL,
    fee numeric(19,4) DEFAULT 0 NOT NULL,
    due_date date NOT NULL,
    status character varying(20) DEFAULT 'UNPAID'::character varying NOT NULL,
    paid_at timestamp with time zone,
    paid_by_user_id character varying(36),
    transaction_id character varying(36),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.bills OWNER TO payment_db_user;

--
-- Name: cards; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.cards (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    card_number character varying(19) NOT NULL,
    masked_number character varying(25) NOT NULL,
    card_holder character varying(100) NOT NULL,
    card_type character varying(20) NOT NULL,
    card_tier character varying(50) NOT NULL,
    scheme character varying(20) NOT NULL,
    expiry_date character varying(10) NOT NULL,
    cvv character varying(4) NOT NULL,
    credit_limit numeric(19,4) DEFAULT 0 NOT NULL,
    available_limit numeric(19,4) DEFAULT 0 NOT NULL,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    color_scheme character varying(30) DEFAULT 'platinum'::character varying NOT NULL,
    is_physical boolean DEFAULT false NOT NULL,
    delivery_address character varying(255),
    online_payment boolean DEFAULT true NOT NULL,
    intl_payment boolean DEFAULT true NOT NULL,
    contactless boolean DEFAULT true NOT NULL,
    atm_withdraw boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.cards OWNER TO payment_db_user;

--
-- Name: cash_deposits; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.cash_deposits (
    id character varying(36) NOT NULL,
    deposit_code character varying(50) NOT NULL,
    account_number character varying(50) NOT NULL,
    customer_name character varying(100) NOT NULL,
    amount bigint NOT NULL,
    currency character varying(10) DEFAULT 'VND'::character varying NOT NULL,
    maker_id character varying(36) NOT NULL,
    checker_id character varying(36),
    branch_id character varying(50) DEFAULT 'BR_Q1'::character varying NOT NULL,
    status character varying(30) DEFAULT 'PENDING_APPROVAL'::character varying NOT NULL,
    idempotency_key character varying(100) NOT NULL,
    rejection_reason text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    approved_at timestamp with time zone,
    completed_at timestamp with time zone,
    CONSTRAINT cash_deposits_amount_check CHECK ((amount > 0)),
    CONSTRAINT chk_maker_checker CHECK (((((status)::text <> 'APPROVED'::text) AND ((status)::text <> 'COMPLETED'::text)) OR ((maker_id)::text <> (checker_id)::text)))
);


ALTER TABLE public.cash_deposits OWNER TO payment_db_user;

--
-- Name: cash_in_transit_orders; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.cash_in_transit_orders (
    id uuid NOT NULL,
    order_code character varying(50) NOT NULL,
    from_branch_id character varying(50) NOT NULL,
    to_branch_id character varying(50) NOT NULL,
    amount numeric(19,2) NOT NULL,
    currency character varying(10) DEFAULT 'VND'::character varying NOT NULL,
    transport_staff_name character varying(100) NOT NULL,
    seal_number character varying(100) NOT NULL,
    note character varying(255),
    status character varying(30) DEFAULT 'PENDING_APPROVAL'::character varying NOT NULL,
    created_by character varying(50) NOT NULL,
    approved_by character varying(50),
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    approved_at timestamp without time zone
);


ALTER TABLE public.cash_in_transit_orders OWNER TO payment_db_user;

--
-- Name: deposit_limits; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.deposit_limits (
    id integer NOT NULL,
    branch_id character varying(50) NOT NULL,
    max_auto_approve_amount bigint DEFAULT 50000000 NOT NULL,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.deposit_limits OWNER TO payment_db_user;

--
-- Name: deposit_limits_id_seq; Type: SEQUENCE; Schema: public; Owner: payment_db_user
--

CREATE SEQUENCE public.deposit_limits_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.deposit_limits_id_seq OWNER TO payment_db_user;

--
-- Name: deposit_limits_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: payment_db_user
--

ALTER SEQUENCE public.deposit_limits_id_seq OWNED BY public.deposit_limits.id;


--
-- Name: dispute_cases; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.dispute_cases (
    id uuid NOT NULL,
    transaction_id character varying(100) NOT NULL,
    customer_id character varying(100),
    dispute_type character varying(50) NOT NULL,
    reason character varying(1000) NOT NULL,
    status character varying(32) NOT NULL,
    refund_amount bigint NOT NULL,
    resolution_note character varying(1000),
    created_by character varying(100) NOT NULL,
    assigned_to character varying(100),
    resolved_by character varying(100),
    created_at timestamp with time zone NOT NULL,
    updated_at timestamp with time zone NOT NULL,
    resolved_at timestamp with time zone,
    version bigint DEFAULT 0 NOT NULL
);


ALTER TABLE public.dispute_cases OWNER TO payment_db_user;

--
-- Name: dispute_events; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.dispute_events (
    id uuid NOT NULL,
    dispute_id uuid NOT NULL,
    actor_id character varying(100) NOT NULL,
    action character varying(50) NOT NULL,
    note character varying(1000),
    created_at timestamp with time zone NOT NULL
);


ALTER TABLE public.dispute_events OWNER TO payment_db_user;

--
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: payment_db_user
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


ALTER TABLE public.flyway_schema_history OWNER TO payment_db_user;

--
-- Name: funding_sources; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.funding_sources (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    source_type character varying(30) NOT NULL,
    source_ref_id character varying(36) NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    priority integer DEFAULT 1 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.funding_sources OWNER TO payment_db_user;

--
-- Name: loan_contracts; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.loan_contracts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id character varying(36) NOT NULL,
    wallet_id character varying(36) NOT NULL,
    contract_number character varying(50) NOT NULL,
    product_type character varying(50) NOT NULL,
    product_name character varying(100) NOT NULL,
    principal_amount numeric(19,2) NOT NULL,
    annual_interest_rate numeric(5,2) NOT NULL,
    term_months integer NOT NULL,
    total_interest numeric(19,2) NOT NULL,
    total_repayment numeric(19,2) NOT NULL,
    remaining_principal numeric(19,2) NOT NULL,
    monthly_payment numeric(19,2) NOT NULL,
    purpose character varying(255),
    status character varying(20) DEFAULT 'DISBURSED'::character varying NOT NULL,
    disbursed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    first_due_date date,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    approved_by character varying(50),
    approved_at timestamp with time zone,
    reject_reason character varying(255),
    cic_group integer DEFAULT 1,
    cic_group_name character varying(100) DEFAULT 'Nhóm 1 - Nợ đủ tiêu chuẩn'::character varying,
    overdue_days integer DEFAULT 0,
    risk_provision_amount numeric(19,2) DEFAULT 0.00
);


ALTER TABLE public.loan_contracts OWNER TO payment_db_user;

--
-- Name: loan_schedule_items; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.loan_schedule_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    loan_contract_id uuid NOT NULL,
    term_number integer NOT NULL,
    due_date date NOT NULL,
    principal_amount numeric(19,2) NOT NULL,
    interest_amount numeric(19,2) NOT NULL,
    total_amount numeric(19,2) NOT NULL,
    remaining_balance numeric(19,2) NOT NULL,
    status character varying(20) DEFAULT 'UPCOMING'::character varying NOT NULL,
    paid_date date,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.loan_schedule_items OWNER TO payment_db_user;

--
-- Name: lottery_draws; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.lottery_draws (
    id character varying(36) NOT NULL,
    game_name character varying(50) NOT NULL,
    draw_period character varying(50) NOT NULL,
    draw_date character varying(50) NOT NULL,
    winning_numbers character varying(100) NOT NULL,
    special_number integer,
    jackpot1_amount bigint DEFAULT '12000000000'::bigint NOT NULL,
    jackpot2_amount bigint,
    winners_j1 integer DEFAULT 0 NOT NULL,
    winners_j2 integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.lottery_draws OWNER TO payment_db_user;

--
-- Name: lottery_tickets; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.lottery_tickets (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    ticket_code character varying(50) NOT NULL,
    game_name character varying(50) NOT NULL,
    draw_period character varying(50) NOT NULL,
    selected_numbers character varying(100) NOT NULL,
    amount bigint NOT NULL,
    quantity integer DEFAULT 1 NOT NULL,
    status character varying(50) DEFAULT 'PENDING_DRAW'::character varying NOT NULL,
    winning_amount bigint DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.lottery_tickets OWNER TO payment_db_user;

--
-- Name: money_requests; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.money_requests (
    id character varying(36) NOT NULL,
    requester_id character varying(36) NOT NULL,
    target_user_id character varying(36) NOT NULL,
    amount bigint NOT NULL,
    status character varying(20) DEFAULT 'PENDING'::character varying NOT NULL,
    note text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    expires_at timestamp with time zone NOT NULL,
    CONSTRAINT money_requests_amount_check CHECK ((amount > 0))
);


ALTER TABLE public.money_requests OWNER TO payment_db_user;

--
-- Name: outbox_events; Type: TABLE; Schema: public; Owner: payment_db_user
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


ALTER TABLE public.outbox_events OWNER TO payment_db_user;

--
-- Name: savings_accounts; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.savings_accounts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id character varying(36) NOT NULL,
    wallet_id character varying(36) NOT NULL,
    account_number character varying(50) NOT NULL,
    product_type character varying(50) NOT NULL,
    product_name character varying(100) NOT NULL,
    principal numeric(19,2) NOT NULL,
    interest_rate numeric(5,2) NOT NULL,
    term_months integer NOT NULL,
    expected_interest numeric(19,2) NOT NULL,
    accrued_interest numeric(19,2) DEFAULT 0,
    rollover_type character varying(30) DEFAULT 'AUTO_ROLLOVER_ALL'::character varying,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    start_date date NOT NULL,
    maturity_date date NOT NULL,
    settled_date timestamp with time zone,
    settled_amount numeric(19,2),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.savings_accounts OWNER TO payment_db_user;

--
-- Name: scheduled_transfers; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.scheduled_transfers (
    id character varying(36) NOT NULL,
    source_user_id character varying(36) NOT NULL,
    target_user_id character varying(36) NOT NULL,
    target_phone_number character varying(20),
    target_customer_name character varying(100),
    amount bigint NOT NULL,
    currency character varying(10) DEFAULT 'VND'::character varying NOT NULL,
    note character varying(255),
    frequency character varying(20) DEFAULT 'ONCE'::character varying NOT NULL,
    day_of_month integer,
    next_execution_at timestamp with time zone NOT NULL,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    last_executed_at timestamp with time zone,
    last_transaction_id character varying(36),
    failure_reason character varying(255),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.scheduled_transfers OWNER TO payment_db_user;

--
-- Name: telco_topups; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.telco_topups (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    phone_number character varying(20) NOT NULL,
    telco_code character varying(30) NOT NULL,
    topup_amount numeric(19,4) NOT NULL,
    discount_amount numeric(19,4) DEFAULT 0 NOT NULL,
    net_amount numeric(19,4) NOT NULL,
    status character varying(20) DEFAULT 'SUCCESS'::character varying NOT NULL,
    transaction_id character varying(36),
    serial_number character varying(64),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.telco_topups OWNER TO payment_db_user;

--
-- Name: transactions; Type: TABLE; Schema: public; Owner: payment_db_user
--

CREATE TABLE public.transactions (
    id character varying(36) NOT NULL,
    transaction_code character varying(50) NOT NULL,
    source_wallet_id character varying(36),
    target_wallet_id character varying(36),
    sender_id character varying(36),
    receiver_id character varying(36),
    amount bigint NOT NULL,
    fee bigint DEFAULT 0 NOT NULL,
    currency character varying(10) DEFAULT 'VND'::character varying NOT NULL,
    type character varying(30) NOT NULL,
    status character varying(30) NOT NULL,
    idempotency_key character varying(100),
    failure_reason text,
    note text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    version bigint DEFAULT 0 NOT NULL,
    source_balance_after bigint,
    target_balance_after bigint,
    CONSTRAINT transactions_amount_check CHECK ((amount > 0))
);


ALTER TABLE public.transactions OWNER TO payment_db_user;

--
-- Name: COLUMN transactions.source_balance_after; Type: COMMENT; Schema: public; Owner: payment_db_user
--

COMMENT ON COLUMN public.transactions.source_balance_after IS 'Số dư ví nguồn sau giao dịch (snapshot từ Wallet Service)';


--
-- Name: COLUMN transactions.target_balance_after; Type: COMMENT; Schema: public; Owner: payment_db_user
--

COMMENT ON COLUMN public.transactions.target_balance_after IS 'Số dư ví đích sau giao dịch (snapshot từ Wallet Service)';


--
-- Name: deposit_limits id; Type: DEFAULT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.deposit_limits ALTER COLUMN id SET DEFAULT nextval('public.deposit_limits_id_seq'::regclass);


--
-- Data for Name: aml_case_events; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.aml_case_events (id, case_id, actor_id, action, reason, created_at) FROM stdin;
\.


--
-- Data for Name: aml_cases; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.aml_cases (id, transaction_id, customer_id, status, reason, assigned_to, created_by, sla_due_at, created_at, updated_at, closed_at, version) FROM stdin;
\.


--
-- Data for Name: bank_accounts; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.bank_accounts (id, user_id, bank_id, account_number, account_holder_name, is_verified, is_default, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: banks; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.banks (id, code, name, short_name, bin, logo_url, is_active, created_at) FROM stdin;
bank-vcb	VCB	Ngân hàng TMCP Ngoại thương Việt Nam	Vietcombank	970436	https://cdn.senhongbank.vn/banks/vcb.png	t	2026-11-26 09:31:40.802648+00
bank-ctg	CTG	Ngân hàng TMCP Công thương Việt Nam	VietinBank	970415	https://cdn.senhongbank.vn/banks/ctg.png	t	2026-11-26 09:31:40.802648+00
bank-bidv	BIDV	Ngân hàng TMCP Đầu tư và Phát triển Việt Nam	BIDV	970418	https://cdn.senhongbank.vn/banks/bidv.png	t	2026-11-26 09:31:40.802648+00
bank-mbb	MBB	Ngân hàng TMCP Quân đội	MBBank	970422	https://cdn.senhongbank.vn/banks/mbb.png	t	2026-11-26 09:31:40.802648+00
bank-tcb	TCB	Ngân hàng TMCP Kỹ thương Việt Nam	Techcombank	970407	https://cdn.senhongbank.vn/banks/tcb.png	t	2026-11-26 09:31:40.802648+00
bank-acb	ACB	Ngân hàng TMCP Á Châu	ACB	970416	https://cdn.senhongbank.vn/banks/acb.png	t	2026-11-26 09:31:40.802648+00
bank-vpb	VPB	Ngân hàng TMCP Việt Nam Thịnh Vượng	VPBank	970432	https://cdn.senhongbank.vn/banks/vpb.png	t	2026-11-26 09:31:40.802648+00
bank-tpb	TPB	Ngân hàng TMCP Tiên Phong	TPBank	970423	https://cdn.senhongbank.vn/banks/tpb.png	t	2026-11-26 09:31:40.802648+00
bank-stb	STB	Ngân hàng TMCP Sài Gòn Thương Tín	Sacombank	970403	https://cdn.senhongbank.vn/banks/stb.png	t	2026-11-26 09:31:40.802648+00
bank-hdb	HDB	Ngân hàng TMCP Phát triển TP.HCM	HDBank	970437	https://cdn.senhongbank.vn/banks/hdb.png	t	2026-11-26 09:31:40.802648+00
bank-sen	SENBANK	Ngân hàng Số Sen Hồng Core Banking	Sen Hồng Bank	970499	https://cdn.senhongbank.vn/banks/senbank.png	t	2026-11-26 09:31:40.802648+00
\.


--
-- Data for Name: beneficiaries; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.beneficiaries (id, user_id, beneficiary_user_id, beneficiary_phone, nickname, created_at, full_name, bank_code, account_number, beneficiary_wallet_id) FROM stdin;
0b15dc94-515c-4c0d-9f5a-83bd3b3221d7	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	\N	\N	TEST XOA TK ZCODE	2026-11-27 05:28:12.973819+00	\N	SENHONG	0399000777	092f2a19-3a29-472f-a339-389553f8ab63
0e30f5ff-1e7f-4628-a45f-f2f63a4bf280	4c593659-5b96-470e-9198-35b39e60cf07	\N	\N	., BÙI VĂN DĨ	2026-11-27 08:06:47.382097+00	\N	SENHONG	0987654321	67b93b63-179c-4a5e-8532-a7cfbbb4baab
3b0bac25-0ed6-44ff-9416-3d17a1b60541	4c593659-5b96-470e-9198-35b39e60cf07	\N	\N	Tran Thi B E2E Real	2026-11-27 08:12:18.883288+00	\N	SENHONG	0926369504	f1c61588-fe48-4103-a550-d1b84b642777
5859e2b1-2139-459b-803e-4a54acdd170d	7854faf9-eb1c-4a85-b283-fba5ef49927c	\N	\N	Alice Nguyen	2026-11-28 01:55:08.297337+00	\N	SENHONG	0901234567	11111111-1111-1111-1111-111111111111
b4c9725c-4eef-4a43-81d8-3d86352ce0e7	48e206f3-9b4a-492b-9afe-b089b27ee83c	\N	\N	Bob Tran	2026-11-28 19:08:53.216796+00	\N	SENHONG	0909876543	22222222-2222-2222-2222-222222222222
44d2da2c-423a-475a-adf5-289ec78eb979	48e206f3-9b4a-492b-9afe-b089b27ee83c	\N	\N	n	2026-12-03 17:52:01.002273+00	\N	Ví Sen Hồng	0987654321	0987654321
\.


--
-- Data for Name: bill_subscriptions; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.bill_subscriptions (id, user_id, wallet_id, bill_type, customer_code, provider_code, auto_debit_day, status, last_deducted_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: bills; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.bills (id, user_id, bill_id, service_type, provider_code, customer_code, customer_name, customer_address, period, amount, fee, due_date, status, paid_at, paid_by_user_id, transaction_id, created_at, updated_at) FROM stdin;
8f5e4bbe-ad3c-4f5f-b908-990da54ca52e	\N	BILL-WAT-202611-3066	WATER	SAWACO	WATER001	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	245000.0000	0.0000	2026-12-05	UNPAID	\N	\N	\N	2026-11-28 13:01:57.61284+00	2026-11-28 13:01:57.612875+00
3b79d2db-83d1-431c-85e2-4707138280b2	\N	BILL-ELE-202611-16606	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-05	PAID	2026-11-28 13:01:57.711004+00	a11ce000-0000-0000-0000-000000000001	56bb8359-752d-404e-b5cb-02f281c83b21	2026-11-28 13:01:57.564029+00	2026-11-28 13:01:57.719726+00
46a6da95-28b8-40d2-b185-196c3176d31f	\N	BILL-ELE-202611-16606-1	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-05	PAID	2026-11-28 13:16:29.405063+00	a11ce000-0000-0000-0000-000000000001	9b1e530d-b066-4463-b057-ecb6d2e6e511	2026-11-28 13:16:28.569598+00	2026-11-28 13:16:29.40713+00
711dd95d-209f-427b-a743-e635dd4f81a3	\N	BILL-ELE-202611-16606-2	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-05	PAID	2026-11-28 13:18:24.99975+00	a11ce000-0000-0000-0000-000000000001	fab37282-ff34-41ac-a5f3-86604b0bc709	2026-11-28 13:18:24.264929+00	2026-11-28 13:18:25.000537+00
85cd21fa-211b-4a1f-8194-89c621167039	\N	BILL-ELE-202611-16606-3	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-07	PAID	2026-11-30 00:25:44.825894+00	a11ce000-0000-0000-0000-000000000001	1f0da903-9840-4f3b-bfac-b1a58c391f0d	2026-11-30 00:25:44.408492+00	2026-11-30 00:25:44.831535+00
b5813057-d36c-443d-b402-36b6390dca5c	\N	BILL-ELE-202611-16606-4	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-07	PAID	2026-11-30 00:28:47.988674+00	a11ce000-0000-0000-0000-000000000001	06d43f12-de02-40ef-9e89-f0ea6d96d5d2	2026-11-30 00:28:47.786133+00	2026-11-30 00:28:47.991612+00
207d62de-8aed-4d76-b00f-28e777eafc86	\N	BILL-ELE-202611-16606-5	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-07	PAID	2026-11-30 00:31:15.660955+00	a11ce000-0000-0000-0000-000000000001	e7199c34-f954-47cb-81da-7133fbb6e1c3	2026-11-30 00:31:15.451699+00	2026-11-30 00:31:15.663012+00
1aed8bb3-becd-46d5-94ae-dabf850fe4a1	\N	BILL-ELE-202611-16606-6	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 11/2026	485000.0000	0.0000	2026-12-07	PAID	2026-11-30 06:53:36.398969+00	a11ce000-0000-0000-0000-000000000001	737daf72-35ae-4e34-aa93-a8e080cbdb87	2026-11-30 06:53:35.152146+00	2026-11-30 06:53:36.401391+00
de5ec9d5-8359-48aa-89b5-9911d3b33910	\N	BILL-ELE-202612-16606	ELECTRICITY	EVN_HANOI	PE0100088921	NGUYỄN VĂN AN	Số 123 Đường Điện Biên Phủ, Phường Đa Kao, Quận 1, TP. Hồ Chí Minh	Kỳ 12/2026	485000.0000	0.0000	2026-12-09	PAID	2026-12-03 12:46:28.882417+00	a11ce000-0000-0000-0000-000000000001	4019d11c-49c7-4423-a421-9ebea153d0d8	2026-12-02 14:12:34.685831+00	2026-12-03 12:46:28.915211+00
\.


--
-- Data for Name: cards; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.cards (id, user_id, card_number, masked_number, card_holder, card_type, card_tier, scheme, expiry_date, cvv, credit_limit, available_limit, status, color_scheme, is_physical, delivery_address, online_payment, intl_payment, contactless, atm_withdraw, created_at, updated_at) FROM stdin;
675e09f4-306b-443d-a91c-c47c1eb9e23a	key-check	4288998985359561	•••• •••• •••• 9561	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	408	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-26 09:51:22.327009+00	2026-11-26 09:51:22.327127+00
18c6f58b-9ae3-48eb-9873-3dbb2ba334e3	key-check	9704227338415648	•••• •••• •••• 5648	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	681	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-26 09:51:22.347857+00	2026-11-26 09:51:22.347891+00
98250c5f-b70e-45bd-9e70-8476fc89eb42	key-check	4791009590894610	•••• •••• •••• 4610	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	104	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-26 09:51:22.348967+00	2026-11-26 09:51:22.349003+00
6aca80ae-2661-4370-8b83-5d94a716d41e	key-check-2	4288992539709967	•••• •••• •••• 9967	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	894	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-26 09:53:19.761647+00	2026-11-26 09:53:19.761667+00
31a927d5-e6db-4f25-8412-84e3805b863b	key-check-2	9704228542785933	•••• •••• •••• 5933	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	023	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-26 09:53:19.762769+00	2026-11-26 09:53:19.7628+00
e9f7046f-a0f1-427c-bc09-2bf1907ca7a9	key-check-2	4791007190237909	•••• •••• •••• 7909	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	253	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-26 09:53:19.763647+00	2026-11-26 09:53:19.763673+00
9e5d1260-b4e5-4d38-b88f-8903e5b89a25	key-check-3	4288997987656586	•••• •••• •••• 6586	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	691	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-26 09:53:27.02736+00	2026-11-26 09:53:27.027391+00
789ca17b-5774-4cdf-ae3a-a7c1eb41f9a2	key-check-3	9704228769948602	•••• •••• •••• 8602	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	936	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-26 09:53:27.028298+00	2026-11-26 09:53:27.028343+00
1612bc17-15c0-4bab-b3c5-349f29f2d20e	key-check-3	4791003440526639	•••• •••• •••• 6639	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	980	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-26 09:53:27.029162+00	2026-11-26 09:53:27.029189+00
33d221b2-98c8-4a6a-9e6f-10ada0cf65b3	key-check-4	4288993992238452	•••• •••• •••• 8452	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	444	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-26 09:53:41.191285+00	2026-11-26 09:53:41.191322+00
9da3ac0a-d56c-41a2-8bd1-8e9f2712560a	key-check-4	9704221177415306	•••• •••• •••• 5306	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	174	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-26 09:53:41.192307+00	2026-11-26 09:53:41.192366+00
a5a88483-602a-4216-8ba7-ee4bef79e76e	key-check-4	4791002893215757	•••• •••• •••• 5757	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	040	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-26 09:53:41.193034+00	2026-11-26 09:53:41.193059+00
eb4c3bf8-8ac7-4e3f-9c0d-28e8ac531914	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	4288998891562779	•••• •••• •••• 2779	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	418	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-26 10:37:20.685995+00	2026-11-26 10:37:20.686084+00
846b025c-19ac-40ec-884b-5216da833855	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	9704225748095638	•••• •••• •••• 5638	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	253	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-26 10:37:20.687806+00	2026-11-26 10:37:20.687838+00
1784be77-88f0-4d4c-8c68-b7fa4187f550	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	4791007000518456	•••• •••• •••• 8456	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	046	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-26 10:37:20.688807+00	2026-11-26 10:37:20.688835+00
44d54c33-af17-4390-a378-8e9ae76067b9	4c593659-5b96-470e-9198-35b39e60cf07	4288994549841053	•••• •••• •••• 1053	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	801	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-27 08:02:04.968978+00	2026-11-27 08:02:04.969+00
065330ed-715d-49ee-882e-7f384ef4f40c	4c593659-5b96-470e-9198-35b39e60cf07	9704220962729327	•••• •••• •••• 9327	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	457	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-27 08:02:04.971419+00	2026-11-27 08:02:04.971438+00
668ca075-efb6-49c4-9234-8dff5504e67b	4c593659-5b96-470e-9198-35b39e60cf07	4791000192901754	•••• •••• •••• 1754	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	661	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-27 08:02:04.972592+00	2026-11-27 08:02:04.972612+00
bf58cade-7774-460a-8cfe-30fa2863a389	7854faf9-eb1c-4a85-b283-fba5ef49927c	4288991660585196	•••• •••• •••• 5196	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	486	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-28 01:22:30.538687+00	2026-11-28 01:22:30.539031+00
2241a379-2dbd-4194-92fb-c404d9cd4bd4	7854faf9-eb1c-4a85-b283-fba5ef49927c	9704220724405521	•••• •••• •••• 5521	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	296	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-28 01:22:30.583459+00	2026-11-28 01:22:30.583508+00
fb972947-1fb5-44a5-81bd-c77ffb629ed5	7854faf9-eb1c-4a85-b283-fba5ef49927c	4791006231584287	•••• •••• •••• 4287	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	146	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-28 01:22:30.585689+00	2026-11-28 01:22:30.585759+00
a128d1f4-9e05-4f02-8b3b-f5fa2150e7a4	a11ce000-0000-0000-0000-000000000001	4288990366959788	•••• •••• •••• 9788	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	740	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-28 06:47:31.02425+00	2026-11-28 06:47:31.0244+00
c54ddbac-cf26-4eed-b259-b71e79f5512e	a11ce000-0000-0000-0000-000000000001	9704223621331097	•••• •••• •••• 1097	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	966	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-28 06:47:31.048343+00	2026-11-28 06:47:31.048386+00
72cf76f5-3d26-4577-80fa-f59466f6c5b1	a11ce000-0000-0000-0000-000000000001	4791001515455155	•••• •••• •••• 5155	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	254	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-28 06:47:31.049627+00	2026-11-28 06:47:31.04966+00
0283da26-3069-4da3-aa8b-0f0b11ac4cf9	48e206f3-9b4a-492b-9afe-b089b27ee83c	4288992008860549	•••• •••• •••• 0549	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	414	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-28 12:35:06.356813+00	2026-11-28 12:35:06.35692+00
86708e4a-e128-4042-b730-5717c108ebe9	48e206f3-9b4a-492b-9afe-b089b27ee83c	9704221039931862	•••• •••• •••• 1862	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	100	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-28 12:35:06.385982+00	2026-11-28 12:35:06.386003+00
989f6a1f-7b95-48b1-8503-9b6187af1388	48e206f3-9b4a-492b-9afe-b089b27ee83c	4791008757768294	•••• •••• •••• 8294	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	925	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-28 12:35:06.38701+00	2026-11-28 12:35:06.38703+00
373d4461-ba78-4233-9e12-2574ce4513ba	a11ce000-0000-0000-0000-000000000001	4791003036319522	•••• •••• •••• 9522	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	345	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	f	2026-11-28 13:02:00.609189+00	2026-11-28 13:02:00.751615+00
1724ff81-c59b-478c-bd3e-3854e8bcad02	a11ce000-0000-0000-0000-000000000001	4791005092082993	•••• •••• •••• 2993	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	470	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	f	2026-11-30 00:28:48.850631+00	2026-11-30 00:28:49.051309+00
96dc42d0-d740-49f6-98d8-c30e15788fb7	a11ce000-0000-0000-0000-000000000001	4791009768356616	•••• •••• •••• 6616	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	037	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	t	2026-11-28 13:02:00.811672+00	2026-11-28 13:02:01.076389+00
508ce8a1-a313-4c01-8bbf-3a16aa7c7ff6	a11ce000-0000-0000-0000-000000000001	4791003990061987	•••• •••• •••• 1987	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	213	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	f	2026-11-28 13:16:30.462842+00	2026-11-28 13:16:30.622087+00
99a1dbb2-0726-4c21-af89-c620983f4f57	a11ce000-0000-0000-0000-000000000001	4791003490078242	•••• •••• •••• 8242	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	923	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	t	2026-11-28 13:16:30.696322+00	2026-11-28 13:16:30.866053+00
76a5f33d-50fa-431c-87b7-b37a1dbdcf10	a11ce000-0000-0000-0000-000000000001	4791007524580388	•••• •••• •••• 0388	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	008	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	f	2026-11-28 13:18:26.428962+00	2026-11-28 13:18:27.689666+00
db3ba72b-59e0-4438-b9d7-bc3a75ef348d	a11ce000-0000-0000-0000-000000000001	4791005708755529	•••• •••• •••• 5529	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	900	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	t	2026-11-28 13:18:27.741618+00	2026-11-28 13:18:27.82377+00
40b23812-a72a-43e0-bedf-5fdddcb22d64	a11ce000-0000-0000-0000-000000000001	4791001589466377	•••• •••• •••• 6377	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	306	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	f	2026-11-30 00:25:46.043406+00	2026-11-30 00:25:46.25387+00
f1c3632e-4f7e-44c4-b9fc-d910c5060841	a11ce000-0000-0000-0000-000000000001	4791004194318306	•••• •••• •••• 8306	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	059	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	t	2026-11-30 00:28:49.172734+00	2026-11-30 00:28:49.333832+00
79b89f95-e1b1-4a2f-8a8d-b9bcabc72e9e	a11ce000-0000-0000-0000-000000000001	4791007018817718	•••• •••• •••• 7718	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	849	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	t	2026-11-30 00:25:46.314495+00	2026-11-30 00:25:46.447694+00
38dc6b6e-21e7-4038-a4f1-3b9acfdce764	a11ce000-0000-0000-0000-000000000001	4791001425411694	•••• •••• •••• 1694	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	873	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	f	2026-11-30 00:31:16.624238+00	2026-11-30 00:31:16.819332+00
0464782d-43e9-4bb4-8240-9ac2899901cb	a11ce000-0000-0000-0000-000000000001	4791007122312325	•••• •••• •••• 2325	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	958	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	t	t	2026-11-30 00:31:16.909739+00	2026-11-30 00:31:17.238459+00
fc38ffec-8677-4a0a-8715-1c0954e19f0b	c3333333-3333-3333-3333-333333333333	4288990913498215	•••• •••• •••• 8215	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	152	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-30 01:35:56.830239+00	2026-11-30 01:35:56.830255+00
733d7936-049d-46dc-9272-e0250ae091a1	c3333333-3333-3333-3333-333333333333	9704229087394610	•••• •••• •••• 4610	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	052	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-30 01:35:56.83166+00	2026-11-30 01:35:56.831681+00
2fb62539-6e7a-4271-8db7-b662040a79a5	c3333333-3333-3333-3333-333333333333	4791004456041984	•••• •••• •••• 1984	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	506	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-30 01:35:56.832506+00	2026-11-30 01:35:56.83253+00
9f860e67-a1de-4a94-abe2-f763d730bb49	c4444444-4444-4444-4444-444444444444	4288998772702270	•••• •••• •••• 2270	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	490	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-30 06:02:48.082532+00	2026-11-30 06:02:48.082679+00
fa516756-9324-4dcc-a72e-b0ddf65f0501	c4444444-4444-4444-4444-444444444444	9704223855182737	•••• •••• •••• 2737	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	036	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-30 06:02:48.116795+00	2026-11-30 06:02:48.116844+00
d9c73249-b9a3-4d29-be1b-c9982619788e	c4444444-4444-4444-4444-444444444444	4791009552319028	•••• •••• •••• 9028	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	555	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-30 06:02:48.118325+00	2026-11-30 06:02:48.118369+00
ebb8a5e1-3b6d-4abc-99fe-a5cd0efd1121	3c17841d-4128-4941-bff3-224e43f82845	4288998861227593	•••• •••• •••• 7593	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	11/31	323	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-11-30 06:13:24.298203+00	2026-11-30 06:13:24.29822+00
007c5c4b-8142-4e72-a2dc-e3550c7c312a	3c17841d-4128-4941-bff3-224e43f82845	9704220472134406	•••• •••• •••• 4406	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	11/31	763	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-11-30 06:13:24.29932+00	2026-11-30 06:13:24.29934+00
b473cdcf-fa1b-411e-851d-daf35ccab6b9	3c17841d-4128-4941-bff3-224e43f82845	4791000691363621	•••• •••• •••• 3621	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	11/31	141	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-11-30 06:13:24.300437+00	2026-11-30 06:13:24.300464+00
e21c73c3-4be6-4685-ad7c-d0695e8f72dc	a918bf01-fd79-49f0-b8fc-3b0967e12112	4288994155803637	•••• •••• •••• 3637	CHỦ THẺ SEN HỒNG	credit	THẺ TÍN DỤNG QUỐC TẾ	VISA	12/31	389	150000000.0000	112500000.0000	ACTIVE	platinum	t	\N	t	t	t	t	2026-12-03 14:25:57.334416+00	2026-12-03 14:25:57.334515+00
8541b89e-8756-47ac-a2b2-e9d51b6f4fc2	a918bf01-fd79-49f0-b8fc-3b0967e12112	9704225708651354	•••• •••• •••• 1354	CHỦ THẺ SEN HỒNG	debit	THẺ GHI NỢ NỘI ĐỊA	NAPAS	12/31	579	100000000.0000	12580000.0000	ACTIVE	napas	f	\N	t	f	t	t	2026-12-03 14:25:57.355617+00	2026-12-03 14:25:57.355648+00
97d0cc3c-2a63-4e55-9c0c-f9ba1690594c	a918bf01-fd79-49f0-b8fc-3b0967e12112	4791004164635192	•••• •••• •••• 5192	CHỦ THẺ SEN HỒNG	virtual	THẺ ẢO THANH TOÁN ONLINE	VISA	12/31	122	50000000.0000	50000000.0000	ACTIVE	virtual	f	\N	t	t	f	f	2026-12-03 14:25:57.356669+00	2026-12-03 14:25:57.356708+00
\.


--
-- Data for Name: cash_deposits; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.cash_deposits (id, deposit_code, account_number, customer_name, amount, currency, maker_id, checker_id, branch_id, status, idempotency_key, rejection_reason, created_at, approved_at, completed_at) FROM stdin;
afafa50b-fa92-4bc4-95e6-de0a72f58c3c	DEP-1795689607005-649	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	BUI VAN DI	20000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	dep_fe_1795689606983_3434	\N	2026-11-26 10:40:08.600651+00	2026-11-26 10:40:07.007121+00	2026-11-26 10:40:07.007125+00
2ae867ed-eb0d-4edb-82ed-b365775b6f2e	DEP-1795689696953-985	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	BUI VAN DI	2000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	dep_fe_1795689696940_1571	\N	2026-11-26 10:41:36.986061+00	2026-11-26 10:41:36.953595+00	2026-11-26 10:41:36.953598+00
f8c90654-7522-418c-94c9-7aebe7ab20a6	DEP-1795766290264-448	9bb51c1e-6a50-4a82-a2fe-b8383937974c	BÙI VĂN DĨ	50000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	dep_fe_1795766290230_5475	\N	2026-11-27 07:58:10.616761+00	2026-11-27 07:58:10.26617+00	2026-11-27 07:58:10.266172+00
feaa25ff-ea52-4393-8ccc-47c15c48d646	DEP-1795766328783-978	9bb51c1e-6a50-4a82-a2fe-b8383937974c	BÙI VĂN DĨ	200000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	dep_fe_1795766328773_5161	\N	2026-11-27 07:58:48.785359+00	2026-11-27 07:58:59.493224+00	2026-11-27 07:58:59.493228+00
4d715a48-b713-4f8d-a892-38d7ea19a30d	DEP-1795829320227-957	67b93b63-179c-4a5e-8532-a7cfbbb4baab	., BÙI VĂN DĨ	20000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	FAILED	dep_fe_1795829320210_8784	\N	2026-11-28 01:28:52.474528+00	2026-11-28 01:28:40.254746+00	2026-11-28 01:28:40.254749+00
c5f8be77-b243-4e02-a77a-9849bb6f65a8	DEP-1795829320230-275	67b93b63-179c-4a5e-8532-a7cfbbb4baab	., BÙI VĂN DĨ	20000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	FAILED	dep_fe_1795829316966_7387	\N	2026-11-28 01:28:52.474528+00	2026-11-28 01:28:40.254751+00	2026-11-28 01:28:40.254751+00
83a2e53f-8306-4402-8e75-7ad57462fffa	DEP-1795829320230-634	67b93b63-179c-4a5e-8532-a7cfbbb4baab	., BÙI VĂN DĨ	20000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	FAILED	dep_fe_1795829319996_3031	\N	2026-11-28 01:28:52.474293+00	2026-11-28 01:28:40.254746+00	2026-11-28 01:28:40.254749+00
3d992c53-c313-4fe5-86b4-8480f8184f94	DEP-1795829320230-932	67b93b63-179c-4a5e-8532-a7cfbbb4baab	., BÙI VĂN DĨ	20000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	FAILED	dep_fe_1795829319466_1906	\N	2026-11-28 01:28:52.474731+00	2026-11-28 01:28:40.254746+00	2026-11-28 01:28:40.254749+00
480d03ec-a46a-4975-8bd9-5a8617c2c1ce	DEP-1795832346740-482	67b93b63-179c-4a5e-8532-a7cfbbb4baab	BÙI VĂN DÍ	200000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	dep_fe_1795832346725_7477	\N	2026-11-28 02:19:06.74313+00	2026-11-28 02:19:14.358607+00	2026-11-28 02:19:14.358613+00
ed87a8e4-0119-4f59-8d3f-e625529ae007	DEP-1795851038709-580	11111111-1111-1111-1111-111111111111	Alice Nguyen	10000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	dep_fe_1795851038519_4266	\N	2026-11-28 07:30:41.203624+00	2026-11-28 07:30:38.71269+00	2026-11-28 07:30:38.712721+00
0b198faa-3b09-4e6f-91e8-52822cea345a	DEP-1795851458182-122	11111111-1111-1111-1111-111111111111	Alice Nguyen	60000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	dep_fe_1795851458167_2570	\N	2026-11-28 07:37:38.186178+00	2026-11-28 07:38:02.785893+00	2026-11-28 07:38:02.785903+00
025ad94a-0bcc-44e2-8a05-27bb8ab91b0f	DEP-1795869459297-568	a9d85907-f1a4-4935-ae6a-4edd6298d2de	BÙI VĂN DÍ	50000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	dep_fe_1795869459024_1181	\N	2026-11-28 12:37:43.10443+00	2026-11-28 12:37:39.301286+00	2026-11-28 12:37:39.301288+00
10bd51b6-ce6d-4f9b-ab99-87b9dbe5ff74	DEP-1795869479208-639	a9d85907-f1a4-4935-ae6a-4edd6298d2de	BÙI VĂN DÍ	50000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	dep_fe_1795869479196_3887	\N	2026-11-28 12:37:59.255489+00	2026-11-28 12:37:59.208783+00	2026-11-28 12:37:59.208785+00
173e4081-8f04-4b8b-bfd7-fd1d581390be	DEP-1796020841929-595	0901234567	Alice Nguyen	5000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	idem_audit_5m_1796020841_27018	\N	2026-11-30 06:40:43.797924+00	2026-11-30 06:40:41.964497+00	2026-11-30 06:40:41.9645+00
8da8e67b-cf67-4e27-9631-4b3eda91dec2	DEP-1796020843988-421	0909876543	Bob Tran	80000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	idem_audit_80m_1796020843_4269	\N	2026-11-30 06:40:43.990523+00	2026-11-30 06:40:44.283341+00	2026-11-30 06:40:44.283347+00
7da3c03e-ece9-4af0-82bf-f519306423fe	DEP-1796020948079-244	baadf17e-43c3-4a67-9f25-3897ad658c14	NGUYỄN VĂN THẬT	500000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	e2e31_5738504	\N	2026-11-30 06:42:28.126493+00	2026-11-30 06:42:28.079392+00	2026-11-30 06:42:28.079394+00
685911fb-efeb-416d-885e-f93ba2617124	DEP-1796022412961-343	a9d85907-f1a4-4935-ae6a-4edd6298d2de	BÙI VĂN DĨ	200000000	VND	t0000002-0000-0000-0000-000000000002	m0000001-0000-0000-0000-000000000001	BR_HK	COMPLETED	dep_fe_1796022412947_8083	\N	2026-11-30 07:06:52.964694+00	2026-11-30 07:06:58.931534+00	2026-11-30 07:06:58.931536+00
14be0c00-fcb9-49a8-b5e0-ea5f18d3a46a	DEP-1796148559602-737	0901234567	Alice Nguyen	5000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	idem_audit_5m_1796148559_17006	\N	2026-12-01 18:09:19.883205+00	2026-12-01 18:09:19.606696+00	2026-12-01 18:09:19.606703+00
8cc6fdb8-a49b-41be-8e54-baf99222f4cd	DEP-1796148560040-458	0909876543	Bob Tran	80000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	idem_audit_80m_1796148559_12427	\N	2026-12-01 18:09:20.042353+00	2026-12-01 18:09:20.204218+00	2026-12-01 18:09:20.204224+00
4635d4fd-c3df-4490-a731-3f79859221b8	DEP-1796149549480-169	0901234567	Alice Nguyen	5000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	idem_audit_5m_1796149549_5413	\N	2026-12-01 18:25:49.526866+00	2026-12-01 18:25:49.480675+00	2026-12-01 18:25:49.480676+00
21304870-bf97-4669-a436-4fb58cf92d48	DEP-1796149549587-893	0909876543	Bob Tran	80000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	idem_audit_80m_1796149549_6928	\N	2026-12-01 18:25:49.589036+00	2026-12-01 18:25:49.720579+00	2026-12-01 18:25:49.720581+00
b3acb85b-5ba4-406c-a15c-8d11e686aa61	DEP-1796149937806-805	0901234567	Alice Nguyen	5000000	VND	t0000001-0000-0000-0000-000000000001	AUTO_RULE	BR_Q1	COMPLETED	idem_audit_5m_1796149937_32074	\N	2026-12-01 18:32:17.855432+00	2026-12-01 18:32:17.806371+00	2026-12-01 18:32:17.806374+00
c6cb8b67-8918-4ec2-a7b1-fb47b38d7219	DEP-1796149937954-997	0909876543	Bob Tran	80000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	idem_audit_80m_1796149937_1310	\N	2026-12-01 18:32:17.956779+00	2026-12-01 18:32:18.096814+00	2026-12-01 18:32:18.096817+00
a994d323-cd00-4ddb-9f15-c9fb3623b315	DEP-1796370299266-971	70bfa254-2482-4536-bb22-27ade7be7690	NGUYEN THANH NAM	200000000	VND	t0000001-0000-0000-0000-000000000001	m0000001-0000-0000-0000-000000000001	BR_Q1	COMPLETED	dep_fe_1796370299141_4287	\N	2026-12-04 07:44:59.332468+00	2026-12-04 07:45:06.186381+00	2026-12-04 07:45:06.186386+00
\.


--
-- Data for Name: cash_in_transit_orders; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.cash_in_transit_orders (id, order_code, from_branch_id, to_branch_id, amount, currency, transport_staff_name, seal_number, note, status, created_by, approved_by, created_at, approved_at) FROM stdin;
\.


--
-- Data for Name: deposit_limits; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.deposit_limits (id, branch_id, max_auto_approve_amount, updated_at) FROM stdin;
1	BR_Q1	50000000	2026-11-26 09:31:40.034716+00
2	BR_HK	50000000	2026-11-26 09:31:40.034716+00
\.


--
-- Data for Name: dispute_cases; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.dispute_cases (id, transaction_id, customer_id, dispute_type, reason, status, refund_amount, resolution_note, created_by, assigned_to, resolved_by, created_at, updated_at, resolved_at, version) FROM stdin;
\.


--
-- Data for Name: dispute_events; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.dispute_events (id, dispute_id, actor_id, action, note, created_at) FROM stdin;
\.


--
-- Data for Name: flyway_schema_history; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, installed_on, execution_time, success) FROM stdin;
1	1	<< Flyway Baseline >>	BASELINE	<< Flyway Baseline >>	\N	payment_db_user	2026-11-26 09:31:39.818832	0	t
2	2	init cash deposit	SQL	V2__init_cash_deposit.sql	352112773	payment_db_user	2026-11-26 09:31:39.92418	72	t
3	3	add transactions version	SQL	V3__add_transactions_version.sql	539834889	payment_db_user	2026-11-26 09:31:40.136109	38	t
4	4	add transaction balance snapshots	SQL	V4__add_transaction_balance_snapshots.sql	-862305632	payment_db_user	2026-11-26 09:31:40.20396	19	t
5	5	add savings and loans	SQL	V5__add_savings_and_loans.sql	-80814389	payment_db_user	2026-11-26 09:31:40.260635	85	t
6	6	add cards cms	SQL	V6__add_cards_cms.sql	-2099174650	payment_db_user	2026-11-26 09:31:40.38174	22	t
7	7	add bills payment	SQL	V7__add_bills_payment.sql	1087448904	payment_db_user	2026-11-26 09:31:40.439083	78	t
8	8	add beneficiary details	SQL	V8__add_beneficiary_details.sql	15002998	payment_db_user	2026-11-26 09:31:40.548221	12	t
9	9	add lottery mega645	SQL	V9__add_lottery_mega645.sql	-1226053660	payment_db_user	2026-11-26 09:31:40.585658	45	t
10	10	add loan approval fields	SQL	V10__add_loan_approval_fields.sql	-384697036	payment_db_user	2026-11-26 09:31:40.673242	19	t
11	11	optimize outbox index	SQL	V11__optimize_outbox_index.sql	1519458932	payment_db_user	2026-11-26 09:31:40.72656	19	t
12	12	seed banks data	SQL	V12__seed_banks_data.sql	-1256226579	payment_db_user	2026-11-26 09:31:40.774461	7	t
13	13	add performance composite indexes	SQL	V13__add_performance_composite_indexes.sql	795417330	payment_db_user	2026-11-26 09:31:40.826009	55	t
14	14	add scheduled transfers	SQL	V14__add_scheduled_transfers.sql	-922240823	payment_db_user	2026-11-26 09:31:40.917799	30	t
15	15	add cic debt and batch transfer	SQL	V15__add_cic_debt_and_batch_transfer.sql	692789616	payment_db_user	2026-11-26 09:31:40.994366	67	t
16	16	add aml case management	SQL	V16__add_aml_case_management.sql	-856277808	payment_db_user	2026-11-26 09:31:41.103	72	t
17	17	add dispute and refund	SQL	V17__add_dispute_and_refund.sql	1826471051	payment_db_user	2026-11-26 09:31:41.213115	84	t
\.


--
-- Data for Name: funding_sources; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.funding_sources (id, user_id, source_type, source_ref_id, is_active, priority, created_at) FROM stdin;
\.


--
-- Data for Name: loan_contracts; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.loan_contracts (id, user_id, wallet_id, contract_number, product_type, product_name, principal_amount, annual_interest_rate, term_months, total_interest, total_repayment, remaining_principal, monthly_payment, purpose, status, disbursed_at, first_due_date, created_at, updated_at, approved_by, approved_at, reject_reason, cic_group, cic_group_name, overdue_days, risk_provision_amount) FROM stdin;
fde791b5-35d3-4de6-b893-9186adf8a000	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	LN-1795689535727	VAY_TIEU_DUNG_NHANH	Vay Tiêu Dùng Sen Hồng	15000000.00	14.40	6	630000.00	15630000.00	15000000.00	2680000.00	Vay tiêu dùng cá nhân	DISBURSED	2026-11-27 04:14:34.834989+00	2026-12-27	2026-11-26 10:38:55.75181+00	2026-11-27 04:14:34.924576+00	m0000001-0000-0000-0000-000000000001	2026-11-27 04:14:34.834999+00	\N	1	Nhóm 1 - Nợ đủ tiêu chuẩn	0	0.00
ce8d8930-6eb4-4593-a074-117da034eaa7	parity-user-1	wallet-parity-1	LN-1795999767373	VAY_TIEU_DUNG_NHANH	Vay Tiêu Dùng Sen Hồng	15000000.00	14.40	6	630000.00	15630000.00	15000000.00	2680000.00	Parity check	PENDING_APPROVAL	\N	\N	2026-11-30 00:49:27.408903+00	2026-11-30 00:49:27.40899+00	\N	\N	\N	1	Nhóm 1 - Nợ đủ tiêu chuẩn	0	0.00
46f65468-e564-476d-a7c9-8ae19f93775e	parity-user-1	wallet-parity-1	LN-1796000045654	VAY_TIEU_DUNG_NHANH	Vay Tiêu Dùng Sen Hồng	15000000.00	14.40	6	630000.00	15630000.00	15000000.00	2680000.00	Parity check	PENDING_APPROVAL	\N	\N	2026-11-30 00:54:05.656355+00	2026-11-30 00:54:05.6564+00	\N	\N	\N	1	Nhóm 1 - Nợ đủ tiêu chuẩn	0	0.00
7e98f85c-138c-4639-beff-75f1528ee018	parity-user-1	wallet-parity-1	LN-1796001566024	VAY_TIEU_DUNG_NHANH	Vay Tiêu Dùng Sen Hồng	15000000.00	14.40	6	630000.00	15630000.00	15000000.00	2680000.00	Parity check	PENDING_APPROVAL	\N	\N	2026-11-30 01:19:26.093683+00	2026-11-30 01:19:26.093776+00	\N	\N	\N	1	Nhóm 1 - Nợ đủ tiêu chuẩn	0	0.00
\.


--
-- Data for Name: loan_schedule_items; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.loan_schedule_items (id, loan_contract_id, term_number, due_date, principal_amount, interest_amount, total_amount, remaining_balance, status, paid_date, created_at, updated_at) FROM stdin;
3e9e84f5-2d76-44a9-9779-0b099b6d411c	fde791b5-35d3-4de6-b893-9186adf8a000	1	2026-12-27	2500000.00	180000.00	2680000.00	12500000.00	DUE	\N	2026-11-27 04:14:34.876556+00	2026-11-27 04:14:34.876638+00
edc5d4f5-b70e-4973-8637-d12dde2a9682	fde791b5-35d3-4de6-b893-9186adf8a000	2	2027-01-27	2500000.00	150000.00	2650000.00	10000000.00	UPCOMING	\N	2026-11-27 04:14:34.905782+00	2026-11-27 04:14:34.905814+00
e95394d8-5fcb-42f4-ba24-6dabc79d38f8	fde791b5-35d3-4de6-b893-9186adf8a000	3	2027-02-27	2500000.00	120000.00	2620000.00	7500000.00	UPCOMING	\N	2026-11-27 04:14:34.907101+00	2026-11-27 04:14:34.907129+00
a027e870-7ed9-42d3-8e58-694731689621	fde791b5-35d3-4de6-b893-9186adf8a000	4	2027-03-27	2500000.00	90000.00	2590000.00	5000000.00	UPCOMING	\N	2026-11-27 04:14:34.908211+00	2026-11-27 04:14:34.908239+00
2e842861-778d-4a24-9985-6980166482f9	fde791b5-35d3-4de6-b893-9186adf8a000	5	2027-04-27	2500000.00	60000.00	2560000.00	2500000.00	UPCOMING	\N	2026-11-27 04:14:34.909369+00	2026-11-27 04:14:34.909404+00
19490df2-f9f6-4d41-8dd9-20142fbbd2c0	fde791b5-35d3-4de6-b893-9186adf8a000	6	2027-05-27	2500000.00	30000.00	2530000.00	0.00	UPCOMING	\N	2026-11-27 04:14:34.910948+00	2026-11-27 04:14:34.910981+00
\.


--
-- Data for Name: lottery_draws; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.lottery_draws (id, game_name, draw_period, draw_date, winning_numbers, special_number, jackpot1_amount, jackpot2_amount, winners_j1, winners_j2, created_at) FROM stdin;
79d89e46-20cf-4b3f-a51f-5b0555a70457	Power 6/55	Kỳ #01123	05/09/2026	8,15,26,34,47,53	19	68500000000	4250000000	0	1	2026-11-27 07:59:37.349093+00
8ba94e65-bae1-499e-9627-c592c6392cc2	Mega 6/45	Kỳ #01289	04/09/2026	5,12,18,29,36,44	\N	24180000000	\N	0	0	2026-11-27 07:59:37.349123+00
\.


--
-- Data for Name: lottery_tickets; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.lottery_tickets (id, user_id, ticket_code, game_name, draw_period, selected_numbers, amount, quantity, status, winning_amount, created_at) FROM stdin;
eca0df9d-7e5d-4795-aa60-0470f7c151d4	a11ce000-0000-0000-0000-000000000001	VTL-4106031	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-28 13:02:11.018829+00
307f9b1b-f9f3-43ca-8349-9e4b1a06f90a	a11ce000-0000-0000-0000-000000000001	VTL-9622186	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-28 13:16:33.436406+00
8fdfb093-ab7f-4938-a50f-84f61805a454	a11ce000-0000-0000-0000-000000000001	VTL-7598615	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-28 13:18:29.722439+00
58079f51-95df-443d-a9ac-808e0991350b	a11ce000-0000-0000-0000-000000000001	VTL-2751725	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-30 00:25:48.505186+00
efc04e65-073b-4db1-8ee0-19aa7bb4ce2e	a11ce000-0000-0000-0000-000000000001	VTL-2186831	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-30 00:28:50.642577+00
344ee6d8-f16b-4a3a-a5a6-58e7dcee8392	a11ce000-0000-0000-0000-000000000001	VTL-6654316	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-30 00:31:18.999311+00
fe52700c-af68-4d68-9c08-b9223fdf6c8a	a11ce000-0000-0000-0000-000000000001	VTL-2244980	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-11-30 06:53:47.936992+00
856313c2-acfb-457a-b60d-d06045c23800	a11ce000-0000-0000-0000-000000000001	VTL-7225715	Mega 6/45	Ky E2E-01290	5,12,18,24,33,42	10000	1	CHỜ MỞ THƯỞNG	0	2026-12-03 12:46:31.90538+00
\.


--
-- Data for Name: money_requests; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.money_requests (id, requester_id, target_user_id, amount, status, note, created_at, expires_at) FROM stdin;
5f382e2f-de64-471c-bc47-e73ffff07349	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-28 13:02:11.457562+00	2026-11-29 13:02:11.45091+00
a10ded20-a8c7-493c-834b-08355d4ea443	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-28 13:16:34.006017+00	2026-11-29 13:16:34.004561+00
a46206ef-2240-4f71-9211-5aa69ad967a4	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-28 13:18:29.956871+00	2026-11-29 13:18:29.955734+00
4cec3064-6543-47ab-b571-60289b307391	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-30 00:25:48.852493+00	2026-12-01 00:25:48.845326+00
7a4448b0-6187-4293-9a71-3430ef3481e9	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-30 00:28:51.041007+00	2026-12-01 00:28:51.039871+00
d595197c-fedc-48bb-a056-a1e9f21b00e5	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-30 00:31:19.39807+00	2026-12-01 00:31:19.396036+00
642daa05-6414-4454-be55-269aa4babcea	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-11-30 06:53:48.296855+00	2026-12-01 06:53:48.28884+00
5057157b-7e3e-456d-838c-a400fa18857b	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	ACCEPTED	Tiền ăn trưa E2E	2026-12-03 12:46:32.329405+00	2026-12-04 12:46:32.320808+00
\.


--
-- Data for Name: outbox_events; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.outbox_events (id, aggregate_type, aggregate_id, event_type, payload, status, retry_count, created_at, published_at) FROM stdin;
6c41e1a2-f9ad-417c-9e5b-764be1fbd00a	Transaction	DEP-1795689607005-649	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BUI VAN DI", "type": "CASH_DEPOSIT", "amount": 20000000, "status": "SUCCESS", "eventId": "evt-DEP-1795689607005-649", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-26T10:40:08.404886939Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "6c02fc8a-9b35-4661-aa38-68ecf4c03d0b", "transactionId": "DEP-1795689607005-649", "sourceWalletId": null, "targetWalletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "sourceBalanceAfter": null, "targetBalanceAfter": 20000000}	PUBLISHED	0	2026-11-26 10:40:08.590028+00	2026-11-26 10:40:08.7692+00
85b6988a-ed24-4213-9d67-f31e9d4ae018	Transaction	DEP-1795689696953-985	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BUI VAN DI", "type": "CASH_DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "evt-DEP-1795689696953-985", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-26T10:41:36.980974463Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "6c02fc8a-9b35-4661-aa38-68ecf4c03d0b", "transactionId": "DEP-1795689696953-985", "sourceWalletId": null, "targetWalletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "sourceBalanceAfter": null, "targetBalanceAfter": 22000000}	PUBLISHED	0	2026-11-26 10:41:36.985129+00	2026-11-26 10:41:37.004066+00
5a4bf982-335e-4f0f-b364-6998d3a314e1	Transaction	f316d6c4-df91-47a0-b657-d058fab27092	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "ac1afbcd-e771-47da-a702-cc46a15e98e6", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T05:28:11.545737948Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "6c02fc8a-9b35-4661-aa38-68ecf4c03d0b", "targetUserId": "d0367cbe-17f2-4eea-9f3c-44ceb384318b", "transactionId": "f316d6c4-df91-47a0-b657-d058fab27092", "sourceWalletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "targetWalletId": "092f2a19-3a29-472f-a339-389553f8ab63", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-27 05:28:11.585039+00	2026-11-27 05:28:11.909686+00
370ce8f6-c649-4cac-ab65-8f786a9ccbb1	Transaction	f316d6c4-df91-47a0-b657-d058fab27092	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "0bf5cedc-95a5-4e62-99a8-a05c7730a44e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T05:28:12.837135741Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "6c02fc8a-9b35-4661-aa38-68ecf4c03d0b", "targetUserId": "d0367cbe-17f2-4eea-9f3c-44ceb384318b", "transactionId": "f316d6c4-df91-47a0-b657-d058fab27092", "sourceWalletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "targetWalletId": "092f2a19-3a29-472f-a339-389553f8ab63", "sourceBalanceAfter": 36900000, "targetBalanceAfter": 100000}	PUBLISHED	0	2026-11-27 05:28:12.838447+00	2026-11-27 05:28:12.940968+00
c997fb8d-6e26-4b3c-91d4-977b573c2b45	Transaction	c253a04d-522f-4f74-8fd4-e2d33f85144d	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "INITIATED", "eventId": "8c05e36a-74d7-4b2c-bf0e-ceb767e55bd7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T05:52:56.510980157Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "6c02fc8a-9b35-4661-aa38-68ecf4c03d0b", "targetUserId": "d0367cbe-17f2-4eea-9f3c-44ceb384318b", "transactionId": "c253a04d-522f-4f74-8fd4-e2d33f85144d", "sourceWalletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "targetWalletId": "092f2a19-3a29-472f-a339-389553f8ab63", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-27 05:52:56.557012+00	2026-11-27 05:52:56.922629+00
aae71986-71d2-4544-88a1-6fbd603d3bea	Transaction	c253a04d-522f-4f74-8fd4-e2d33f85144d	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "SUCCESS", "eventId": "9e06ee6d-568b-499f-8bf9-46304a1bb652", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T05:52:57.467424014Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "6c02fc8a-9b35-4661-aa38-68ecf4c03d0b", "targetUserId": "d0367cbe-17f2-4eea-9f3c-44ceb384318b", "transactionId": "c253a04d-522f-4f74-8fd4-e2d33f85144d", "sourceWalletId": "58ff04b7-5ea4-4393-ba6a-e876bb2ba993", "targetWalletId": "092f2a19-3a29-472f-a339-389553f8ab63", "sourceBalanceAfter": 34900000, "targetBalanceAfter": 2100000}	PUBLISHED	0	2026-11-27 05:52:57.469007+00	2026-11-27 05:52:57.956961+00
3520d674-563c-43b1-a1ee-0db5d43d00c1	Transaction	DEP-1795766290264-448	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DĨ", "type": "CASH_DEPOSIT", "amount": 50000000, "status": "SUCCESS", "eventId": "evt-DEP-1795766290264-448", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-27T07:58:10.440011021Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "4c593659-5b96-470e-9198-35b39e60cf07", "transactionId": "DEP-1795766290264-448", "sourceWalletId": null, "targetWalletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-11-27 07:58:10.606357+00	2026-11-27 07:58:11.095354+00
e77736dc-ec94-44b4-b5d5-5c86f5a34da7	Transaction	DEP-1795766328783-978	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DĨ", "type": "CASH_DEPOSIT", "amount": 200000000, "status": "SUCCESS", "eventId": "evt-DEP-1795766328783-978", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-27T07:58:59.492617077Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "4c593659-5b96-470e-9198-35b39e60cf07", "transactionId": "DEP-1795766328783-978", "sourceWalletId": null, "targetWalletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "sourceBalanceAfter": null, "targetBalanceAfter": 250000000}	PUBLISHED	0	2026-11-27 07:58:59.495753+00	2026-11-27 07:58:59.70805+00
00d3695f-7176-430a-84af-a6db5fb4f4b0	Transaction	8e518981-bf72-47ac-ac81-676d517017af	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 200000, "status": "INITIATED", "eventId": "e32bbd11-9a98-48ee-84a0-649e388833e0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T08:06:47.135857262Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4c593659-5b96-470e-9198-35b39e60cf07", "targetUserId": "7854faf9-eb1c-4a85-b283-fba5ef49927c", "transactionId": "8e518981-bf72-47ac-ac81-676d517017af", "sourceWalletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "targetWalletId": "67b93b63-179c-4a5e-8532-a7cfbbb4baab", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-27 08:06:47.138171+00	2026-11-27 08:06:47.560442+00
6c4af3c3-3c4a-4efd-b3ce-ca0ded32bd20	Transaction	a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796018575830-264", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "73264eaf-0ce4-4ad4-bb62-bb8d37e4bb0f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:03:01.795612465Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "a7b9bfc7-6b30-4fce-aec7-0cef2672adf4", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:03:01.809356+00	2026-11-30 06:03:02.329493+00
1fd63988-8b76-4df1-b66d-da6044319e55	Transaction	8e518981-bf72-47ac-ac81-676d517017af	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 200000, "status": "SUCCESS", "eventId": "d38e7d85-e5eb-4bf2-b35a-272e1093666d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T08:06:47.187490606Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4c593659-5b96-470e-9198-35b39e60cf07", "targetUserId": "7854faf9-eb1c-4a85-b283-fba5ef49927c", "transactionId": "8e518981-bf72-47ac-ac81-676d517017af", "sourceWalletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "targetWalletId": "67b93b63-179c-4a5e-8532-a7cfbbb4baab", "sourceBalanceAfter": 249703000, "targetBalanceAfter": 200000}	PUBLISHED	0	2026-11-27 08:06:47.188242+00	2026-11-27 08:06:47.566216+00
da82a74a-36e5-4a17-81eb-fb1b13e95f45	Transaction	c2f85e7c-a555-4b11-a9a7-819aacff075a	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "02c9a7b3-8524-4a9c-aec3-8ced2043f858", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T08:12:17.810689029Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4c593659-5b96-470e-9198-35b39e60cf07", "targetUserId": "962c4b9c-17fb-4265-838c-142bdc628d92", "transactionId": "c2f85e7c-a555-4b11-a9a7-819aacff075a", "sourceWalletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "targetWalletId": "f1c61588-fe48-4103-a550-d1b84b642777", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-27 08:12:17.841437+00	2026-11-27 08:12:18.339232+00
009ec834-84bd-4a42-a818-2859c67e1fa8	Transaction	c2f85e7c-a555-4b11-a9a7-819aacff075a	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "2f1d7280-6a75-4689-be75-e100bfb0a3b1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-27T08:12:18.744993112Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4c593659-5b96-470e-9198-35b39e60cf07", "targetUserId": "962c4b9c-17fb-4265-838c-142bdc628d92", "transactionId": "c2f85e7c-a555-4b11-a9a7-819aacff075a", "sourceWalletId": "9bb51c1e-6a50-4a82-a2fe-b8383937974c", "targetWalletId": "f1c61588-fe48-4103-a550-d1b84b642777", "sourceBalanceAfter": 229703000, "targetBalanceAfter": 20000000}	PUBLISHED	0	2026-11-27 08:12:18.746038+00	2026-11-27 08:12:18.864951+00
e28efdd4-e334-459b-953a-7d1c30749f1b	Transaction	730962be-c6e4-4a6b-b334-7398ffedfc7e	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796018575830-264", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "97f8f95e-6201-4633-9f25-314936e3381d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:03:02.394037220Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "730962be-c6e4-4a6b-b334-7398ffedfc7e", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:03:02.396371+00	2026-11-30 06:03:02.850584+00
15466b3b-5b54-44df-9fb1-b63065747add	Transaction	8ec44a7d-46ea-4064-a720-66e34af79fee	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796018575830-264 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "cde1be15-a41d-4525-940b-4239578b2b5f", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T06:03:02.770283063Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "8ec44a7d-46ea-4064-a720-66e34af79fee", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:03:02.771724+00	2026-11-30 06:03:02.864171+00
21f5914e-0ac8-4ee3-8cfa-9aed490a08bf	Transaction	fcadd744-4327-408a-94a7-9f546c2d3f67	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796018617453-698", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "0a7d7a21-f888-49b1-859c-13f8a151dcf0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:03:38.052223101Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "fcadd744-4327-408a-94a7-9f546c2d3f67", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:03:38.053071+00	2026-11-30 06:03:38.473168+00
1904d187-182e-48eb-966b-6212f8b9600d	Transaction	b0c86631-cbcc-4325-b14f-1458f7f64e34	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "82da5af0-648a-43e4-a882-cf5843bf3f63", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T01:54:12.893432184Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "e588d868-7216-4666-baaf-cf09de8dd734", "targetUserId": "aef115f2-7f96-4ff5-ab75-7364b448f805", "transactionId": "b0c86631-cbcc-4325-b14f-1458f7f64e34", "sourceWalletId": "b0ab6c9c-349f-45d3-8fe9-c8a6c097e265", "targetWalletId": "8e5f868e-875c-4825-a0e3-38ffb84deaeb", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 01:54:12.914954+00	2026-11-28 01:54:13.703685+00
fff8247f-ee4c-4efe-a5b0-a352944040ff	Transaction	b0c86631-cbcc-4325-b14f-1458f7f64e34	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "6ec5d628-da20-4cf6-a547-4968d62f277b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T01:54:13.620642683Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "e588d868-7216-4666-baaf-cf09de8dd734", "targetUserId": "aef115f2-7f96-4ff5-ab75-7364b448f805", "transactionId": "b0c86631-cbcc-4325-b14f-1458f7f64e34", "sourceWalletId": "b0ab6c9c-349f-45d3-8fe9-c8a6c097e265", "targetWalletId": "8e5f868e-875c-4825-a0e3-38ffb84deaeb", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 01:54:13.625731+00	2026-11-28 01:54:14.214065+00
9a828b29-560e-4e91-ac84-4eb111240efe	Transaction	31f9dabe-4d6c-417f-aa10-d62eb7ab8099	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796360825874 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 1000000, "status": "SUCCESS", "eventId": "202046c7-6b7a-4c52-ab37-9a6e87fbbb87", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:07:05.946957687Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "31f9dabe-4d6c-417f-aa10-d62eb7ab8099", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:07:05.950684+00	2026-12-04 05:07:06.292047+00
965ebfb1-ee74-41c0-a2e9-33b2d4ef584b	Transaction	c0e9b0f2-72d9-494e-b000-eda778e1c3ac	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "03ba5ce8-d88a-4583-bd45-9cf432eb1fbf", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T01:54:13.710186330Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "e588d868-7216-4666-baaf-cf09de8dd734", "targetUserId": "aef115f2-7f96-4ff5-ab75-7364b448f805", "transactionId": "c0e9b0f2-72d9-494e-b000-eda778e1c3ac", "sourceWalletId": "b0ab6c9c-349f-45d3-8fe9-c8a6c097e265", "targetWalletId": "8e5f868e-875c-4825-a0e3-38ffb84deaeb", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 01:54:13.715553+00	2026-11-28 01:54:14.222114+00
a1f9b354-bd4f-4d93-8a2f-ee034e41587d	Transaction	c0e9b0f2-72d9-494e-b000-eda778e1c3ac	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "edb10031-be50-4f78-8e1f-206395c007dd", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T01:54:13.751282969Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "e588d868-7216-4666-baaf-cf09de8dd734", "targetUserId": "aef115f2-7f96-4ff5-ab75-7364b448f805", "transactionId": "c0e9b0f2-72d9-494e-b000-eda778e1c3ac", "sourceWalletId": "b0ab6c9c-349f-45d3-8fe9-c8a6c097e265", "targetWalletId": "8e5f868e-875c-4825-a0e3-38ffb84deaeb", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 01:54:13.753012+00	2026-11-28 01:54:14.230195+00
b8a4845d-608f-4f19-ae05-21e170f0774e	Transaction	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "4ec0fda9-28e2-46b4-b1cd-bb6481536ef3", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T01:55:07.519440521Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "7854faf9-eb1c-4a85-b283-fba5ef49927c", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce", "sourceWalletId": "67b93b63-179c-4a5e-8532-a7cfbbb4baab", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 01:55:07.521272+00	2026-11-28 01:55:07.839745+00
f23ef693-c809-40d6-ad79-de328e02451f	Transaction	5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "46315396-6ec9-496a-8cb9-d220f187525b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T01:55:08.171913116Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "7854faf9-eb1c-4a85-b283-fba5ef49927c", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce", "sourceWalletId": "67b93b63-179c-4a5e-8532-a7cfbbb4baab", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": 100000, "targetBalanceAfter": 4600000}	PUBLISHED	0	2026-11-28 01:55:08.172927+00	2026-11-28 01:55:08.347452+00
3aa5b4ee-ca3d-42eb-976b-ef8dbf3eac09	Transaction	DEP-1795832346740-482	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DÍ", "type": "CASH_DEPOSIT", "amount": 200000000, "status": "SUCCESS", "eventId": "evt-DEP-1795832346740-482", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-28T02:19:14.356683210Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "7854faf9-eb1c-4a85-b283-fba5ef49927c", "transactionId": "DEP-1795832346740-482", "sourceWalletId": null, "targetWalletId": "67b93b63-179c-4a5e-8532-a7cfbbb4baab", "sourceBalanceAfter": null, "targetBalanceAfter": 200100000}	PUBLISHED	0	2026-11-28 02:19:14.371602+00	2026-11-28 02:19:14.813458+00
d0000000-0000-0000-0000-000000000002	TRANSACTION	c0000000-0000-0000-0000-000000000002	TransactionReversedEvent	{"code": "TX_P2P_FAIL_CREDIT_REV", "amount": 500000, "reason": "CREDIT_WALLET_FAILED", "status": "REVERSED", "transactionId": "c0000000-0000-0000-0000-000000000002"}	PUBLISHED	0	2026-11-28 07:12:12.454783+00	2026-11-28 07:12:12.454783+00
d0000000-0000-0000-0000-000000005001	TRANSACTION	c0000000-0000-0000-0000-000000005001	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_1", "amount": 50000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.217916+00	2026-11-28 07:12:18.217916+00
d0000000-0000-0000-0000-000000005002	TRANSACTION	c0000000-0000-0000-0000-000000005002	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_2", "amount": 100000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.288933+00	2026-11-28 07:12:18.288933+00
d0000000-0000-0000-0000-000000005003	TRANSACTION	c0000000-0000-0000-0000-000000005003	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_3", "amount": 150000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.356013+00	2026-11-28 07:12:18.356013+00
d0000000-0000-0000-0000-000000005004	TRANSACTION	c0000000-0000-0000-0000-000000005004	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_4", "amount": 200000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.440094+00	2026-11-28 07:12:18.440094+00
d0000000-0000-0000-0000-000000005005	TRANSACTION	c0000000-0000-0000-0000-000000005005	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_5", "amount": 250000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.515193+00	2026-11-28 07:12:18.515193+00
d0000000-0000-0000-0000-000000005006	TRANSACTION	c0000000-0000-0000-0000-000000005006	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_6", "amount": 300000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.582273+00	2026-11-28 07:12:18.582273+00
d0000000-0000-0000-0000-000000005007	TRANSACTION	c0000000-0000-0000-0000-000000005007	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_7", "amount": 350000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.647383+00	2026-11-28 07:12:18.647383+00
d0000000-0000-0000-0000-000000005008	TRANSACTION	c0000000-0000-0000-0000-000000005008	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_8", "amount": 400000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.726848+00	2026-11-28 07:12:18.726848+00
d0000000-0000-0000-0000-000000005009	TRANSACTION	c0000000-0000-0000-0000-000000005009	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_9", "amount": 450000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.795076+00	2026-11-28 07:12:18.795076+00
d0000000-0000-0000-0000-000000005010	TRANSACTION	c0000000-0000-0000-0000-000000005010	TransactionCompletedEvent	{"tx": "TX_P2P_STRESS_10", "amount": 500000, "status": "COMPLETED"}	PUBLISHED	0	2026-11-28 07:12:18.874973+00	2026-11-28 07:12:18.874973+00
eef22052-0cb6-4244-b2a9-6d07c8cc71ce	Transaction	DEP-1795851038709-580	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen", "type": "CASH_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "evt-DEP-1795851038709-580", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-28T07:30:40.929357883Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "DEP-1795851038709-580", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": 14600000}	PUBLISHED	0	2026-11-28 07:30:41.191008+00	2026-11-28 07:30:41.567888+00
8a16a9ae-6c5d-4eb8-b043-335560fd0091	Transaction	DEP-1795851458182-122	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen", "type": "CASH_DEPOSIT", "amount": 60000000, "status": "SUCCESS", "eventId": "evt-DEP-1795851458182-122", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-28T07:38:02.784419356Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "DEP-1795851458182-122", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": 74600000}	PUBLISHED	0	2026-11-28 07:38:02.796385+00	2026-11-28 07:38:03.210541+00
26497fae-aee5-45e8-b68d-7cb48dda6f91	Transaction	e269d563-8782-4bf0-a4b4-ec9400f0b60a	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796018617453-698", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "b356d099-bb5e-4421-904a-53263f1acaa4", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:03:39.014980945Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "e269d563-8782-4bf0-a4b4-ec9400f0b60a", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:03:39.015539+00	2026-11-30 06:03:39.201103+00
8be0bae5-5a42-4325-8049-eaed4d7f4e91	Transaction	e6c6f52e-134d-4ff7-8883-47f54ea252a0	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796360825874", "type": "SAVINGS_SETTLE", "amount": 1000005, "status": "SUCCESS", "eventId": "4761d3cb-9507-48bc-b147-fbcae85f4a26", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:07:06.293710109Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "e6c6f52e-134d-4ff7-8883-47f54ea252a0", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 49780005}	PUBLISHED	0	2026-12-04 05:07:06.295027+00	2026-12-04 05:07:06.830038+00
2b986101-534b-43d8-8cc5-170648e6273b	Transaction	2a820ccd-db17-4f70-a163-48f78455d014	TransactionInitiatedEvent	{"note": "Chuyển tiền ví điện tử", "type": "TRANSFER", "amount": 1000000, "status": "INITIATED", "eventId": "e42a0929-eb24-48f5-a7f6-2c81525bdb08", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T08:00:09.378563832Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "962c4b9c-17fb-4265-838c-142bdc628d92", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "2a820ccd-db17-4f70-a163-48f78455d014", "sourceWalletId": "f1c61588-fe48-4103-a550-d1b84b642777", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 08:00:09.380851+00	2026-11-28 08:00:09.593089+00
57003628-32fe-4a9e-ae56-9833768e0b84	Transaction	2a820ccd-db17-4f70-a163-48f78455d014	TransactionCompletedEvent	{"note": "Chuyển tiền ví điện tử", "type": "TRANSFER", "amount": 1000000, "status": "SUCCESS", "eventId": "94dea123-0440-420b-a9f0-eb3a7c779e01", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T08:00:09.469239866Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "962c4b9c-17fb-4265-838c-142bdc628d92", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "2a820ccd-db17-4f70-a163-48f78455d014", "sourceWalletId": "f1c61588-fe48-4103-a550-d1b84b642777", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": 19000000, "targetBalanceAfter": 75600000}	PUBLISHED	0	2026-11-28 08:00:09.471125+00	2026-11-28 08:00:09.601121+00
446916e9-0d95-41ab-8e19-19f8b9587b3a	Transaction	DEP-1795869459297-568	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DÍ", "type": "CASH_DEPOSIT", "amount": 50000000, "status": "SUCCESS", "eventId": "evt-DEP-1795869459297-568", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-28T12:37:42.885181621Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "transactionId": "DEP-1795869459297-568", "sourceWalletId": null, "targetWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-11-28 12:37:43.098923+00	2026-11-28 12:37:43.421143+00
8d02c483-c7dc-420a-87d4-26686d20b107	Transaction	DEP-1795869479208-639	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DÍ", "type": "CASH_DEPOSIT", "amount": 50000000, "status": "SUCCESS", "eventId": "evt-DEP-1795869479208-639", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-28T12:37:59.247426322Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "transactionId": "DEP-1795869479208-639", "sourceWalletId": null, "targetWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "sourceBalanceAfter": null, "targetBalanceAfter": 100000000}	PUBLISHED	0	2026-11-28 12:37:59.253761+00	2026-11-28 12:37:59.525633+00
37fc3378-b9ec-4910-ba0b-f348d51d1f70	Transaction	734b4849-4ca7-45a2-8f2d-50a60b13393e	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "8c7afcc7-5e4e-4f45-8acc-331d0b0e89a8", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:01:43.750662595Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3c17841d-4128-4941-bff3-224e43f82845", "targetUserId": "8c8e1cd9-6519-4bbb-b594-bb2c9580662a", "transactionId": "734b4849-4ca7-45a2-8f2d-50a60b13393e", "sourceWalletId": "578dbe94-608d-442e-95c6-2e65c6b464db", "targetWalletId": "476c5fdf-f496-4d00-ad72-090e02570352", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:01:43.760795+00	2026-11-28 13:01:44.198612+00
8aebd252-d96f-444f-9db6-83ee63c8c65c	Transaction	734b4849-4ca7-45a2-8f2d-50a60b13393e	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "ec6c976f-a18a-4055-98a2-cd4ac3ffd03a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:01:43.882689100Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3c17841d-4128-4941-bff3-224e43f82845", "targetUserId": "8c8e1cd9-6519-4bbb-b594-bb2c9580662a", "transactionId": "734b4849-4ca7-45a2-8f2d-50a60b13393e", "sourceWalletId": "578dbe94-608d-442e-95c6-2e65c6b464db", "targetWalletId": "476c5fdf-f496-4d00-ad72-090e02570352", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:01:43.884499+00	2026-11-28 13:01:44.428732+00
e2e5cde1-8f6e-4af7-87aa-3c1da344878b	Transaction	e3b5d012-4661-4e60-9eb8-4fdda6622ad6	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796018617453-698 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "14395614-6523-4fdb-8124-b18dd792660b", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T06:03:40.812266611Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "e3b5d012-4661-4e60-9eb8-4fdda6622ad6", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:03:40.813116+00	2026-11-30 06:03:41.28143+00
694341bd-998b-4ece-afe2-af3bbb48a403	Transaction	ed7eb434-b605-4b5c-bd37-a5443fec6355	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "2774fe41-38b6-49d4-a71d-24beea3d2275", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:01:44.609162932Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3c17841d-4128-4941-bff3-224e43f82845", "targetUserId": "8c8e1cd9-6519-4bbb-b594-bb2c9580662a", "transactionId": "ed7eb434-b605-4b5c-bd37-a5443fec6355", "sourceWalletId": "578dbe94-608d-442e-95c6-2e65c6b464db", "targetWalletId": "476c5fdf-f496-4d00-ad72-090e02570352", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:01:44.614927+00	2026-11-28 13:01:45.111297+00
e1c32282-c7d0-4098-9786-8f914de41f0e	Transaction	ed7eb434-b605-4b5c-bd37-a5443fec6355	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "de93a3e2-9b59-457b-8ceb-bcc2cadc437a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:01:44.698746391Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3c17841d-4128-4941-bff3-224e43f82845", "targetUserId": "8c8e1cd9-6519-4bbb-b594-bb2c9580662a", "transactionId": "ed7eb434-b605-4b5c-bd37-a5443fec6355", "sourceWalletId": "578dbe94-608d-442e-95c6-2e65c6b464db", "targetWalletId": "476c5fdf-f496-4d00-ad72-090e02570352", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:01:44.700514+00	2026-11-28 13:01:45.286308+00
c5226bf0-ff27-42cd-8270-82ed6ab7e1ef	Transaction	6dfe1400-1e91-4179-863b-04838f16b226	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "5595a337-19fa-4e55-93c2-dedad6bd22fe", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:01:56.693836486Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "6dfe1400-1e91-4179-863b-04838f16b226", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:01:56.695583+00	2026-11-28 13:01:56.727062+00
a2a19c3b-34d8-4ee0-9b54-77033924bf1a	Transaction	864ba74c-186b-43c0-aa4a-4bf070b09d32	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "c0b2bda0-a52d-4241-8520-263f29563029", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:16:10.368430249Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "50245a19-96b4-4b7b-8a96-51442aa4cc3e", "targetUserId": "b428a7b9-e2c5-4855-9e93-86757b01bfb7", "transactionId": "864ba74c-186b-43c0-aa4a-4bf070b09d32", "sourceWalletId": "60209b45-8155-441e-b691-a88abc715fd4", "targetWalletId": "68d71a4e-e513-441b-8427-25a447ef12f1", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:16:10.376333+00	2026-11-28 13:16:10.730543+00
20c63972-eab4-435a-acf7-a209dd34e0db	Transaction	864ba74c-186b-43c0-aa4a-4bf070b09d32	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "7bdb2da6-b0bb-4396-b771-e6bc4c31d83b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:16:10.585479942Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "50245a19-96b4-4b7b-8a96-51442aa4cc3e", "targetUserId": "b428a7b9-e2c5-4855-9e93-86757b01bfb7", "transactionId": "864ba74c-186b-43c0-aa4a-4bf070b09d32", "sourceWalletId": "60209b45-8155-441e-b691-a88abc715fd4", "targetWalletId": "68d71a4e-e513-441b-8427-25a447ef12f1", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:16:10.586315+00	2026-11-28 13:16:10.817684+00
f27fd26d-0153-4930-bdd5-5f20462d0957	Transaction	cdccdcd6-0eb9-488b-8859-972946906bb2	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "b5f24cfe-9afb-4645-851e-8fe282c43a8f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:16:10.727670362Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "50245a19-96b4-4b7b-8a96-51442aa4cc3e", "targetUserId": "b428a7b9-e2c5-4855-9e93-86757b01bfb7", "transactionId": "cdccdcd6-0eb9-488b-8859-972946906bb2", "sourceWalletId": "60209b45-8155-441e-b691-a88abc715fd4", "targetWalletId": "68d71a4e-e513-441b-8427-25a447ef12f1", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:16:10.729807+00	2026-11-28 13:16:11.378051+00
cb7c7d4d-470f-451d-9438-7c85113c9e61	Transaction	cdccdcd6-0eb9-488b-8859-972946906bb2	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "a7fb81b3-c7f5-4eae-a0b1-9205920248f1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:16:10.861454682Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "50245a19-96b4-4b7b-8a96-51442aa4cc3e", "targetUserId": "b428a7b9-e2c5-4855-9e93-86757b01bfb7", "transactionId": "cdccdcd6-0eb9-488b-8859-972946906bb2", "sourceWalletId": "60209b45-8155-441e-b691-a88abc715fd4", "targetWalletId": "68d71a4e-e513-441b-8427-25a447ef12f1", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:16:10.862322+00	2026-11-28 13:16:11.43488+00
2ebf4a04-f73c-4e7f-b62d-f10187067d35	Transaction	83929610-bfd0-4d80-9185-eac3f140a52d	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "35ae5ab3-4243-4b60-b61f-f9c01fcfd408", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:16:28.084510879Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "83929610-bfd0-4d80-9185-eac3f140a52d", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:16:28.085535+00	2026-11-28 13:16:28.520681+00
838deeb6-e79f-490e-bed4-e88695ab6d6b	Transaction	52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "cd9855e0-4985-4485-b23b-28897b819c73", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:18:05.332065431Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4d59a962-fc85-487e-8af1-fcc37dbd631a", "targetUserId": "749cc6cd-82c0-4c4d-b3ad-8cf53220c939", "transactionId": "52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a", "sourceWalletId": "e135b718-d413-4bf1-806d-e10d13ec0265", "targetWalletId": "654db2ac-0796-44b0-9480-a10d194dc431", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:18:05.335944+00	2026-11-28 13:18:05.643601+00
d7c8cfb2-8881-42d8-a54e-0e719c2e6b2e	Transaction	52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "a03dccff-2d09-4bac-a53c-3187ab8eceb1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:18:05.637927715Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4d59a962-fc85-487e-8af1-fcc37dbd631a", "targetUserId": "749cc6cd-82c0-4c4d-b3ad-8cf53220c939", "transactionId": "52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a", "sourceWalletId": "e135b718-d413-4bf1-806d-e10d13ec0265", "targetWalletId": "654db2ac-0796-44b0-9480-a10d194dc431", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:18:05.638546+00	2026-11-28 13:18:06.179027+00
f11f10d7-4382-4dc2-bb50-c2268ebbd305	Transaction	4b58e154-3e44-4277-bc2c-8efed89cc7b3	TransactionInitiatedEvent	{"note": "Connectivity audit P2P", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "c987a9e0-6008-46c7-9ead-7c7c438f8c85", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:17:48.848127940Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "ca111111-1111-1111-1111-111111111111", "targetUserId": "cb222222-2222-2222-2222-222222222222", "transactionId": "4b58e154-3e44-4277-bc2c-8efed89cc7b3", "sourceWalletId": "a1111111-1111-1111-1111-111111111111", "targetWalletId": "b2222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:17:48.890849+00	2026-11-30 06:17:49.786933+00
40c7d3e4-861d-4e8d-9c49-6873648283f2	Transaction	4b58e154-3e44-4277-bc2c-8efed89cc7b3	TransactionCompletedEvent	{"note": "Connectivity audit P2P", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "e170b051-64e5-4b87-ad5c-a706dc7a6669", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:17:49.031464551Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "ca111111-1111-1111-1111-111111111111", "targetUserId": "cb222222-2222-2222-2222-222222222222", "transactionId": "4b58e154-3e44-4277-bc2c-8efed89cc7b3", "sourceWalletId": "a1111111-1111-1111-1111-111111111111", "targetWalletId": "b2222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 4900000, "targetBalanceAfter": 1100000}	PUBLISHED	0	2026-11-30 06:17:49.034136+00	2026-11-30 06:17:49.804781+00
706ba142-246b-4877-a280-3e667036fc24	Transaction	a21db971-6adf-4b8e-8482-935ceddd896a	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796361238204", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "97b6d72e-f2e3-42b4-bf63-dcd654eb7e66", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:13:58.394961702Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "a21db971-6adf-4b8e-8482-935ceddd896a", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 05:13:58.39563+00	2026-12-04 05:13:58.912459+00
991b7736-08d1-47c3-95c8-1d29f9df2471	Transaction	c87061a0-d547-441d-8dcc-6085fcd79a6e	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796019623150-414", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "2d925dfe-e06f-4d25-9772-44edfe4fedd0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:20:23.320544255Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "c87061a0-d547-441d-8dcc-6085fcd79a6e", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:20:23.322376+00	2026-11-30 06:20:23.332868+00
cb4e5cee-4319-4a1f-a23a-1adc76812ea4	Transaction	bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796361238204", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "9e771c50-fe45-4903-8153-b4bf4245c9a2", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:13:58.583304910Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 05:13:58.58414+00	2026-12-04 05:13:58.925513+00
bad1d6fe-f8c8-467e-9e15-8e5ec39ff222	Transaction	589bb671-5000-4b32-b0b2-14d7fae5a773	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796019623150-414", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "fbf90545-4eaa-44fe-8e4d-e6f65206306b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:20:23.632713550Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "589bb671-5000-4b32-b0b2-14d7fae5a773", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:20:23.634778+00	2026-11-30 06:20:23.849453+00
0ca27747-40b7-4900-bd4e-b6ffb4be1bca	Transaction	DEP-1796020841929-595	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen", "type": "CASH_DEPOSIT", "amount": 5000000, "status": "SUCCESS", "eventId": "evt-DEP-1796020841929-595", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-30T06:40:43.534402387Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "DEP-1796020841929-595", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": 89339030}	PUBLISHED	0	2026-11-30 06:40:43.763954+00	2026-11-30 06:40:43.916816+00
190b1195-2966-40ca-8bef-f8d2c4faacce	Transaction	9dfa0d6d-2420-48d1-930b-0c3d34fa6699	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796361363731 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 1000000, "status": "SUCCESS", "eventId": "f1255cd2-43ce-4ce4-93f2-9bd19e2e3aaf", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:16:03.759459792Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "9dfa0d6d-2420-48d1-930b-0c3d34fa6699", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49000054, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:16:03.760594+00	2026-12-04 05:16:03.832064+00
2d1221e4-9edc-4d23-b893-3cba0794be55	Transaction	0a8b4483-88eb-4231-a888-e934217a1c87	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796361238204 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "2ea83cd4-cff1-4161-acc3-23224cddae79", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:13:58.225607355Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "0a8b4483-88eb-4231-a888-e934217a1c87", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:13:58.226698+00	2026-12-04 05:13:58.402019+00
1298c5be-f092-4ed2-a45b-e8b4c040b8d6	Transaction	bb3bf364-5ad2-4a6a-af24-db2280dc042f	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "af8a288b-a4de-4f74-a0b4-c40f1525510f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:18:05.881943196Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4d59a962-fc85-487e-8af1-fcc37dbd631a", "targetUserId": "749cc6cd-82c0-4c4d-b3ad-8cf53220c939", "transactionId": "bb3bf364-5ad2-4a6a-af24-db2280dc042f", "sourceWalletId": "e135b718-d413-4bf1-806d-e10d13ec0265", "targetWalletId": "654db2ac-0796-44b0-9480-a10d194dc431", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:18:05.884936+00	2026-11-28 13:18:06.491863+00
00c5e95b-3621-4b23-b5dc-b7994aa72a95	Transaction	bb3bf364-5ad2-4a6a-af24-db2280dc042f	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "b57f66bf-674f-401e-9afc-436785c04783", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:18:05.985328688Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "4d59a962-fc85-487e-8af1-fcc37dbd631a", "targetUserId": "749cc6cd-82c0-4c4d-b3ad-8cf53220c939", "transactionId": "bb3bf364-5ad2-4a6a-af24-db2280dc042f", "sourceWalletId": "e135b718-d413-4bf1-806d-e10d13ec0265", "targetWalletId": "654db2ac-0796-44b0-9480-a10d194dc431", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:18:05.985856+00	2026-11-28 13:18:07.235645+00
b7f4c9bb-4d73-4bf2-88ee-5422deaa1412	Transaction	fb6b04eb-595f-4f2f-8079-db7ab7198e42	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "9ed04a9b-6349-4580-9049-620502b97fd9", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T13:18:23.927470635Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "fb6b04eb-595f-4f2f-8079-db7ab7198e42", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 13:18:23.928172+00	2026-11-28 13:18:24.447207+00
071a84ab-c0d9-46a6-b6fc-3ece220c06c2	Transaction	7a07d380-a27f-4613-bafa-ca1869715fd5	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "dc5409ed-01d7-400d-a759-64322b3fe4c6", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T18:24:37.089512296Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "7a07d380-a27f-4613-bafa-ca1869715fd5", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 18:24:37.178502+00	2026-11-28 18:24:37.981286+00
25f67d4e-2d53-4229-afe5-e06102b4888d	Transaction	7a07d380-a27f-4613-bafa-ca1869715fd5	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 500000, "status": "SUCCESS", "eventId": "e5ebc07d-b75d-4fb8-806b-44bae7a64f93", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T18:24:39.707714079Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "7a07d380-a27f-4613-bafa-ca1869715fd5", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 99500000, "targetBalanceAfter": 2000000}	PUBLISHED	0	2026-11-28 18:24:39.710168+00	2026-11-28 18:24:40.055078+00
081cd6ce-29e0-40c7-97b7-2b2134dcca1b	Transaction	41867422-c4cd-43e9-a55e-2a4bc0844da0	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 1000000, "status": "INITIATED", "eventId": "9d5a4e1e-28d5-4201-83b9-5efc820c6182", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T19:08:52.986492097Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "41867422-c4cd-43e9-a55e-2a4bc0844da0", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-28 19:08:52.991553+00	2026-11-28 19:08:53.315047+00
719246aa-4874-4f8c-822a-074103ebbfdd	Transaction	41867422-c4cd-43e9-a55e-2a4bc0844da0	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 1000000, "status": "SUCCESS", "eventId": "dc89f172-785a-41b0-abb1-a3f097692f99", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-28T19:08:53.037198706Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "41867422-c4cd-43e9-a55e-2a4bc0844da0", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 98500000, "targetBalanceAfter": 3000000}	PUBLISHED	0	2026-11-28 19:08:53.038485+00	2026-11-28 19:08:53.322952+00
6d0f5fc7-e388-4f12-b885-cfa9c34bdabf	Transaction	aac9411e-e5ec-4d01-95b2-ccd2d00e1e97	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "23533670-398b-4ede-80a5-f95124ba2b35", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:25:38.324959742Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "21a7523f-cf39-4004-a555-76f1945dc218", "targetUserId": "ec135151-6321-4731-b4b1-5abec178ad19", "transactionId": "aac9411e-e5ec-4d01-95b2-ccd2d00e1e97", "sourceWalletId": "eccdfb4d-4457-4404-ad47-ab50f2528ee3", "targetWalletId": "95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:25:38.373507+00	2026-11-30 00:25:39.64827+00
a1b00134-1a2e-4fcd-93d6-62ca0984800f	Transaction	aac9411e-e5ec-4d01-95b2-ccd2d00e1e97	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "0baedf2f-b196-4397-be95-c45104ec8199", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:25:40.900010597Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "21a7523f-cf39-4004-a555-76f1945dc218", "targetUserId": "ec135151-6321-4731-b4b1-5abec178ad19", "transactionId": "aac9411e-e5ec-4d01-95b2-ccd2d00e1e97", "sourceWalletId": "eccdfb4d-4457-4404-ad47-ab50f2528ee3", "targetWalletId": "95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:25:40.903116+00	2026-11-30 00:25:41.339223+00
2626dd6b-3683-4024-a6c7-5e984b0b0c36	Transaction	6394f281-c6bc-4c12-8665-b1d1b2480bdd	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796019623150-414 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "949604c5-690f-4b7f-a844-92494fb64ba2", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T06:20:23.954288136Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "6394f281-c6bc-4c12-8665-b1d1b2480bdd", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:20:23.956334+00	2026-11-30 06:20:24.368496+00
38768301-6a0e-4766-b54f-4829d9fc55ec	Transaction	41a85338-f5f0-480b-a274-20985245e423	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "961a272d-f3ef-4337-855e-4a3239f77e7e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:25:41.245221522Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "21a7523f-cf39-4004-a555-76f1945dc218", "targetUserId": "ec135151-6321-4731-b4b1-5abec178ad19", "transactionId": "41a85338-f5f0-480b-a274-20985245e423", "sourceWalletId": "eccdfb4d-4457-4404-ad47-ab50f2528ee3", "targetWalletId": "95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:25:41.257348+00	2026-11-30 00:25:41.367086+00
91f03ce8-acd2-4ee5-8162-d7f0428436eb	Transaction	41a85338-f5f0-480b-a274-20985245e423	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "e49b360f-2c0c-4bf3-945b-53ce89f60762", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:25:41.370233769Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "21a7523f-cf39-4004-a555-76f1945dc218", "targetUserId": "ec135151-6321-4731-b4b1-5abec178ad19", "transactionId": "41a85338-f5f0-480b-a274-20985245e423", "sourceWalletId": "eccdfb4d-4457-4404-ad47-ab50f2528ee3", "targetWalletId": "95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:25:41.379831+00	2026-11-30 00:25:41.915745+00
a042ad41-5cbc-47fd-8eb8-fca12ecd337a	Transaction	3d7622e1-5748-4c02-bf7f-f0f5d99c8a12	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "2ba8ce2e-2657-438b-8aa4-7bffed18850e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:28:44.000903173Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83", "targetUserId": "9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56", "transactionId": "3d7622e1-5748-4c02-bf7f-f0f5d99c8a12", "sourceWalletId": "25ef68c3-c3a0-4295-9028-b70c951e937b", "targetWalletId": "0c346e49-7085-4311-826f-6956144d471a", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:28:44.007419+00	2026-11-30 00:28:44.317608+00
9aa0d7af-177d-43cb-9bf4-8b36040b3db2	Transaction	3d7622e1-5748-4c02-bf7f-f0f5d99c8a12	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "b51d7502-130a-4cc5-9bca-ada1d67f0a1b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:28:44.064402401Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83", "targetUserId": "9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56", "transactionId": "3d7622e1-5748-4c02-bf7f-f0f5d99c8a12", "sourceWalletId": "25ef68c3-c3a0-4295-9028-b70c951e937b", "targetWalletId": "0c346e49-7085-4311-826f-6956144d471a", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:28:44.066312+00	2026-11-30 00:28:44.330311+00
0b48c850-e6d5-44c7-87ee-9fcaf74fd9fb	Transaction	c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "e0421c6d-5187-44eb-b153-960bb2704529", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:28:44.239413244Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83", "targetUserId": "9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56", "transactionId": "c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a", "sourceWalletId": "25ef68c3-c3a0-4295-9028-b70c951e937b", "targetWalletId": "0c346e49-7085-4311-826f-6956144d471a", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:28:44.243844+00	2026-11-30 00:28:44.347098+00
958d80e0-1cec-44ad-9b27-fea9b93edae4	Transaction	c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "e5c161c2-24ba-4ab3-853c-33e89653d16d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:28:44.281160858Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83", "targetUserId": "9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56", "transactionId": "c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a", "sourceWalletId": "25ef68c3-c3a0-4295-9028-b70c951e937b", "targetWalletId": "0c346e49-7085-4311-826f-6956144d471a", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:28:44.282225+00	2026-11-30 00:28:44.3713+00
2407be27-3298-4549-bc98-9711cd84b969	Transaction	ab2a0f74-bf9d-4593-ba52-526d821a7661	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "8b92e091-c21c-4f53-81dc-55e4c45eb279", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:28:47.445758231Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "ab2a0f74-bf9d-4593-ba52-526d821a7661", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:28:47.447588+00	2026-11-30 00:28:47.904104+00
56def5be-263a-4aa7-9e1f-8a2f3f25f9c2	Transaction	76b5fc2e-c90c-4033-95ff-6d10b9e45203	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "fada935e-ee8a-491d-810d-0a8c9ba85443", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:31:10.595662615Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b", "targetUserId": "389f1324-b574-4542-80bd-5a736589060b", "transactionId": "76b5fc2e-c90c-4033-95ff-6d10b9e45203", "sourceWalletId": "c2c75b0b-6f76-4def-b893-5790e2615793", "targetWalletId": "58975958-2614-438f-bd9d-a56778c02052", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:31:10.597549+00	2026-11-30 00:31:10.926397+00
f3d51b73-f299-48cf-a6d1-3f86e7ea5b54	Transaction	de8e16ec-bcb2-4137-96f9-b87ab16f7aa9	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "45b6d674-30cc-4a5f-ad70-627ed3964ebf", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:31:10.775987725Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b", "targetUserId": "389f1324-b574-4542-80bd-5a736589060b", "transactionId": "de8e16ec-bcb2-4137-96f9-b87ab16f7aa9", "sourceWalletId": "c2c75b0b-6f76-4def-b893-5790e2615793", "targetWalletId": "58975958-2614-438f-bd9d-a56778c02052", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:31:10.78267+00	2026-11-30 00:31:10.940224+00
37e3ea95-3fc9-4e58-a46a-60ff4e9abd72	Transaction	76b5fc2e-c90c-4033-95ff-6d10b9e45203	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "f889fed7-fb68-41d9-b29f-84532b928d2d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:31:10.545161783Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b", "targetUserId": "389f1324-b574-4542-80bd-5a736589060b", "transactionId": "76b5fc2e-c90c-4033-95ff-6d10b9e45203", "sourceWalletId": "c2c75b0b-6f76-4def-b893-5790e2615793", "targetWalletId": "58975958-2614-438f-bd9d-a56778c02052", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:31:10.55114+00	2026-11-30 00:31:10.913366+00
c88fc862-0c82-4373-bc86-1a41cd8088ce	Transaction	de8e16ec-bcb2-4137-96f9-b87ab16f7aa9	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "cb21dee7-ca9b-4cbc-987a-26dc68729404", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:31:10.854171600Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b", "targetUserId": "389f1324-b574-4542-80bd-5a736589060b", "transactionId": "de8e16ec-bcb2-4137-96f9-b87ab16f7aa9", "sourceWalletId": "c2c75b0b-6f76-4def-b893-5790e2615793", "targetWalletId": "58975958-2614-438f-bd9d-a56778c02052", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:31:10.857802+00	2026-11-30 00:31:10.954757+00
bb40c87a-2e2f-4760-8e26-c5d1d641f47f	Transaction	2a5208f8-580d-4051-b462-bf1d8fc202b3	TransactionInitiatedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "86f9dc0c-5746-4f07-b85e-a501a59dc361", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:40:45.937233851Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "2a5208f8-580d-4051-b462-bf1d8fc202b3", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:40:45.939379+00	2026-11-30 06:40:46.049044+00
33c34994-dfd0-45f7-b845-e023ffb01636	Transaction	e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "d4697d6a-39ec-485b-aef2-85ea542500f2", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:31:15.013938538Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "e556663a-7a2c-4e1b-b571-dbbbbe7ab07d", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:31:15.017325+00	2026-11-30 00:31:15.486882+00
c74e4433-17cd-476d-921d-b4cc1ce5a976	Transaction	b524b550-e236-45b9-91cd-458769055c1b	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1795999741447-639", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "bb9e342f-85b9-4d01-9fc2-aa27c72ff6ea", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:49:03.043394042Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "b524b550-e236-45b9-91cd-458769055c1b", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:49:03.064542+00	2026-11-30 00:49:03.799214+00
a058f330-01b0-45cc-9107-14b92aab812c	Transaction	de6fab96-62dc-4b49-bc91-bf1bd3c936be	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1795999741447-639", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "b8f5b8ba-0441-4258-ac7e-4fcf34fb9587", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:49:03.681273042Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "de6fab96-62dc-4b49-bc91-bf1bd3c936be", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:49:03.683913+00	2026-11-30 00:49:04.318763+00
17b8d7e6-a8f1-4b1e-bb20-47ae9989c688	Transaction	35ff30e8-2035-4340-8749-f5b636b961c5	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1795999741447-639 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "a2e0d511-6cd7-420f-ae77-6fd6201df23c", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T00:49:04.125971536Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "35ff30e8-2035-4340-8749-f5b636b961c5", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:49:04.128645+00	2026-11-30 00:49:04.340671+00
bac5fd9b-3d56-49bd-9b54-d4d533f94ef0	Transaction	781fd18b-9e20-4c00-9063-c7fe785e7b56	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796000044929-338", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "da3afac8-5611-44b1-8a63-38b553e082a2", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:54:05.038559502Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "781fd18b-9e20-4c00-9063-c7fe785e7b56", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:54:05.039459+00	2026-11-30 00:54:05.305593+00
fe9f7a57-ab08-4552-ba74-3f4f60c98abc	Transaction	1bb3d973-ff36-4001-a0ff-f74fd574f870	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796000044929-338", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "bde6ede0-bbb8-4be5-a079-efefcfafdc38", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T00:54:05.205282070Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "1bb3d973-ff36-4001-a0ff-f74fd574f870", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:54:05.206641+00	2026-11-30 00:54:05.314583+00
00eaf380-ab07-4bf4-bddf-dfc629035eed	Transaction	2a0a9872-2f3b-4f0d-995e-cede2c352649	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796000044929-338 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "9e4a08a8-cdbe-4914-97e0-7a68c6b270e0", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T00:54:05.408754693Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "2a0a9872-2f3b-4f0d-995e-cede2c352649", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 00:54:05.410343+00	2026-11-30 00:54:05.829063+00
4044915a-27d6-4fb0-ad9b-a6333c8a62e9	Transaction	7a03a871-57f5-4e08-ac98-666832f77d76	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796001519159-614", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "d8abdb7f-993c-4afb-acae-ec9fafaa4fae", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T01:18:42.740741813Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "7a03a871-57f5-4e08-ac98-666832f77d76", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 01:18:42.790779+00	2026-11-30 01:18:43.692606+00
0ba85f47-6ff2-4506-96ea-abeb693154a8	Transaction	DEP-1796020843988-421	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Bob Tran", "type": "CASH_DEPOSIT", "amount": 80000000, "status": "SUCCESS", "eventId": "evt-DEP-1796020843988-421", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-30T06:40:44.281953573Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "DEP-1796020843988-421", "sourceWalletId": null, "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": 85000000}	PUBLISHED	0	2026-11-30 06:40:44.289032+00	2026-11-30 06:40:44.499342+00
b3cb8c68-5f72-4853-ae01-61fa2a4fad6f	Transaction	fac56e62-f51b-4a9a-be64-ce3038922f82	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796001519159-614", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "017f204e-d2b9-4ee7-ab7b-77a0d0d5c01d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T01:18:43.357335588Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "fac56e62-f51b-4a9a-be64-ce3038922f82", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 01:18:43.358318+00	2026-11-30 01:18:44.252809+00
9940ce04-c90d-480e-b348-895c453c93db	Transaction	797367d4-8d42-462a-8916-9c6ea1c0b0b0	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796001519159-614 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "65fc00a6-e74d-4f5f-b3f4-4878115c0544", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T01:18:44.104598196Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "797367d4-8d42-462a-8916-9c6ea1c0b0b0", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 01:18:44.105301+00	2026-11-30 01:18:44.311165+00
c033d104-09fc-400e-b0cb-7bd0647d2905	Transaction	d9b31347-577f-4b6e-837b-889ce1287fcb	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796001562685-279", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "465ed732-e1de-48e0-8ed8-68ba9deabc8e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T01:19:23.227462634Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "d9b31347-577f-4b6e-837b-889ce1287fcb", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 01:19:23.231227+00	2026-11-30 01:19:23.716731+00
aaf1b8a5-27c7-428e-ae3d-a1c8e4a38c3c	Transaction	4b61e16b-36ec-4547-93c5-005d0c4018e2	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796001562685-279", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "42447bb5-611f-4482-8cde-a74ddb4b84f3", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T01:19:23.652653154Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "4b61e16b-36ec-4547-93c5-005d0c4018e2", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 01:19:23.655284+00	2026-11-30 01:19:23.729844+00
93a61f0a-be2d-4663-8fe7-0901c7a89c19	Transaction	3243322a-64a3-4fdb-994a-b1acf23240f7	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796001562685-279 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "19ebdbef-039f-4b03-8a9a-5d533f329a06", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-11-30T01:19:24.205247516Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "3243322a-64a3-4fdb-994a-b1acf23240f7", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 01:19:24.207213+00	2026-11-30 01:19:24.300916+00
fd9427b7-a4a2-455c-ba7b-79e7276bb91f	Transaction	41aab04e-8bb8-4502-ac47-fc41c602c6b4	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "INITIATED", "eventId": "00af61c5-f2fd-4007-8e96-71dce56c8cf7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T03:00:39.604189825Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "41aab04e-8bb8-4502-ac47-fc41c602c6b4", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 03:00:39.634334+00	2026-11-30 03:00:40.261024+00
24d46c4c-702c-46a6-bd43-fa8fd4fd291b	Transaction	41aab04e-8bb8-4502-ac47-fc41c602c6b4	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "SUCCESS", "eventId": "e7de0504-e62e-4a39-8f93-cac671e59058", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T03:00:40.823548061Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "41aab04e-8bb8-4502-ac47-fc41c602c6b4", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 96500000, "targetBalanceAfter": 5000000}	PUBLISHED	0	2026-11-30 03:00:40.825173+00	2026-11-30 03:00:41.30143+00
a3458662-1ea3-495c-9305-d1f4a83fda38	Transaction	0f466077-1df2-435e-9753-281eb2eb1339	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796361363731", "type": "SAVINGS_SETTLE", "amount": 1000005, "status": "SUCCESS", "eventId": "1afab30e-5081-484c-90a0-00693e0ddbe2", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:16:03.878976986Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "0f466077-1df2-435e-9753-281eb2eb1339", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000059}	PUBLISHED	0	2026-12-04 05:16:03.880368+00	2026-12-04 05:16:04.346733+00
0271583f-e5a8-41cd-b8df-9e4fd00594d2	Transaction	2a5208f8-580d-4051-b462-bf1d8fc202b3	TransactionCompletedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "a6f88917-5b86-4a0b-ba3c-afec47e69d49", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:40:46.193417977Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "2a5208f8-580d-4051-b462-bf1d8fc202b3", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": 84900000, "targetBalanceAfter": 89439030}	PUBLISHED	0	2026-11-30 06:40:46.194853+00	2026-11-30 06:40:46.576631+00
c73b2819-b54e-492b-ac73-eb489884fcf5	Transaction	ed0a926c-1fae-469d-8c62-a0af11c4c70f	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "a46909d7-adc4-46c5-a0fd-e9f4fdb0b724", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:31:56.135766020Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "ed0a926c-1fae-469d-8c62-a0af11c4c70f", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:31:56.1373+00	2026-12-04 05:31:56.484214+00
c2eb9577-f097-48a3-9785-090c8b9f1914	Transaction	0299746d-5431-4a09-bbac-891e1935a4dd	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JQQ0K-011U0: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "361bbf13-1b24-4aaa-81fc-1b437709e641", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:00.404057246Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "0299746d-5431-4a09-bbac-891e1935a4dd", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:32:00.407049+00	2026-12-04 05:32:00.518467+00
254c2689-33ab-4ee8-8cac-9f27881d69f5	Transaction	193c0982-00ea-400d-904e-7d22c110f61f	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "e72c91c0-f217-4d3f-a088-3787e2662549", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:32:00.855569167Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "193c0982-00ea-400d-904e-7d22c110f61f", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:32:00.857269+00	2026-12-04 05:32:01.036286+00
8ff11287-30b6-43a5-8f53-a0da6a2caf8b	Transaction	61444234-176a-4d14-b511-b378a112222e	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JQTJP-R4ZSW: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "7c78108e-6eac-466d-a4a9-843fa498a477", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:03.067599178Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "61444234-176a-4d14-b511-b378a112222e", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:32:03.071547+00	2026-12-04 05:32:03.585306+00
047f4386-8355-45d7-bacd-010490342621	Transaction	3cd18a20-d73b-4a98-b6f9-af72a1041a5e	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "d2d7a8c3-ccdf-4d6f-8560-c5abfafe6164", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:16.296009123Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "3cd18a20-d73b-4a98-b6f9-af72a1041a5e", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:32:16.298281+00	2026-12-04 05:32:16.741268+00
6fe3ab9c-763b-4bfa-a38b-b218b9c8633a	Transaction	b8bf6bc7-397b-43ee-ba43-0076d20ca873	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-F47AC4F150 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "8726aca4-efb8-487d-a2b7-4c6cefe0c3b1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:17.758870014Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "b8bf6bc7-397b-43ee-ba43-0076d20ca873", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:32:17.764588+00	2026-12-04 05:32:18.294688+00
08a583e7-c53e-444e-ba95-6a80025081e3	Transaction	e796ca0f-338f-4f4d-9134-a1f10185297c	TransactionCompletedEvent	{"note": "Mua ST70K cho 0912345678", "type": "VAS_TELCO", "amount": 70000, "status": "SUCCESS", "eventId": "b359c2d6-3a08-4b26-a642-19196e01dd3a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:18.450982264Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "e796ca0f-338f-4f4d-9134-a1f10185297c", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49930000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:32:18.457267+00	2026-12-04 05:32:18.81784+00
05b9b178-b190-4c10-a4fc-a1a723548b5e	Transaction	DEP-1796020948079-244	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - NGUYỄN VĂN THẬT", "type": "CASH_DEPOSIT", "amount": 500000, "status": "SUCCESS", "eventId": "evt-DEP-1796020948079-244", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-30T06:42:28.114827496Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "439c52f1-7300-4545-aa85-bb777882e285", "transactionId": "DEP-1796020948079-244", "sourceWalletId": null, "targetWalletId": "baadf17e-43c3-4a67-9f25-3897ad658c14", "sourceBalanceAfter": null, "targetBalanceAfter": 500000}	PUBLISHED	0	2026-11-30 06:42:28.123388+00	2026-11-30 06:42:28.481109+00
153f49f1-faec-4800-87dc-eaf13af14fdd	Transaction	5bc4d06a-0bcc-43f7-b200-f1333deded92	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "9b282fbc-e17b-4fe8-9266-49318ec8025f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:53:11.389635644Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d978916d-e67a-4309-bcc1-7b141cc14f2f", "targetUserId": "155d4b64-bbd0-409b-94c6-661299ff624c", "transactionId": "5bc4d06a-0bcc-43f7-b200-f1333deded92", "sourceWalletId": "5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d", "targetWalletId": "e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:53:11.3957+00	2026-11-30 06:53:12.050138+00
a8f46b71-cdf6-436a-ac08-a0526582152a	Transaction	5bc4d06a-0bcc-43f7-b200-f1333deded92	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "8b22fe45-c04f-406c-9211-ddd574a82f50", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:53:11.495402543Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d978916d-e67a-4309-bcc1-7b141cc14f2f", "targetUserId": "155d4b64-bbd0-409b-94c6-661299ff624c", "transactionId": "5bc4d06a-0bcc-43f7-b200-f1333deded92", "sourceWalletId": "5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d", "targetWalletId": "e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:53:11.496883+00	2026-11-30 06:53:12.124998+00
36f4f087-6c1f-4031-a6c5-53814c618bd0	Transaction	ca6e7bcb-c6c8-4723-9dae-fe78af3536a5	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "dfaaf6f7-501e-4640-b7d4-9c1a539fcee6", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:53:11.793735580Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d978916d-e67a-4309-bcc1-7b141cc14f2f", "targetUserId": "155d4b64-bbd0-409b-94c6-661299ff624c", "transactionId": "ca6e7bcb-c6c8-4723-9dae-fe78af3536a5", "sourceWalletId": "5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d", "targetWalletId": "e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:53:11.795389+00	2026-11-30 06:53:12.676263+00
804df249-33b8-4b86-926e-d6de12e20868	Transaction	ca6e7bcb-c6c8-4723-9dae-fe78af3536a5	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "77be60ea-927e-4430-a148-b8e4444295fc", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:53:12.170373978Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d978916d-e67a-4309-bcc1-7b141cc14f2f", "targetUserId": "155d4b64-bbd0-409b-94c6-661299ff624c", "transactionId": "ca6e7bcb-c6c8-4723-9dae-fe78af3536a5", "sourceWalletId": "5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d", "targetWalletId": "e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:53:12.172483+00	2026-11-30 06:53:13.090178+00
11d6ef62-7afc-4847-9757-2c01e28d70e9	Transaction	a2c3fe7d-52dd-4387-8c85-ba0490df1e89	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "a5409678-6797-4e5e-8c62-bf59527c1930", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T06:53:34.732502186Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "a2c3fe7d-52dd-4387-8c85-ba0490df1e89", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 06:53:34.733492+00	2026-11-30 06:53:35.249152+00
42d21637-3350-4a1f-88de-3f1daeafe933	Transaction	61127dd4-3080-4d89-9633-86b8ead85247	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "8ad60e09-7d62-4267-93ef-697ce582d0b7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T07:00:11.540003990Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "61127dd4-3080-4d89-9633-86b8ead85247", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-11-30 07:00:11.542517+00	2026-11-30 07:00:11.572941+00
b6a6043b-0425-4ace-8860-95f576ddb66f	Transaction	61127dd4-3080-4d89-9633-86b8ead85247	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "9cd0e273-83c3-4444-8057-be7a4ee983c7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-11-30T07:00:11.591114738Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "61127dd4-3080-4d89-9633-86b8ead85247", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 76500000, "targetBalanceAfter": 104900000}	PUBLISHED	0	2026-11-30 07:00:11.592298+00	2026-11-30 07:00:12.086213+00
fb21b17e-e545-4afb-97dc-83be8f67ad7a	Transaction	DEP-1796022412961-343	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_HK - BÙI VĂN DĨ", "type": "CASH_DEPOSIT", "amount": 200000000, "status": "SUCCESS", "eventId": "evt-DEP-1796022412961-343", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-11-30T07:06:58.931090594Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "transactionId": "DEP-1796022412961-343", "sourceWalletId": null, "targetWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "sourceBalanceAfter": null, "targetBalanceAfter": 276500000}	PUBLISHED	0	2026-11-30 07:06:58.941057+00	2026-11-30 07:06:59.103013+00
cc59f1a2-5d8e-4552-86c8-a828f6a5c64d	Transaction	64945a90-ee59-45a5-a059-41177ccdf0ae	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "a3025811-eeb7-4fca-921f-c8d3ea59f58f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T17:34:07.113807930Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "64945a90-ee59-45a5-a059-41177ccdf0ae", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 17:34:07.186805+00	2026-12-01 17:34:08.12179+00
e0dbdf5e-67f8-45b3-968a-838e336c1c83	Transaction	b4538474-d1af-4a20-b2ff-a90476590dd7	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796361726148 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "89e7a303-51a6-458c-86d9-dca5c96f875d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:07.453166313Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "b4538474-d1af-4a20-b2ff-a90476590dd7", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:07.47033+00	2026-12-04 05:22:08.092756+00
5c8d3dec-6e91-4eca-886d-d5a171ef4f5e	Transaction	64945a90-ee59-45a5-a059-41177ccdf0ae	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "03fa15a2-969a-47cd-ad76-4c00942781ee", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T17:34:09.983040401Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "64945a90-ee59-45a5-a059-41177ccdf0ae", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 256500000, "targetBalanceAfter": 124900000}	PUBLISHED	0	2026-12-01 17:34:09.986868+00	2026-12-01 17:34:10.255458+00
ede2a7a8-1286-4bed-af63-c69eee59dfc8	Transaction	DEP-1796148559602-737	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen", "type": "CASH_DEPOSIT", "amount": 5000000, "status": "SUCCESS", "eventId": "evt-DEP-1796148559602-737", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-01T18:09:19.834812478Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "DEP-1796148559602-737", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": 95895535}	PUBLISHED	0	2026-12-01 18:09:19.871703+00	2026-12-01 18:09:20.207588+00
aa19467d-19a2-4f62-a6bf-149e5c9932ac	Transaction	DEP-1796148560040-458	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Bob Tran", "type": "CASH_DEPOSIT", "amount": 80000000, "status": "SUCCESS", "eventId": "evt-DEP-1796148560040-458", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-01T18:09:20.202316527Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "DEP-1796148560040-458", "sourceWalletId": null, "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": 204900000}	PUBLISHED	0	2026-12-01 18:09:20.209472+00	2026-12-01 18:09:20.720174+00
8ef61f39-4bee-44ea-a0d1-bda78c353a48	Transaction	e0bfef43-20c4-4e3b-8edf-929738f07111	TransactionInitiatedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "97468567-1f96-4b48-88c6-00f6691c30cd", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:09:21.599826655Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "e0bfef43-20c4-4e3b-8edf-929738f07111", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:09:21.60519+00	2026-12-01 18:09:21.741017+00
e16d8731-042a-4b1a-8c1f-ca5babe3c966	Transaction	e0bfef43-20c4-4e3b-8edf-929738f07111	TransactionCompletedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "57f2fbcd-c727-4ead-9df6-3303662fe27d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:09:21.688688344Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "e0bfef43-20c4-4e3b-8edf-929738f07111", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": 204800000, "targetBalanceAfter": 95995535}	PUBLISHED	0	2026-12-01 18:09:21.690536+00	2026-12-01 18:09:21.753757+00
bb50aca0-a842-4fad-a343-76b4de2051b6	Transaction	d0ad7f04-27e2-4961-9a7a-d13a89438481	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796148985056-326", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "3f56c13f-d46d-4bf2-bc56-2592c1e03efd", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:16:25.538925433Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "d0ad7f04-27e2-4961-9a7a-d13a89438481", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:16:25.539895+00	2026-12-01 18:16:25.705074+00
fd01fbcf-7a9f-4bb5-9397-414de119f5d9	Transaction	2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796148985056-326", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "60f81ab7-3f2e-4b2d-b27b-c9cd2e367134", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:16:25.932880477Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:16:25.935375+00	2026-12-01 18:16:26.215969+00
0b90cc34-9d1d-420c-b8f7-c716cdb7e212	Transaction	177d6176-a985-483b-bc94-46b5497ed7c1	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796148985056-326 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "407ab7ea-1616-4533-8a3e-e3b20ce4778d", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-12-01T18:16:26.328083449Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "177d6176-a985-483b-bc94-46b5497ed7c1", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:16:26.329618+00	2026-12-01 18:16:26.7562+00
9ce0adbf-f8f4-4bfc-bfac-227822789049	Transaction	6f80c2b3-690a-4e0b-bc82-59feabab7197	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796149107478-795", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "74ee39e6-647f-466b-8e7f-df339761e548", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:18:40.792737254Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "transactionId": "6f80c2b3-690a-4e0b-bc82-59feabab7197", "sourceWalletId": null, "targetWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:18:40.794782+00	2026-12-01 18:18:41.075374+00
852501ee-35aa-4629-85f4-f0fd07d20d6d	Transaction	88490ae6-874e-42ae-b91b-2897167ac787	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796361726148", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "9cd84502-5cca-407e-8a52-3c7d3f07dae4", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:08.541940019Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "88490ae6-874e-42ae-b91b-2897167ac787", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 05:22:08.543713+00	2026-12-04 05:22:08.611598+00
67b01cf6-1eaa-40e2-8a3f-19d7c177dcee	Transaction	8343f9eb-03fb-4461-ac48-fabf094e82f4	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796149141148-139", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "4416f089-6031-4824-8ef4-fd7a25f4bcae", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:19:01.271085832Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "8343f9eb-03fb-4461-ac48-fabf094e82f4", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:19:01.272818+00	2026-12-01 18:19:01.665659+00
3f9ba5ae-542c-4134-b7a3-b4a3a841fb84	Transaction	b7566003-59e9-4d96-a669-838e4651e329	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796149141148-139", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "f98a958e-b54b-417e-a94d-557f168d13c0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:19:01.504246165Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "b7566003-59e9-4d96-a669-838e4651e329", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:19:01.506962+00	2026-12-01 18:19:01.685434+00
5fc571b1-57b6-4c54-9011-76bd6ddade9c	Transaction	22cf183a-cdf3-4306-b7b2-941eecc457d0	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796149141148-139 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "a742a2fe-cc93-44c9-bd48-b9f85379875d", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-12-01T18:19:01.832940073Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "22cf183a-cdf3-4306-b7b2-941eecc457d0", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:19:01.834686+00	2026-12-01 18:19:02.203667+00
658b03a7-6a50-49b8-9f60-91d1fc6f225c	Transaction	DEP-1796149549480-169	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen", "type": "CASH_DEPOSIT", "amount": 5000000, "status": "SUCCESS", "eventId": "evt-DEP-1796149549480-169", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-01T18:25:49.515387255Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "DEP-1796149549480-169", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": 100995535}	PUBLISHED	0	2026-12-01 18:25:49.522936+00	2026-12-01 18:25:50.030585+00
3fdda5d7-7d0f-4254-afa5-167f7ee4290d	Transaction	DEP-1796149549587-893	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Bob Tran", "type": "CASH_DEPOSIT", "amount": 80000000, "status": "SUCCESS", "eventId": "evt-DEP-1796149549587-893", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-01T18:25:49.719287125Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "DEP-1796149549587-893", "sourceWalletId": null, "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": 284800000}	PUBLISHED	0	2026-12-01 18:25:49.725395+00	2026-12-01 18:25:50.038146+00
c44ff4e3-8f32-4c4e-a090-2c0c0c7fa421	Transaction	6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796361726148", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "02999f56-2288-46b7-aa80-77167f766c08", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:08.886683985Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "6a17ec83-31ad-44c9-b5cd-9f7088d92c5f", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 05:22:08.88813+00	2026-12-04 05:22:09.131274+00
f28ba324-809a-4d07-83ad-7316bc046756	Transaction	b6be0ad6-3eff-4978-9e82-731cd38f6351	TransactionInitiatedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "71781824-f907-454c-9e8e-ccfc35b95457", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:25:50.470139314Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "b6be0ad6-3eff-4978-9e82-731cd38f6351", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:25:50.471647+00	2026-12-01 18:25:50.552525+00
d9c3333b-3982-4fb2-83a3-43079767b156	Transaction	6e640267-5be3-495f-a0c7-6b2568cfc837	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "aa8ea9ad-a121-4ff8-a90e-eb45b162c002", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:22:09.968876844Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "6e640267-5be3-495f-a0c7-6b2568cfc837", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:09.970983+00	2026-12-04 05:22:10.157195+00
b1a71056-f469-4a0b-907a-aad2c4fd9f84	Transaction	b6be0ad6-3eff-4978-9e82-731cd38f6351	TransactionCompletedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "ed192705-3310-4d52-a41f-c421d16fdf1a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:25:50.505214935Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "b6be0ad6-3eff-4978-9e82-731cd38f6351", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": 284700000, "targetBalanceAfter": 101095535}	PUBLISHED	0	2026-12-01 18:25:50.507046+00	2026-12-01 18:25:50.561841+00
31fb811b-f85c-4ab7-988d-7e4bb0dee265	Transaction	DEP-1796149937806-805	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen", "type": "CASH_DEPOSIT", "amount": 5000000, "status": "SUCCESS", "eventId": "evt-DEP-1796149937806-805", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-01T18:32:17.840094466Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "DEP-1796149937806-805", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": 106095535}	PUBLISHED	0	2026-12-01 18:32:17.846541+00	2026-12-01 18:32:18.331419+00
4f20e270-4854-424b-8891-5057e729bd74	Transaction	DEP-1796149937954-997	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - Bob Tran", "type": "CASH_DEPOSIT", "amount": 80000000, "status": "SUCCESS", "eventId": "evt-DEP-1796149937954-997", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-01T18:32:18.095202161Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "DEP-1796149937954-997", "sourceWalletId": null, "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": 364700000}	PUBLISHED	0	2026-12-01 18:32:18.101209+00	2026-12-01 18:32:18.344423+00
fbfb2d55-5a82-43e4-8098-bb1399c8f6b6	Transaction	8d1a0209-473f-45e2-ab7f-7c1273aa1829	TransactionInitiatedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "INITIATED", "eventId": "cd86244b-227d-4edc-bcb8-2a3d9a869f0a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:32:19.009935774Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "8d1a0209-473f-45e2-ab7f-7c1273aa1829", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-01 18:32:19.014779+00	2026-12-01 18:32:19.367666+00
cd8d2c04-341a-4c8c-bbe9-3c6170ce5d5e	Transaction	8d1a0209-473f-45e2-ab7f-7c1273aa1829	TransactionCompletedEvent	{"note": "Chuyen tien P2P audit Web Quan Tri", "type": "TRANSFER", "amount": 100000, "status": "SUCCESS", "eventId": "b9910946-77ae-46c1-b9c5-2c017ce3ab8e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-01T18:32:19.089615393Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "b0b00000-0000-0000-0000-000000000002", "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "8d1a0209-473f-45e2-ab7f-7c1273aa1829", "sourceWalletId": "22222222-2222-2222-2222-222222222222", "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": 364600000, "targetBalanceAfter": 106195535}	PUBLISHED	0	2026-12-01 18:32:19.090831+00	2026-12-01 18:32:19.381699+00
ed1de3ce-17ee-4586-abb1-7e641df829b7	Transaction	76f759dc-ff6a-432e-93c7-8a9ceab49556	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "a6bbd892-bc73-4507-a722-c166cc4c5e72", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-02T14:12:28.234720470Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "071db3c5-1d9d-4837-9f7d-a5552b08c1c4", "targetUserId": "5e495757-bab1-48ad-86fc-d65e1e026d8a", "transactionId": "76f759dc-ff6a-432e-93c7-8a9ceab49556", "sourceWalletId": "ed710652-083d-4875-a2d2-3dba66960a04", "targetWalletId": "59f8e4bb-3aab-401b-8389-0d138c970218", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-02 14:12:28.361479+00	2026-12-02 14:12:30.175664+00
163e0d3f-6dfb-48ec-b4ab-e22e4d1ac588	Transaction	76f759dc-ff6a-432e-93c7-8a9ceab49556	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "8bc138d2-93cd-4b63-8df7-f9e61bd1e04b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-02T14:12:30.550470939Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "071db3c5-1d9d-4837-9f7d-a5552b08c1c4", "targetUserId": "5e495757-bab1-48ad-86fc-d65e1e026d8a", "transactionId": "76f759dc-ff6a-432e-93c7-8a9ceab49556", "sourceWalletId": "ed710652-083d-4875-a2d2-3dba66960a04", "targetWalletId": "59f8e4bb-3aab-401b-8389-0d138c970218", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-02 14:12:30.558686+00	2026-12-02 14:12:30.774041+00
4b6f35f5-b5d0-48e0-98f2-462cddc15942	Transaction	56851774-c543-4636-9bbf-b38681f28b35	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "59ee93c7-ab72-4735-8748-f6a2a3d2c754", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-02T14:12:31.058664761Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "071db3c5-1d9d-4837-9f7d-a5552b08c1c4", "targetUserId": "5e495757-bab1-48ad-86fc-d65e1e026d8a", "transactionId": "56851774-c543-4636-9bbf-b38681f28b35", "sourceWalletId": "ed710652-083d-4875-a2d2-3dba66960a04", "targetWalletId": "59f8e4bb-3aab-401b-8389-0d138c970218", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-02 14:12:31.064645+00	2026-12-02 14:12:31.374828+00
6e7a74e6-68cd-462f-91fa-79b3c5f11e57	Transaction	56851774-c543-4636-9bbf-b38681f28b35	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "48a0a68f-00f1-4bfe-931e-1e87ead1df71", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-02T14:12:31.126043463Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "071db3c5-1d9d-4837-9f7d-a5552b08c1c4", "targetUserId": "5e495757-bab1-48ad-86fc-d65e1e026d8a", "transactionId": "56851774-c543-4636-9bbf-b38681f28b35", "sourceWalletId": "ed710652-083d-4875-a2d2-3dba66960a04", "targetWalletId": "59f8e4bb-3aab-401b-8389-0d138c970218", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-02 14:12:31.127928+00	2026-12-02 14:12:31.399602+00
1bc5f3a4-0f38-461f-969c-9d4254ae966a	Transaction	b688ac4c-9fe6-47e5-9062-223308b3bb88	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 1000005, "status": "INITIATED", "eventId": "01393c06-d1e4-4dc3-9a80-bb9a8f58271b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-02T16:54:39.442906934Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "b688ac4c-9fe6-47e5-9062-223308b3bb88", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-02 16:54:39.45193+00	2026-12-02 16:54:39.613212+00
6df74aeb-3986-42d5-a8b3-c26cfb1463c9	Transaction	b688ac4c-9fe6-47e5-9062-223308b3bb88	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 1000005, "status": "SUCCESS", "eventId": "2af2c3a8-888a-4650-83e8-7d71cd628ffb", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-02T16:54:39.507579020Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "b688ac4c-9fe6-47e5-9062-223308b3bb88", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 270499995, "targetBalanceAfter": 365600005}	PUBLISHED	0	2026-12-02 16:54:39.508627+00	2026-12-02 16:54:39.620181+00
99cf7a21-f881-4564-a1f2-715510dda37d	Transaction	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "b0b95565-cfcc-4817-8ec4-569bb63c5cbc", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T11:57:16.093856255Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "b8662d84-7e6c-411e-8ea1-a8e2d29678aa", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 11:57:16.128854+00	2026-12-03 11:57:16.569786+00
53d7eb32-af58-467c-bfed-2733a559b02d	Transaction	b8662d84-7e6c-411e-8ea1-a8e2d29678aa	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "c0828b4b-0007-4e4d-9936-43a8ab9fca5e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T11:57:17.399912306Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "b8662d84-7e6c-411e-8ea1-a8e2d29678aa", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 250499995, "targetBalanceAfter": 385600005}	PUBLISHED	0	2026-12-03 11:57:17.400921+00	2026-12-03 11:57:17.605596+00
155a0d18-ac6c-456e-a047-cf7c0f760afa	Transaction	c3b91479-c708-4f69-88cd-40d6bb99c5e6	TransactionInitiatedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "INITIATED", "eventId": "1db20cf1-8f5f-4b92-961e-3ccd7f34a731", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T12:46:25.121176763Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3926c0f5-caf0-4e69-8a3e-85396e5a07be", "targetUserId": "8171ce37-a8dc-401d-b19a-11dfdea74a98", "transactionId": "c3b91479-c708-4f69-88cd-40d6bb99c5e6", "sourceWalletId": "b5e9af2b-c6d0-41da-9044-ef4a79b8623b", "targetWalletId": "c99530fd-05e2-45c1-9546-b4b96d964e53", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 12:46:25.133159+00	2026-12-03 12:46:25.640179+00
167cfb76-ba25-4c7b-828f-7b89d4e529ce	Transaction	c3b91479-c708-4f69-88cd-40d6bb99c5e6	TransactionFailedEvent	{"note": "E2E insufficient balance test", "type": "TRANSFER", "amount": 300000, "status": "FAILED", "eventId": "ae5ebcf3-d7a2-4617-9e72-a1585732f67a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T12:46:25.218043411Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3926c0f5-caf0-4e69-8a3e-85396e5a07be", "targetUserId": "8171ce37-a8dc-401d-b19a-11dfdea74a98", "transactionId": "c3b91479-c708-4f69-88cd-40d6bb99c5e6", "sourceWalletId": "b5e9af2b-c6d0-41da-9044-ef4a79b8623b", "targetWalletId": "c99530fd-05e2-45c1-9546-b4b96d964e53", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 12:46:25.220017+00	2026-12-03 12:46:25.652442+00
04a279fa-d5b7-4bc0-a0f4-ed68d13aab08	Transaction	83f341c6-7b3b-4557-87ee-c98741e6d7dc	TransactionInitiatedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "INITIATED", "eventId": "269e0116-8bb2-4757-9d31-947fa05a07c7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T12:46:25.409037962Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3926c0f5-caf0-4e69-8a3e-85396e5a07be", "targetUserId": "8171ce37-a8dc-401d-b19a-11dfdea74a98", "transactionId": "83f341c6-7b3b-4557-87ee-c98741e6d7dc", "sourceWalletId": "b5e9af2b-c6d0-41da-9044-ef4a79b8623b", "targetWalletId": "c99530fd-05e2-45c1-9546-b4b96d964e53", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 12:46:25.4144+00	2026-12-03 12:46:25.665384+00
c511dd78-2455-4170-820c-843c5824d88d	Transaction	83f341c6-7b3b-4557-87ee-c98741e6d7dc	TransactionFailedEvent	{"note": "E2E insufficient balance", "type": "TRANSFER", "amount": 500000, "status": "FAILED", "eventId": "f956e793-f3a6-4fbe-b96b-566098bf4e96", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T12:46:25.441589750Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "3926c0f5-caf0-4e69-8a3e-85396e5a07be", "targetUserId": "8171ce37-a8dc-401d-b19a-11dfdea74a98", "transactionId": "83f341c6-7b3b-4557-87ee-c98741e6d7dc", "sourceWalletId": "b5e9af2b-c6d0-41da-9044-ef4a79b8623b", "targetWalletId": "c99530fd-05e2-45c1-9546-b4b96d964e53", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 12:46:25.443846+00	2026-12-03 12:46:25.679251+00
c895b39c-fa01-4d0c-9b43-3460462bb123	Transaction	1943e5f7-19c5-4504-956f-ccb89deb4f40	TransactionCompletedEvent	{"note": "Nạp tiền vào ví", "type": "DEPOSIT", "amount": 2000000, "status": "SUCCESS", "eventId": "344f4ea4-c2a2-47de-bca8-1ccbb8617511", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T12:46:28.240526232Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a11ce000-0000-0000-0000-000000000001", "transactionId": "1943e5f7-19c5-4504-956f-ccb89deb4f40", "sourceWalletId": null, "targetWalletId": "11111111-1111-1111-1111-111111111111", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 12:46:28.242231+00	2026-12-03 12:46:28.710371+00
5fe99ca7-954f-4254-9025-33b3cd695f15	Transaction	0a5389b5-9d97-4042-957e-3996ccee3eb7	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JE5OB-JLRZG: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "cbafc3d3-4f4f-48c5-9b22-6f4c112244b9", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:12.445387889Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "0a5389b5-9d97-4042-957e-3996ccee3eb7", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:22:12.446785+00	2026-12-04 05:22:12.688045+00
5a2ee850-a064-409e-89ce-a328c3c24af9	Transaction	1ab619f8-53aa-41d9-8589-9a752ecf9f03	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "3f67579a-4772-4b38-85b4-a48635d00f9c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T14:56:11.519661256Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "1ab619f8-53aa-41d9-8589-9a752ecf9f03", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 14:56:11.537141+00	2026-12-03 14:56:12.113736+00
85fc3f4b-e41b-415f-a186-76d447cc8907	Transaction	d939b0a1-1767-477b-8a1d-6a202b45f68e	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "db823c73-1c5e-479e-8c22-a29b0d6c0890", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:22:12.627554659Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "d939b0a1-1767-477b-8a1d-6a202b45f68e", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:12.628504+00	2026-12-04 05:22:12.700794+00
2a7d05c3-10a6-43ce-afc5-76ec905fb48d	Transaction	1ab619f8-53aa-41d9-8589-9a752ecf9f03	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "5914d87c-ac36-455c-b152-1644a3f1ec4a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T14:56:13.063360499Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "1ab619f8-53aa-41d9-8589-9a752ecf9f03", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": 230499995, "targetBalanceAfter": 20000000}	PUBLISHED	0	2026-12-03 14:56:13.064572+00	2026-12-03 14:56:13.151818+00
efb3689a-e3de-460f-ade9-297bfc261b38	Transaction	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "929cf6b4-e4c4-438d-86f7-dc724a79bcc1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T15:03:04.463070697Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "6a2b9b19-65f2-4131-baa2-b34d4aa88a55", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 15:03:04.464483+00	2026-12-03 15:03:04.622527+00
9cfb9ab1-dc63-42fe-ad42-efda21416a28	Transaction	6a2b9b19-65f2-4131-baa2-b34d4aa88a55	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "2ac6bbbb-04da-4532-a229-1a6b6f5046ad", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T15:03:04.497857711Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "6a2b9b19-65f2-4131-baa2-b34d4aa88a55", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "22222222-2222-2222-2222-222222222222", "sourceBalanceAfter": 210499995, "targetBalanceAfter": 405600005}	PUBLISHED	0	2026-12-03 15:03:04.498722+00	2026-12-03 15:03:04.632179+00
4587373f-7026-403c-ad55-95186d7cbb6b	Transaction	25e05e71-f807-4970-ba5d-76d8bee9df19	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "INITIATED", "eventId": "45814cfb-4128-46d0-8342-9268928042a0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T17:22:44.787053680Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "25e05e71-f807-4970-ba5d-76d8bee9df19", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 17:22:44.812938+00	2026-12-03 17:22:45.062166+00
06e4f636-5619-49fb-b171-6cfe399407a7	Transaction	25e05e71-f807-4970-ba5d-76d8bee9df19	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 20000000, "status": "SUCCESS", "eventId": "be66c2d4-26f6-4333-ab27-f45f3f2894d6", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T17:22:45.960509305Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "25e05e71-f807-4970-ba5d-76d8bee9df19", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": 190499995, "targetBalanceAfter": 40000000}	PUBLISHED	0	2026-12-03 17:22:45.962163+00	2026-12-03 17:22:46.093743+00
54de8dc0-b3b1-46ec-9cc8-4b2da4f03fa5	Transaction	9dfed05f-2a6d-4ca5-934f-b7050d77536c	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "INITIATED", "eventId": "b5b3e79f-7bde-44fb-b41e-e1b4eb476ef4", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T17:28:14.124624609Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "9dfed05f-2a6d-4ca5-934f-b7050d77536c", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 17:28:14.125959+00	2026-12-03 17:28:14.448668+00
79636c6b-97cf-4138-989a-d2aae0f2bb68	Transaction	9dfed05f-2a6d-4ca5-934f-b7050d77536c	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "SUCCESS", "eventId": "bc5d84ff-574b-4922-bba2-ab1d11b1503c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T17:28:14.152483288Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "9dfed05f-2a6d-4ca5-934f-b7050d77536c", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": 188499995, "targetBalanceAfter": 42000000}	PUBLISHED	0	2026-12-03 17:28:14.15319+00	2026-12-03 17:28:14.454951+00
6e82af2b-6775-4869-80e2-4676f443f340	Transaction	dd7f8836-4a6e-419c-8240-4216fec61ba3	TransactionInitiatedEvent	{"note": "Chuyen tien SenBank", "type": "TRANSFER", "amount": 2000000, "status": "INITIATED", "eventId": "2e50ee64-cc77-485e-a82a-43c00d7c825c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T17:50:39.340281381Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "dd7f8836-4a6e-419c-8240-4216fec61ba3", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 17:50:39.363691+00	2026-12-03 17:50:39.920101+00
a56b2f14-e9ce-479f-9f6e-36d95289bc9c	Transaction	dd7f8836-4a6e-419c-8240-4216fec61ba3	TransactionCompletedEvent	{"note": "Chuyen tien SenBank", "type": "TRANSFER", "amount": 2000000, "status": "SUCCESS", "eventId": "63a0861e-6ad2-431f-8097-cb46c635080b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T17:50:39.435272144Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "targetUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "transactionId": "dd7f8836-4a6e-419c-8240-4216fec61ba3", "sourceWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "targetWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "sourceBalanceAfter": 186499995, "targetBalanceAfter": 44000000}	PUBLISHED	0	2026-12-03 17:50:39.436242+00	2026-12-03 17:50:39.926752+00
9c49a5c6-a15d-412f-85ca-bb11c9ac223f	Transaction	900ea731-63c6-4c2e-8c95-15ff896a415a	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "1610ee46-bcbd-45a0-b9b7-9984e1c19de6", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:19:14.342507377Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "900ea731-63c6-4c2e-8c95-15ff896a415a", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:19:14.356944+00	2026-12-03 18:19:14.933001+00
068ef242-d9aa-48c5-8066-4d0aee340bfa	Transaction	3a3fde47-4ac9-4a2e-bb70-186d5b51b7ed	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "855be679-2acd-44b9-b7f5-b63dbd52dbc8", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:19:32.749412731Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "3a3fde47-4ac9-4a2e-bb70-186d5b51b7ed", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:19:32.751236+00	2026-12-03 18:19:33.021155+00
ec8bc43c-69c4-40ff-b362-e4d7f40bf634	Transaction	9fb936ae-111a-4c07-97d9-d675050d6709	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7VQ0V5-8VYQT: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "11977ca0-c4bf-47ce-b744-cddcf2d75a0d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:19:33.597065928Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "9fb936ae-111a-4c07-97d9-d675050d6709", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:19:33.598014+00	2026-12-03 18:19:34.034624+00
513ad2b3-4a78-4216-b785-f70f17394d0f	Transaction	a1f55dd7-b9b2-49fc-bcdc-bf11238f1149	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "f230b038-26b0-43d7-a5df-12b8f4441f15", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:19:57.682671808Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "a1f55dd7-b9b2-49fc-bcdc-bf11238f1149", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:19:57.684205+00	2026-12-03 18:19:58.136738+00
005261a7-e6d4-42a2-a616-053828897e79	Transaction	b4d0b012-4991-4d60-a9ca-3e5375859b71	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7VQK3R-6TMFH: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "533b0a2e-4b21-426e-a22e-d621417d1ab4", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:19:58.509306559Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "b4d0b012-4991-4d60-a9ca-3e5375859b71", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:19:58.510647+00	2026-12-03 18:19:58.649313+00
9dcbb778-03f2-446f-b8ea-c05eb14a3d40	Transaction	c968864c-e9fb-41a5-8571-55d4abfe8abb	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "c3a1fc70-ec0e-4730-a660-8802c0391f9b", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:20:13.393444029Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "c968864c-e9fb-41a5-8571-55d4abfe8abb", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:13.3941+00	2026-12-03 18:20:13.714014+00
65bad5f4-0d6e-4fa1-a86e-1c3d23c11972	Transaction	0c499f4a-6ecb-46d3-ace6-2020f38a32af	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JE7RH-RFI6V: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "ec8b5d0a-da32-42e5-b5b5-14ec43b90fe5", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:13.965016292Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "0c499f4a-6ecb-46d3-ace6-2020f38a32af", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:22:13.966805+00	2026-12-04 05:22:14.231466+00
58b8471e-6148-4a12-9ab5-4ba40bd512ff	Transaction	c6320fc1-4893-45ff-a58e-2891880c96b6	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7VQW8F-BOHSG: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "4b636c24-4dd9-4004-bc12-08f16215447b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:20:14.014447298Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "c6320fc1-4893-45ff-a58e-2891880c96b6", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:14.015369+00	2026-12-03 18:20:14.225168+00
a08874df-b0b9-4e75-b214-7f50752b6122	Transaction	194b2304-2dac-4ec5-8de3-cb2422ef4428	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "2f23965d-8bb0-4611-a40a-3888d9f07656", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:20:23.544601095Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "194b2304-2dac-4ec5-8de3-cb2422ef4428", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:23.546258+00	2026-12-03 18:20:23.768882+00
cd133374-ae0e-4bf0-a2a0-fcb30db1861e	Transaction	007ad1aa-7db1-4ed7-8ff5-bc0bd014835e	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7VR42F-5LED0: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "cca51e1c-d9f2-4d98-9176-9f24c9f0c9a2", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:20:24.310617358Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "007ad1aa-7db1-4ed7-8ff5-bc0bd014835e", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:24.311493+00	2026-12-03 18:20:24.782619+00
1e4ce477-d8fc-417e-9033-43ea4f64e9d5	Transaction	30e9ce53-14c0-4851-9eae-66c5102402f2	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "e6529f13-c47b-43f7-8d56-c5c4ffff8a1a", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:20:36.022721241Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "30e9ce53-14c0-4851-9eae-66c5102402f2", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:36.024243+00	2026-12-03 18:20:36.331456+00
3bbebff9-e891-4009-a17d-aa509520afca	Transaction	5f02d8d8-e2a2-4b73-bf26-d9c6f520872a	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7VRDP2-AL6XA: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "2ae1d98c-50a1-4598-8e35-f4369be845b0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:20:36.735427927Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "5f02d8d8-e2a2-4b73-bf26-d9c6f520872a", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:36.736896+00	2026-12-03 18:20:36.840286+00
034d56a9-1313-428d-8143-0fabd3606ed1	Transaction	1e4e734f-37a1-4a6f-928e-97d3ffe29eec	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "4beb07f4-5a24-4ebb-871a-5ddbb80ae7e0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:20:39.388984274Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "1e4e734f-37a1-4a6f-928e-97d3ffe29eec", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:39.390084+00	2026-12-03 18:20:39.861573+00
fb96e8b9-4f8f-4c72-b057-b9c9815f8abc	Transaction	0fed6546-61f9-4df3-bac2-3572281ae03c	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-9AE03316A8 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "26749e0c-aa56-4c5f-9263-fc31ed645c6c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:20:39.647746960Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "0fed6546-61f9-4df3-bac2-3572281ae03c", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:20:39.648982+00	2026-12-03 18:20:39.870504+00
f013e7c8-e793-4824-9605-753b3bb17281	Transaction	5e35cf70-9251-4f73-b089-93af665475a6	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "7399d680-f8a4-4921-aec7-e118bf831a35", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:31:06.774334223Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "5e35cf70-9251-4f73-b089-93af665475a6", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:31:06.804534+00	2026-12-03 18:31:07.326523+00
5d8fb068-ade0-450b-a0e2-e41cdc076d4b	Transaction	9d9e156f-0e7f-436a-b58c-b138204a4c77	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7W4VMF-3ZU80: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "e84b3212-c6e4-49a7-8e71-9e95a2155037", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:31:08.530177621Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "9d9e156f-0e7f-436a-b58c-b138204a4c77", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-03 18:31:08.532157+00	2026-12-03 18:31:08.856176+00
c57d4c90-0b2d-4b70-9654-a726419eff8a	Transaction	cefcbd4e-d295-4e51-90ce-04a8a12fdb35	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "aa5bc536-f06d-4687-8270-eb47192e6055", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-03T18:31:08.737622392Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "cefcbd4e-d295-4e51-90ce-04a8a12fdb35", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:31:08.739417+00	2026-12-03 18:31:08.875442+00
9d8fef1b-9fba-43e1-bead-7012509e8794	Transaction	4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX7W4XVA-KITE5: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "134162ce-06e0-442f-9c2b-2d167450dcb5", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:31:09.688900570Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-03 18:31:09.690545+00	2026-12-03 18:31:09.904607+00
85fe36c7-5f8b-4384-b170-f1e21031e2c4	Transaction	b1ffe884-5138-4578-afdc-dd7b74ead7de	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "4844f0ea-890f-4214-a59c-7af89827dcf5", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:31:12.463838138Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "b1ffe884-5138-4578-afdc-dd7b74ead7de", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-03 18:31:12.465419+00	2026-12-03 18:31:12.933928+00
665bb6ac-86f8-4592-8a16-eae4c18bff94	Transaction	56d06ffe-fb8b-44e3-8134-879ac5fb4e31	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-E44FA1D4F2 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "8ee1e50d-5325-4fd9-b077-ff834c1f1204", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-03T18:31:12.759665121Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "56d06ffe-fb8b-44e3-8134-879ac5fb4e31", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-03 18:31:12.761302+00	2026-12-03 18:31:12.946191+00
5cf5804d-32a5-4fa1-846a-5b25b0286e0e	Transaction	70f889a8-d570-44e3-9e7f-5c6eb4433f32	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "3d024b8e-c869-4b86-a566-0875e563096f", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T04:36:21.996705039Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "70f889a8-d570-44e3-9e7f-5c6eb4433f32", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:36:22.028876+00	2026-12-04 04:36:22.424721+00
5ef33007-0181-49c7-9f67-d9a3a4c95f3f	Transaction	36cdd826-57c4-46d5-aaf0-199fa0f207d1	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8HR6FP-E2486: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "b8f243ff-12a7-4817-af46-6794e9393db7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:36:26.038882198Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "36cdd826-57c4-46d5-aaf0-199fa0f207d1", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:36:26.043965+00	2026-12-04 04:36:26.509847+00
c4b8b68e-e698-460a-98e1-f5040dfc1c90	Transaction	b1edcc55-3b00-4e81-8851-ae774ee72e4f	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "9fa859b6-af8d-44d0-81af-d94c2a79f9ce", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T04:36:26.318108020Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "b1edcc55-3b00-4e81-8851-ae774ee72e4f", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:36:26.31965+00	2026-12-04 04:36:26.521179+00
82116eb1-7b33-4525-93a9-110fdc2ec2a5	Transaction	a5af796d-8d26-41cd-a411-c0ff763f4fea	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8HRCNO-C5FLA: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "189bb709-3313-4fdb-b815-b2cf6ce1eed5", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:36:27.921214504Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "a5af796d-8d26-41cd-a411-c0ff763f4fea", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:36:27.926049+00	2026-12-04 04:36:28.054499+00
d65667cc-4295-448f-8a10-eedbd8a6a996	Transaction	834da544-6cf3-4179-8258-b1902e31e874	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "e570213a-8b06-4f43-88f8-b25c8c7ea9f7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:36:33.541474877Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "834da544-6cf3-4179-8258-b1902e31e874", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:36:33.543508+00	2026-12-04 04:36:33.640519+00
5165cbe6-3d73-4262-b53f-2c4c76dfc60d	Transaction	38408074-fe23-47af-b6c2-39d74a0e1a7e	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "6a7c1181-79e9-478a-b0f6-fdfe8ab8e032", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:18.193715433Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "38408074-fe23-47af-b6c2-39d74a0e1a7e", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:18.195494+00	2026-12-04 05:22:18.280013+00
e5307f1a-a08e-477d-8553-863e8f9a1235	Transaction	a3ce3644-bc18-452d-a90d-a23dc9ef359b	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-8F811E71DB do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "7721fc62-3fd6-4688-8321-8f9a0048666c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:36:33.994637825Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "a3ce3644-bc18-452d-a90d-a23dc9ef359b", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:36:33.995861+00	2026-12-04 04:36:34.157842+00
7e85b59b-e866-4c3f-9d9b-98023545656f	Transaction	ea78fe7a-901c-42e5-9c90-91110b8f3d7a	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "b06cc7ec-abab-4205-982b-75dc6a380765", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T04:50:33.821825651Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "ea78fe7a-901c-42e5-9c90-91110b8f3d7a", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:50:33.824201+00	2026-12-04 04:50:34.058916+00
02325a82-85bf-42db-9881-4c89388753fe	Transaction	6102a13d-dc6b-4387-bbdf-341228a3bf39	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8I9IJ3-5M5ZE: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "50de6d53-7c4f-4233-a239-eb8419b6433f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:50:37.782412171Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "6102a13d-dc6b-4387-bbdf-341228a3bf39", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:50:37.784067+00	2026-12-04 04:50:38.133034+00
b030f793-6563-43c3-9ff8-e9a4d9f728f0	Transaction	7b4637a1-d9f2-4f69-b25e-10218ae1cc71	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "e399f759-6a6a-4bd2-8c89-043cc0b7fea9", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T04:50:38.035171219Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "7b4637a1-d9f2-4f69-b25e-10218ae1cc71", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:50:38.036647+00	2026-12-04 04:50:38.142941+00
812083af-c80b-4935-b3da-84797e0ebefc	Transaction	2df1ba01-1bec-4689-91a6-428b469a4d5a	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8I9LUS-9SVT4: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "7fab1576-25bb-4893-bf0e-ebf3d572a6b4", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:50:39.728344595Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "2df1ba01-1bec-4689-91a6-428b469a4d5a", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:50:39.729995+00	2026-12-04 04:50:40.170321+00
ffd0eee4-6c73-4517-ba00-241832e66cc5	Transaction	20f04279-60ab-4a08-8099-9287ab728800	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "e3d40fb8-3e0f-4fbe-ac7d-71a3ccb71ed1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:50:46.944144406Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "20f04279-60ab-4a08-8099-9287ab728800", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:50:46.948681+00	2026-12-04 04:50:47.23138+00
6af1bbd2-3628-4a9e-b288-6f4b825d2112	Transaction	2f63b873-76d0-4125-b5a6-01945c5c7bea	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-A39B97DCA6 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "1cae35b0-12c3-4962-bff2-f6381673dcae", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:50:47.606122935Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "2f63b873-76d0-4125-b5a6-01945c5c7bea", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:50:47.608087+00	2026-12-04 04:50:47.745419+00
ed554da9-e8a4-4c9b-a9cf-cbc7b08ca167	Transaction	5ed2d7d2-511b-4eec-af87-eb31c107dfad	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "290611f4-581a-45d4-8b07-584596e2417a", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T04:51:15.475284226Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "5ed2d7d2-511b-4eec-af87-eb31c107dfad", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:51:15.47699+00	2026-12-04 04:51:15.862776+00
908f3e08-ebc1-4015-b5c2-5776bd29be04	Transaction	aef702a0-9c16-472b-9c0c-254e989e7045	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8IAERP-2R5VC: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "a7995e0f-9a50-4a84-9e99-d0380000b3b0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:51:20.681439050Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "aef702a0-9c16-472b-9c0c-254e989e7045", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:51:20.683676+00	2026-12-04 04:51:20.910421+00
c6853491-8c5e-439f-aa7e-ccaf1d89be20	Transaction	119038cf-7f71-416f-92a4-9c65d51d61cb	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "59a48f57-e96f-422f-899e-13d5f2d1deed", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T04:51:21.008927770Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "119038cf-7f71-416f-92a4-9c65d51d61cb", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:51:21.011544+00	2026-12-04 04:51:21.426693+00
e4b1a37c-96ad-442a-81fa-be1646428d7b	Transaction	328bca36-a098-4330-a65a-9568b75869b6	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8IAIZ4-4DQ3V: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "042f1b04-8b9f-4464-b136-6a81baf09914", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:51:24.803900165Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "328bca36-a098-4330-a65a-9568b75869b6", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:51:24.809379+00	2026-12-04 04:51:24.968502+00
8d2c0638-63b0-4e0f-a1b5-e43066df8326	Transaction	c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "fdc85b1a-f499-4f0b-92a5-c4f032e46273", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:51:31.937386759Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "c1a67e0a-9ab8-4d20-ba98-5f17e92902a3", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:51:31.939583+00	2026-12-04 04:51:32.525218+00
60c7fac1-51b8-4398-b3e4-20f55b18532f	Transaction	03f2422b-19bf-4465-be46-bb0cc451343b	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-B426BBD45F do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "57ba4cd8-3bc0-465c-ae38-64313d012d29", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:51:35.020280103Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "03f2422b-19bf-4465-be46-bb0cc451343b", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 04:51:35.021581+00	2026-12-04 04:51:35.114185+00
11c44906-d96b-4fbd-b933-b1d4d23f2894	Transaction	123fdf09-df98-4a07-8e4c-379dee417e1a	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796360295900 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "0b422de6-8e7e-4d0f-91ca-f73ee13eeb9d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:58:15.995630044Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "123fdf09-df98-4a07-8e4c-379dee417e1a", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 04:58:15.996922+00	2026-12-04 04:58:16.467269+00
cbc7ab74-0655-474c-be0b-e94d551afac7	Transaction	4ca8a694-1b84-4b99-ac70-e2bab8953103	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796360295900", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "435e33f3-bf62-4511-afb7-227a21930ee9", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:58:16.340180090Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "4ca8a694-1b84-4b99-ac70-e2bab8953103", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 04:58:16.341431+00	2026-12-04 04:58:16.479342+00
5aeb86f4-0075-4e2b-b48e-5d554397f26b	Transaction	3b20c3f0-fe5f-4865-9246-9d25d67a3879	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796360295900", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "7c6ffdac-f984-492b-9d6b-18e2443d03cf", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T04:58:16.670379437Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "3b20c3f0-fe5f-4865-9246-9d25d67a3879", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 04:58:16.671509+00	2026-12-04 04:58:16.99532+00
26af8f42-76d8-4be9-86d7-27a38b159608	Transaction	3b2ea04f-2475-47d4-89c7-aecd1de36900	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "d8e1cdd2-af59-4cd8-ab76-30cebeb6f89c", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:00:50.832725651Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "3b2ea04f-2475-47d4-89c7-aecd1de36900", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:00:50.835198+00	2026-12-04 05:00:50.931631+00
814615d3-19ff-48d4-a59e-e4daee11b341	Transaction	a68d508b-a8f9-4e70-8479-babcfe6a8266	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8IMQPI-0HNCF: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "788997db-b146-4b4c-a758-2e5602c2b0e4", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:52.894879423Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "a68d508b-a8f9-4e70-8479-babcfe6a8266", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:00:52.896591+00	2026-12-04 05:00:52.95065+00
7572aaa0-821f-48ac-b03f-e851ecb7837c	Transaction	f79fae93-2285-48ab-be40-52caaefb7266	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "42c1541a-9b39-4dee-a6a9-30ef2d313262", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:00:53.080184598Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "f79fae93-2285-48ab-be40-52caaefb7266", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:00:53.081375+00	2026-12-04 05:00:53.466012+00
fc05c1f3-fde1-4f39-8119-89a84c3d6292	Transaction	8548e072-e63d-4003-b9b6-8e6bce9359c2	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-E95056904F do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "71caa77d-e046-45ff-a530-88b833cf1e61", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:18.554531245Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "8548e072-e63d-4003-b9b6-8e6bce9359c2", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:22:18.555903+00	2026-12-04 05:22:18.802371+00
db9f3cfd-724d-4717-837f-1b49d0f37664	Transaction	1e94c36e-c898-4e06-8c66-4f1b50d5c122	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8IMSGN-OORK1: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "7c37996a-8aeb-4918-95f6-577a4e37198c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:54.060290443Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "1e94c36e-c898-4e06-8c66-4f1b50d5c122", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:00:54.061549+00	2026-12-04 05:00:54.47696+00
5dd41286-963b-4e09-b1e3-e278548b82dc	Transaction	747894f3-e312-455f-b158-c6b0b5b8ee15	TransactionCompletedEvent	{"note": "Mua ST70K cho 0912345678", "type": "VAS_TELCO", "amount": 70000, "status": "SUCCESS", "eventId": "b2014f85-b0ec-4353-b73e-21a5c2161311", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:18.726390093Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "747894f3-e312-455f-b158-c6b0b5b8ee15", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49930000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:18.727675+00	2026-12-04 05:22:18.820699+00
6e9ffb0b-94da-40ea-9947-d907e5c55158	Transaction	3049d81f-a538-424d-9db8-fe9c2dfeb7ce	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "d9e7f4fa-9fa5-4823-83bc-bf721d258afd", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:57.434191126Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "3049d81f-a538-424d-9db8-fe9c2dfeb7ce", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:00:57.4353+00	2026-12-04 05:00:57.498911+00
fd443ed1-acae-4566-a82b-a77c5f96107f	Transaction	671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-BB1FA092C7 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "067e3e14-c29f-4ad1-8600-eb3a3cf08c6e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:57.826776020Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "671c6d68-57e9-4a8a-b3c5-0f57e6b065a9", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:00:57.828551+00	2026-12-04 05:00:58.022072+00
9d2263f5-6588-425c-9f41-a5672cdf330d	Transaction	344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	TransactionCompletedEvent	{"note": "Mua ST70K cho 0912345678", "type": "VAS_TELCO", "amount": 70000, "status": "SUCCESS", "eventId": "fdf9b3a8-9ee1-4b96-ae77-dd58d057f7f6", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:58.000516797Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "344a3e5a-cd5e-47d3-ab2a-244cf3a72dac", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49930000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:00:58.002026+00	2026-12-04 05:00:58.033419+00
1b436892-6015-4f31-86d2-c2e8b9e0124e	Transaction	9e1ce6e1-9761-47b4-bec3-d6af16641304	TransactionCompletedEvent	{"note": "Mua TOPUP-50K cho 0912345678", "type": "VAS_TELCO", "amount": 50000, "status": "SUCCESS", "eventId": "2dac2f38-5b88-4b5f-b73d-876191ad6aef", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:18.913350926Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "9e1ce6e1-9761-47b4-bec3-d6af16641304", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49880000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:18.915924+00	2026-12-04 05:22:19.335837+00
26796442-09bc-4e6f-acc4-cec1c2e8d129	Transaction	e9bc8c63-b24f-4463-a2b8-aff030335e7a	TransactionCompletedEvent	{"note": "Mua the game GARENA-100K", "type": "VAS_GAMECARD", "amount": 100000, "status": "SUCCESS", "eventId": "75a7c28b-b3be-438b-b44b-64fc2073a80d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:22:19.033058953Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "e9bc8c63-b24f-4463-a2b8-aff030335e7a", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:22:19.034295+00	2026-12-04 05:22:19.346559+00
20dcd3c6-3583-46f2-b3b3-ec5932944820	Transaction	cae81c18-7daa-4ca9-93f9-be8138f79967	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796362255852 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "8b1d6911-99e3-465c-94c3-bdba508e20e2", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:30:56.627433064Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "cae81c18-7daa-4ca9-93f9-be8138f79967", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:30:56.629914+00	2026-12-04 05:30:57.217499+00
812b3857-5d10-4935-9908-fb361b05ff58	Transaction	ad770a83-610d-4078-8af5-12be98c791b9	TransactionCompletedEvent	{"note": "Mua TOPUP-50K cho 0912345678", "type": "VAS_TELCO", "amount": 50000, "status": "SUCCESS", "eventId": "534110cc-ad84-4924-b8d8-155b459116eb", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:58.192920353Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "ad770a83-610d-4078-8af5-12be98c791b9", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49880000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:00:58.195398+00	2026-12-04 05:00:58.554448+00
7f8e1f6e-007b-4a8f-a5d0-d19e71176a09	Transaction	01ec14bb-c19d-491c-86cd-5165dffa3df8	TransactionCompletedEvent	{"note": "Mua the game GARENA-100K", "type": "VAS_GAMECARD", "amount": 100000, "status": "SUCCESS", "eventId": "e0bf3f97-a1d4-418d-8ae5-402abb041e4a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:00:58.471146078Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "01ec14bb-c19d-491c-86cd-5165dffa3df8", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:00:58.473147+00	2026-12-04 05:00:58.56864+00
74e89f84-d566-4db5-84f5-7a6434fa7f0d	Transaction	add4e903-e1b4-4257-8651-4604b72f1499	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796360509077 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "a4990190-f4b0-48ba-8ec3-57c84a1fa603", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:49.129805468Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "add4e903-e1b4-4257-8651-4604b72f1499", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:49.13369+00	2026-12-04 05:01:49.282532+00
309f442c-3e99-4029-b58c-59901a6dd6a0	Transaction	c264949b-2242-4689-9f9b-43ff331acb53	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796360509077", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "8dfd89c2-789b-436d-bbe5-ddea5dd6c445", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:49.540063020Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "c264949b-2242-4689-9f9b-43ff331acb53", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 05:01:49.541535+00	2026-12-04 05:01:49.794287+00
79d09137-65d2-4592-b89c-02db23a9b2b1	Transaction	a5dcf5e8-e2ed-4130-9a36-720aff34818d	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796360509077", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "5bbcee76-7678-466f-bce7-1a59700afeb1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:49.860651981Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "a5dcf5e8-e2ed-4130-9a36-720aff34818d", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 05:01:49.862939+00	2026-12-04 05:01:50.307209+00
ddfdad7f-7a79-4729-91c0-7b816c0b8df5	Transaction	b00bd721-ca33-4bca-b127-69f7a7f0efa7	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "b62ee74d-d7a1-4a55-a58d-bba05b72061d", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:01:51.574616553Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "b00bd721-ca33-4bca-b127-69f7a7f0efa7", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:51.575873+00	2026-12-04 05:01:51.820498+00
2db28762-d1d3-4c36-a25a-57c5f9665e2a	Transaction	76359619-a986-471e-86bf-69e3b51c9f79	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8IO1LG-EJUSA: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "bf00fd43-9506-44d2-86e6-c98b5eee60e9", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:53.650081297Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "76359619-a986-471e-86bf-69e3b51c9f79", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:01:53.6512+00	2026-12-04 05:01:53.839348+00
b47b0782-f08e-4a09-a2a1-f25bcf72758e	Transaction	0cda8077-1fb3-458e-8a02-87f265dc0c1f	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "6a519fb1-8b9c-4022-a6e6-ba50bd7958d7", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:01:53.811344248Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "0cda8077-1fb3-458e-8a02-87f265dc0c1f", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:53.81263+00	2026-12-04 05:01:53.848433+00
6c7afc93-780b-4d0a-aec0-6f09894095af	Transaction	82c9a97e-711a-41ea-bb01-106985d71836	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8IO3BX-58WD5: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "003a29fd-6dee-4c32-b268-acc93619fa4d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:54.691048689Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "82c9a97e-711a-41ea-bb01-106985d71836", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:01:54.6922+00	2026-12-04 05:01:54.860432+00
3574a3bf-3271-4b19-abae-701a14ed4402	Transaction	ca4f52df-64e9-4a9a-a77d-501538ba975d	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796362255852", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "b13c796b-77af-489b-aec3-88bc4b03a582", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:30:58.369178734Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "ca4f52df-64e9-4a9a-a77d-501538ba975d", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 05:30:58.375805+00	2026-12-04 05:30:58.860645+00
094f07b8-e319-4059-9e44-8f67e6ca1df7	Transaction	2d7654b8-c255-4e1d-8592-6fcd3ced4dca	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "30693c1a-a030-499f-8ff1-78c6ed1027a7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:57.519098775Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "2d7654b8-c255-4e1d-8592-6fcd3ced4dca", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:57.520031+00	2026-12-04 05:01:57.877756+00
be764198-cd67-4cae-b51f-a47caa412d5e	Transaction	95f8cf4c-540a-485d-b55f-8416022fb474	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-05A6B2BD01 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "95738540-3a98-470b-88b7-b7da952e1f1a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:57.863542547Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "95f8cf4c-540a-485d-b55f-8416022fb474", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:01:57.864961+00	2026-12-04 05:01:57.886456+00
0a772699-dbaa-4241-b89a-0b28354e4950	Transaction	e4f21875-6aed-4377-bea4-5bf7f542e0f6	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796362255852", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "e11f36ea-f4fe-4021-999c-908e209122d9", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:30:59.325508571Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "e4f21875-6aed-4377-bea4-5bf7f542e0f6", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 05:30:59.32963+00	2026-12-04 05:30:59.481064+00
ee32907a-de4e-4d68-8c25-04991b7ee9e2	Transaction	f8e39125-44ff-4d39-90d8-4f724ced4a87	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "c5e88173-208d-454a-9310-89393742aae2", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:31:05.391841738Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "f8e39125-44ff-4d39-90d8-4f724ced4a87", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:31:05.393692+00	2026-12-04 05:31:05.563395+00
849d04a6-3018-4d4c-93b9-60f3fa53f8c7	Transaction	25e9f842-6a95-477f-a881-ba9aef00e2da	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JPMOP-IAMSM: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "feead011-2c9f-42c0-8a08-f02bf0cca506", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:31:47.450050150Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "25e9f842-6a95-477f-a881-ba9aef00e2da", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:31:47.451266+00	2026-12-04 05:31:47.756336+00
47605fd0-89fd-4b70-b69d-5d9271829191	Transaction	bd69a54a-4ebd-4acf-b313-e6d86313b0f4	TransactionCompletedEvent	{"note": "Mua ST70K cho 0912345678", "type": "VAS_TELCO", "amount": 70000, "status": "SUCCESS", "eventId": "65d97681-eb6e-4c93-92d7-161e43012e90", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:58.045065278Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "bd69a54a-4ebd-4acf-b313-e6d86313b0f4", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49930000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:58.046493+00	2026-12-04 05:01:58.395403+00
71f6a787-5282-47ae-974a-d2a163e4e489	Transaction	198ab8fa-8291-4251-9581-c038b6ba06f7	TransactionCompletedEvent	{"note": "Mua TOPUP-50K cho 0912345678", "type": "VAS_TELCO", "amount": 50000, "status": "SUCCESS", "eventId": "85776b4a-1a1b-4077-84d8-8e61ec523431", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:58.168842140Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "198ab8fa-8291-4251-9581-c038b6ba06f7", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49880000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:58.170037+00	2026-12-04 05:01:58.405663+00
8173ba1f-7885-4e4c-9b58-1ea8739f627a	Transaction	ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	TransactionCompletedEvent	{"note": "Mua the game GARENA-100K", "type": "VAS_GAMECARD", "amount": 100000, "status": "SUCCESS", "eventId": "54ee7271-1848-42ac-9e04-1a77edc7613d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:01:58.288280085Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "ca522c7e-57fb-4d2d-ae87-de9fa2d95d48", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:01:58.290189+00	2026-12-04 05:01:58.414101+00
c460241d-96f5-40db-9626-fd0458c6ec0e	Transaction	c01d7925-c1a0-43b0-baea-93be062d6c88	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "074abe60-2eaa-4d5b-a062-c041a98d8e4b", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:31:50.196864867Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "c01d7925-c1a0-43b0-baea-93be062d6c88", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:31:50.197848+00	2026-12-04 05:31:50.349088+00
2cc3fa68-bb7e-41cd-ad6f-59a431baaba9	Transaction	da68c54b-a9d2-4943-97be-40730c3895a3	TransactionCompletedEvent	{"note": "Mua TOPUP-50K cho 0912345678", "type": "VAS_TELCO", "amount": 50000, "status": "SUCCESS", "eventId": "e4722ec7-2767-415e-8c53-ee6e8e5bd1a8", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:18.958119079Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "da68c54b-a9d2-4943-97be-40730c3895a3", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49880000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:32:18.960052+00	2026-12-04 05:32:19.339681+00
98a665f0-9ccb-4039-85ef-c35ee44a18b3	Transaction	63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	TransactionCompletedEvent	{"note": "Mua the game GARENA-100K", "type": "VAS_GAMECARD", "amount": 100000, "status": "SUCCESS", "eventId": "629b9e6b-789c-4b75-9216-f03100ee0589", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:20.791947694Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "63fc98e8-4877-4e4f-8c80-77ed8a5cc39a", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:32:20.793461+00	2026-12-04 05:32:21.005032+00
d10681d2-e385-4278-8dd0-897d9d0a8258	Transaction	bd6fe262-f6c9-412d-878e-902815944bb9	TransactionInitiatedEvent	{"note": null, "type": "TRANSFER", "amount": 150000, "status": "INITIATED", "eventId": "a902336a-cb1f-4da5-976e-89e8a4988bce", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:32:59.791613028Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": "e5555555-5555-5555-5555-555555555555", "transactionId": "bd6fe262-f6c9-412d-878e-902815944bb9", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": "55555555-5555-5555-5555-555555555555", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:32:59.795318+00	2026-12-04 05:33:00.079775+00
db26003b-9146-47ec-b442-6a835c41122d	Transaction	bd6fe262-f6c9-412d-878e-902815944bb9	TransactionCompletedEvent	{"note": null, "type": "TRANSFER", "amount": 150000, "status": "SUCCESS", "eventId": "4cfe88a6-98cf-41a7-99fc-f3eca34dd476", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:33:00.127782475Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": "e5555555-5555-5555-5555-555555555555", "transactionId": "bd6fe262-f6c9-412d-878e-902815944bb9", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": "55555555-5555-5555-5555-555555555555", "sourceBalanceAfter": 49850000, "targetBalanceAfter": 1150000}	PUBLISHED	0	2026-12-04 05:33:00.129242+00	2026-12-04 05:33:00.637512+00
d171f60f-a9d8-47c3-a23c-ac80ad09ef5c	Transaction	0b82359a-4be0-45cf-9a2e-a14f75173f99	TransactionInitiatedEvent	{"note": null, "type": "TRANSFER", "amount": 150000, "status": "INITIATED", "eventId": "fa19d4dc-79d3-4be1-b5dd-03c2c3e4e9dd", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:33:18.811735756Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": "e5555555-5555-5555-5555-555555555555", "transactionId": "0b82359a-4be0-45cf-9a2e-a14f75173f99", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": "55555555-5555-5555-5555-555555555555", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:33:18.81352+00	2026-12-04 05:33:18.850359+00
eca7de5e-50b0-4763-81ad-3158bad6cea1	Transaction	0b82359a-4be0-45cf-9a2e-a14f75173f99	TransactionCompletedEvent	{"note": null, "type": "TRANSFER", "amount": 150000, "status": "SUCCESS", "eventId": "73b74f4c-ff25-4e2a-b924-0754f8f55ce7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:33:18.866398241Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": "e5555555-5555-5555-5555-555555555555", "transactionId": "0b82359a-4be0-45cf-9a2e-a14f75173f99", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": "55555555-5555-5555-5555-555555555555", "sourceBalanceAfter": 49850000, "targetBalanceAfter": 1150000}	PUBLISHED	0	2026-12-04 05:33:18.868517+00	2026-12-04 05:33:19.363954+00
cbf4a974-f1af-4a51-ad11-9f7a111c843a	Transaction	45adc9c1-7c2c-4395-a8ad-774cb6875169	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796362446109 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "507965c6-7ae8-4dd4-8c4b-993012a35a21", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:06.696243593Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "45adc9c1-7c2c-4395-a8ad-774cb6875169", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:34:06.698097+00	2026-12-04 05:34:07.054515+00
50bf752b-6ca9-4d8e-a35a-33f01d13c163	Transaction	7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796362446109", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "d63220e6-fa34-4d2e-a105-0905d2495d27", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:07.695323751Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "7af2cd4b-1408-4654-ba4d-ebb9e1bbd242", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 05:34:07.697066+00	2026-12-04 05:34:07.768748+00
91ed5455-14c9-4099-b210-195ff0310302	Transaction	b1f66ac8-fede-4bb9-8803-998d463660be	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796362446109", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "b1b6c097-1b87-4938-b61e-367f2ba14fe7", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:08.199689281Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "b1f66ac8-fede-4bb9-8803-998d463660be", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 05:34:08.200977+00	2026-12-04 05:34:08.282796+00
df9c58f1-892c-486c-a380-296df2bce8ce	Transaction	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	TransactionInitiatedEvent	{"note": null, "type": "TRANSFER", "amount": 150000, "status": "INITIATED", "eventId": "02ac1426-96bf-4ff3-9b6e-41ca3b151170", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:17.892849952Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": "e5555555-5555-5555-5555-555555555555", "transactionId": "882bb0a1-53ba-4f90-a1f1-b33d8590f2ee", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": "55555555-5555-5555-5555-555555555555", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:34:17.894264+00	2026-12-04 05:34:18.419569+00
3d7b2b08-fba6-4709-9aa1-44b5ae68d639	Transaction	882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	TransactionCompletedEvent	{"note": null, "type": "TRANSFER", "amount": 150000, "status": "SUCCESS", "eventId": "b5348efa-faf4-4c99-ae75-4bd11bf51127", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:18.051871166Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": "e5555555-5555-5555-5555-555555555555", "transactionId": "882bb0a1-53ba-4f90-a1f1-b33d8590f2ee", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": "55555555-5555-5555-5555-555555555555", "sourceBalanceAfter": 49850000, "targetBalanceAfter": 1150000}	PUBLISHED	0	2026-12-04 05:34:18.052321+00	2026-12-04 05:34:18.467786+00
99f9d988-e568-4a00-a121-987ffde23b69	Transaction	62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "10d1c3ca-72ae-4abb-9ffd-b10df191ea1f", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:34:48.516773317Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:34:48.517658+00	2026-12-04 05:34:48.591423+00
028c7e57-c2b1-4c2d-9db4-8d88676293f8	Transaction	9e26c949-a8c0-4a35-a073-d497bb0cc412	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JUF1A-WCMXS: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "38e4c865-8141-47d6-bbe1-8e2f6d1e1220", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:50.777550100Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "9e26c949-a8c0-4a35-a073-d497bb0cc412", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:34:50.779965+00	2026-12-04 05:34:51.112578+00
5ab24e97-4a31-4576-8aa9-f581634cd4e5	Transaction	3d198caf-9e9a-4d73-90d9-ee20ffb293bc	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "439a324a-1e82-4dc1-94c6-04cc087199f6", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T05:34:51.284415877Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "3d198caf-9e9a-4d73-90d9-ee20ffb293bc", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:34:51.286738+00	2026-12-04 05:34:51.631303+00
b91d4f49-87aa-4587-b030-a0dcb8f0a168	Transaction	8ae7f0cb-c70e-4274-946e-c4db6b002076	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8JUH2R-GBGTN: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "baa9bcfe-22db-410c-95e5-38a7af3c40f6", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:34:53.582785320Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "8ae7f0cb-c70e-4274-946e-c4db6b002076", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:34:53.584392+00	2026-12-04 05:34:53.679149+00
dd15c415-ca47-47a6-a853-bacfee5f7781	Transaction	797bc92f-8c6c-4de6-9df2-f812ecea907f	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "d656bdf6-409c-46bc-8336-bf35178259c1", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:35:00.744280957Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "797bc92f-8c6c-4de6-9df2-f812ecea907f", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:35:00.745584+00	2026-12-04 05:35:00.761165+00
61b9f4b6-a37e-4feb-9e4c-f7ecfc170294	Transaction	4695407a-4330-41f9-8606-4442fc7563b7	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-DC4D233311 do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "15664b60-cb77-4359-b9fc-7769a0cec20c", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:35:01.274023893Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "4695407a-4330-41f9-8606-4442fc7563b7", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 05:35:01.275186+00	2026-12-04 05:35:01.777214+00
e04b28a4-a1c6-4918-ab83-0bd3f291ed40	Transaction	8b0b8de9-8583-4aac-983d-aa70e747aa32	TransactionCompletedEvent	{"note": "Mua ST70K cho 0912345678", "type": "VAS_TELCO", "amount": 70000, "status": "SUCCESS", "eventId": "c9277a43-5422-473c-aa70-f374d0292cbf", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:35:01.472271658Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "8b0b8de9-8583-4aac-983d-aa70e747aa32", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49930000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:35:01.473175+00	2026-12-04 05:35:01.795805+00
d723aec3-4560-4a15-9d63-fddeffead25a	Transaction	8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	TransactionCompletedEvent	{"note": "Mua TOPUP-50K cho 0912345678", "type": "VAS_TELCO", "amount": 50000, "status": "SUCCESS", "eventId": "17119254-6308-4e76-8336-06ee65d1e81d", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:35:01.612128074Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "8b48fd5d-96ac-4eee-b1f6-f6f016c1c757", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49880000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:35:01.613317+00	2026-12-04 05:35:01.806064+00
98dbb092-2fbb-44e6-b197-f83ea75a9816	Transaction	9e96c974-2dc0-4c25-9c8c-1116ecd479aa	TransactionCompletedEvent	{"note": "Mua the game GARENA-100K", "type": "VAS_GAMECARD", "amount": 100000, "status": "SUCCESS", "eventId": "231b61b1-6f7e-488e-a1c0-76f9ab340a4b", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:35:01.774724596Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "9e96c974-2dc0-4c25-9c8c-1116ecd479aa", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:35:01.776274+00	2026-12-04 05:35:02.318915+00
187412d7-7253-4ef4-9d97-d0df0a6fe086	Transaction	c1965bab-dc3b-4b52-b359-3cae82b25fb9	TransactionInitiatedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "INITIATED", "eventId": "5d986bca-abd2-4dc8-b5e5-c48bd3c23a35", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:38:12.831918074Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "targetUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "transactionId": "c1965bab-dc3b-4b52-b359-3cae82b25fb9", "sourceWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "targetWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "sourceBalanceAfter": null, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 05:38:12.83503+00	2026-12-04 05:38:12.997572+00
1fa61fda-baa9-4457-bd93-c7c91809c5b9	Transaction	c1965bab-dc3b-4b52-b359-3cae82b25fb9	TransactionCompletedEvent	{"note": "Chuyen tien", "type": "TRANSFER", "amount": 2000000, "status": "SUCCESS", "eventId": "d32ce05b-9e8e-4a82-be20-8db9ec025538", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T05:38:12.860661553Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "a918bf01-fd79-49f0-b8fc-3b0967e12112", "targetUserId": "48e206f3-9b4a-492b-9afe-b089b27ee83c", "transactionId": "c1965bab-dc3b-4b52-b359-3cae82b25fb9", "sourceWalletId": "36e8a5fd-09b2-4398-b27f-cc6448b6036f", "targetWalletId": "a9d85907-f1a4-4935-ae6a-4edd6298d2de", "sourceBalanceAfter": 42000000, "targetBalanceAfter": 188499995}	PUBLISHED	0	2026-12-04 05:38:12.861625+00	2026-12-04 05:38:13.006272+00
2c0c30c9-b629-4d19-bfe8-d2058d80a4b4	Transaction	34afd391-fb9c-4cb7-8153-a92b91c406c4	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "d882c0e2-d233-4011-86ac-d443d5adf046", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T06:15:26.557087129Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "34afd391-fb9c-4cb7-8153-a92b91c406c4", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 37335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:15:26.590546+00	2026-12-04 06:15:27.552048+00
e0039a95-53cb-4ece-88e6-2c91fc0750dd	Transaction	5814da1e-9adb-436d-a51c-389f41cbfc38	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796364924423 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "a3c1249c-93f6-4a7b-b51d-a8c5d2dfccad", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:15:26.567586898Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "5814da1e-9adb-436d-a51c-389f41cbfc38", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:15:26.590546+00	2026-12-04 06:15:27.590816+00
d0000000-0000-0000-0000-000000000001	TRANSACTION	c0000000-0000-0000-0000-000000000001	TransactionCompletedEvent	{"note": "Real E2E Transfer 500,000 VND from Alice to Bob", "type": "TRANSFER", "amount": 500000, "status": "COMPLETED", "currency": "VND", "senderId": "a11ce000-0000-0000-0000-000000000001", "occurredAt": "2026-10-18T06:35:00Z", "receiverId": "b0b00000-0000-0000-0000-000000000002", "sourceUserId": "a11ce000-0000-0000-0000-000000000001", "targetUserId": "b0b00000-0000-0000-0000-000000000002", "transactionId": "c0000000-0000-0000-0000-000000000001", "sourceWalletId": "11111111-1111-1111-1111-111111111111", "targetWalletId": "22222222-2222-2222-2222-222222222222", "transactionCode": "TX_E2E_REAL_500K_001"}	PUBLISHED	0	2026-12-04 06:15:58.213032+00	2026-12-04 06:15:58.213032+00
40c24486-87ef-4195-ac02-3888b2a80ce7	Transaction	ace29003-b06c-44ed-aef8-a9e9b1fae741	TransactionCompletedEvent	{"note": "Giải ngân khoản vay LN-1796364975623-517", "type": "LOAN_DISBURSEMENT", "amount": 15000000, "status": "SUCCESS", "eventId": "2647abe6-912c-4532-8c19-1d108e53481f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:16.641120106Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "c3333333-3333-3333-3333-333333333333", "transactionId": "ace29003-b06c-44ed-aef8-a9e9b1fae741", "sourceWalletId": null, "targetWalletId": "33333333-3333-3333-3333-333333333333", "sourceBalanceAfter": null, "targetBalanceAfter": 20000000}	PUBLISHED	0	2026-12-04 06:16:16.643567+00	2026-12-04 06:16:17.105764+00
cca3b633-bd87-41d3-88ff-89c033fec444	Transaction	e5eb586e-ceb5-4727-9e87-918627b5d6f1	TransactionCompletedEvent	{"note": "Thanh toán kỳ nợ số 1 hợp đồng LN-1796364975623-517", "type": "LOAN_REPAYMENT", "amount": 2680000, "status": "SUCCESS", "eventId": "6cdb35a4-54cd-4107-9d27-03defa5cb050", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:17.147177587Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "e5eb586e-ceb5-4727-9e87-918627b5d6f1", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": 17320000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:17.14961+00	2026-12-04 06:16:17.620801+00
44a93484-44b6-4de6-9859-39d57da90aa9	Transaction	ef8f2f76-f64e-491a-a8ba-06369f192926	TransactionCompletedEvent	{"note": "Tất toán trước hạn hợp đồng vay LN-1796364975623-517 (Phí tất toán sớm 1%)", "type": "LOAN_EARLY_SETTLEMENT", "amount": 12625000, "status": "SUCCESS", "eventId": "d40fa299-cae2-4402-af4c-eda8857fe13e", "currency": "VND", "feeAmount": 125000, "occurredAt": "2026-12-04T06:16:17.529912812Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "c3333333-3333-3333-3333-333333333333", "targetUserId": null, "transactionId": "ef8f2f76-f64e-491a-a8ba-06369f192926", "sourceWalletId": "33333333-3333-3333-3333-333333333333", "targetWalletId": null, "sourceBalanceAfter": 4695000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:17.531424+00	2026-12-04 06:16:17.629833+00
d2862b2f-75da-4ad3-bd79-74a87a7ed1f4	Transaction	b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	TransactionCompletedEvent	{"note": "SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)", "type": "SWIFT_TRANSFER", "amount": 2665000, "status": "SUCCESS", "eventId": "860c4be4-76d7-4626-82ab-2ce2023e41fa", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T06:16:18.702932321Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "b6ca84da-c109-40ea-9ac1-bc6a17dd72b1", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 47335000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:18.704993+00	2026-12-04 06:16:19.153506+00
847302c6-4e0f-4de6-9ea3-4a55ebe93a27	Transaction	916843b0-c38e-4947-a078-0e86d524e474	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8LBSGG-YURYH: E2E reject auto-refund verification", "type": "SWIFT_REFUND", "amount": 2665000, "status": "SUCCESS", "eventId": "d2622579-df1b-4400-878e-c7551c8caf30", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:21.682865666Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "916843b0-c38e-4947-a078-0e86d524e474", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 06:16:21.683971+00	2026-12-04 06:16:22.17884+00
8842b7b6-a1f3-4d4f-98b9-2caaee51a6d4	Transaction	5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	TransactionCompletedEvent	{"note": "Hoàn tiền lệnh SWIFT MT103-MX8LBUWR-N3RK0: Clean up PEP E2E transfer", "type": "SWIFT_REFUND", "amount": 1392500, "status": "SUCCESS", "eventId": "3f06e98e-acc0-402f-88e7-d2840b74f9d0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:23.047551181Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "5ae75c72-cfca-40ac-a7fc-8c10d0a13c72", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 06:16:23.048633+00	2026-12-04 06:16:23.208577+00
c804cc8b-26a1-4e9d-8164-20dad2bf5976	Transaction	198aa864-49d9-4b4b-a863-b458173d9c21	TransactionCompletedEvent	{"note": "Dat ve may bay VN-1823", "type": "VAS_FLIGHT", "amount": 945000, "status": "SUCCESS", "eventId": "67c772ae-112a-4cba-83f8-580274f5ce45", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:26.495710573Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "198aa864-49d9-4b4b-a863-b458173d9c21", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49055000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:26.497182+00	2026-12-04 06:16:26.739867+00
2d923741-18a7-48b2-91c7-8c82adfd6002	Transaction	795e015a-a7c5-44da-9903-6eda32d4e330	TransactionCompletedEvent	{"note": "Mua TOPUP-50K cho 0912345678", "type": "VAS_TELCO", "amount": 50000, "status": "SUCCESS", "eventId": "0322490b-c83d-4d75-9fbe-ebf140ef8010", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:27.475956591Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "795e015a-a7c5-44da-9903-6eda32d4e330", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49880000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:27.477345+00	2026-12-04 06:16:27.789878+00
a8228f52-4144-4222-8d5a-b804e8c9024d	Transaction	46151022-b768-464f-bdd5-8a6b16202a02	TransactionCompletedEvent	{"note": "Mua the game GARENA-100K", "type": "VAS_GAMECARD", "amount": 100000, "status": "SUCCESS", "eventId": "0f56c7a1-26ef-4208-a6ea-f1df4d955a9e", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:27.669180267Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "46151022-b768-464f-bdd5-8a6b16202a02", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49780000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:27.671153+00	2026-12-04 06:16:27.805631+00
4d4d3afd-b179-4699-8185-96caa2ed1b91	Transaction	49a69183-a0a8-4c96-ab63-a29ee9d24264	TransactionCompletedEvent	{"note": "SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)", "type": "SWIFT_TRANSFER", "amount": 1392500, "status": "SUCCESS", "eventId": "e08e4e81-9fe1-43be-8387-c36919a4af23", "currency": "VND", "feeAmount": 120000, "occurredAt": "2026-12-04T06:16:21.905000639Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "49a69183-a0a8-4c96-ab63-a29ee9d24264", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 48607500, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:21.906192+00	2026-12-04 06:16:22.191286+00
b9dd937d-88bf-4970-82ca-8b8b9810ca10	Transaction	8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	TransactionCompletedEvent	{"note": "Hoàn tiền tự động đơn FLT-0478FCF46D do đối tác IMEDIA_FLIGHT thất bại", "type": "VAS_REFUND", "amount": 945000, "status": "SUCCESS", "eventId": "053db3f3-925d-4497-9428-e0a741b2ce4f", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:27.011416655Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "8d907a54-f0f3-489f-80b1-2f2aac3ab9f9", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000000}	PUBLISHED	0	2026-12-04 06:16:27.013164+00	2026-12-04 06:16:27.25622+00
6011e6cc-b0e2-46f9-9bbb-00d7d038c122	Transaction	4d7241d6-52ad-4c46-b6b1-facae89f8ad7	TransactionCompletedEvent	{"note": "Mua ST70K cho 0912345678", "type": "VAS_TELCO", "amount": 70000, "status": "SUCCESS", "eventId": "56808f78-1a7b-4fd7-a605-40d1347f85b0", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:27.255695797Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "4d7241d6-52ad-4c46-b6b1-facae89f8ad7", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 49930000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:27.257316+00	2026-12-04 06:16:27.777292+00
f5072b9a-8066-4194-8303-6623b857b5b2	Transaction	73a176f2-77ef-4fe2-8aaa-d92eb0482277	TransactionCompletedEvent	{"note": "Mo so tiet kiem TKPL-1796364989267 (Tiết Kiệm Phát Lộc)", "type": "SAVINGS_DEPOSIT", "amount": 10000000, "status": "SUCCESS", "eventId": "99734ce5-0c6a-4013-8bc0-03433a2c7c8a", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:29.296276577Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": "d4444444-4444-4444-4444-444444444444", "targetUserId": null, "transactionId": "73a176f2-77ef-4fe2-8aaa-d92eb0482277", "sourceWalletId": "44444444-4444-4444-4444-444444444444", "targetWalletId": null, "sourceBalanceAfter": 40000000, "targetBalanceAfter": null}	PUBLISHED	0	2026-12-04 06:16:29.298147+00	2026-12-04 06:16:29.324045+00
73e2edb2-816d-43b1-b016-d7767348ca27	Transaction	a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	TransactionCompletedEvent	{"note": "Rut goc tung phan so tiet kiem TKPL-1796364989267", "type": "SAVINGS_PARTIAL_WITHDRAW", "amount": 3000016, "status": "SUCCESS", "eventId": "e2d4ecef-1e60-415e-8eef-e7d3a6ed1058", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:29.946771518Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 43000016}	PUBLISHED	0	2026-12-04 06:16:29.948332+00	2026-12-04 06:16:30.339431+00
a5a14387-6482-4672-a8ef-acc0c5a8e151	Transaction	df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	TransactionCompletedEvent	{"note": "Tat toan so tiet kiem TKPL-1796364989267", "type": "SAVINGS_SETTLE", "amount": 7000038, "status": "SUCCESS", "eventId": "83cc7e41-5180-43c2-af47-d07a76f96cfa", "currency": "VND", "feeAmount": null, "occurredAt": "2026-12-04T06:16:30.497540629Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "d4444444-4444-4444-4444-444444444444", "transactionId": "df56a5f7-c9d5-4ff1-9057-4bf4e4b03059", "sourceWalletId": null, "targetWalletId": "44444444-4444-4444-4444-444444444444", "sourceBalanceAfter": null, "targetBalanceAfter": 50000054}	PUBLISHED	0	2026-12-04 06:16:30.498775+00	2026-12-04 06:16:30.850697+00
df88ae87-b2e6-42a9-ab1c-c5423e7cd9e4	Transaction	DEP-1796370299266-971	TransactionCompletedEvent	{"note": "Nạp tiền mặt tại quầy BR_Q1 - NGUYEN THANH NAM", "type": "CASH_DEPOSIT", "amount": 200000000, "status": "SUCCESS", "eventId": "evt-DEP-1796370299266-971", "currency": "VND", "feeAmount": 0, "occurredAt": "2026-12-04T07:45:06.175333757Z", "sourcePhone": null, "targetPhone": null, "sourceUserId": null, "targetUserId": "a6a81609-fbc3-4f47-a060-ea377e164413", "transactionId": "DEP-1796370299266-971", "sourceWalletId": null, "targetWalletId": "70bfa254-2482-4536-bb22-27ade7be7690", "sourceBalanceAfter": null, "targetBalanceAfter": 200000000}	PUBLISHED	0	2026-12-04 07:45:06.342793+00	2026-12-04 07:45:06.709667+00
\.


--
-- Data for Name: savings_accounts; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.savings_accounts (id, user_id, wallet_id, account_number, product_type, product_name, principal, interest_rate, term_months, expected_interest, accrued_interest, rollover_type, status, start_date, maturity_date, settled_date, settled_amount, created_at, updated_at) FROM stdin;
5dcd4f8e-560e-41fd-83e3-51c0bedfdd23	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1795870919856	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-28	2027-05-28	2026-11-28 13:02:00.513846+00	1000005.00	2026-11-28 13:02:00.153973+00	2026-11-28 13:02:00.51648+00
c35286c3-fb63-44b1-be82-b00a5da3c29f	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1795871789994	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-28	2027-05-28	2026-11-28 13:16:30.37937+00	1000005.00	2026-11-28 13:16:29.995961+00	2026-11-28 13:16:30.381701+00
636012d8-1bd8-4f31-9c6c-7983fa1726b5	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1795871905517	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-28	2027-05-28	2026-11-28 13:18:26.033571+00	1000005.00	2026-11-28 13:18:25.521065+00	2026-11-28 13:18:26.035046+00
1938a573-896d-4032-98a0-957980b0feda	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1795998345483	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-30	2027-05-30	2026-11-30 00:25:45.74401+00	1000005.00	2026-11-30 00:25:45.516745+00	2026-11-30 00:25:45.748674+00
32f26aef-011b-4910-8c17-65307d714ca4	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1795998528598	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-30	2027-05-30	2026-11-30 00:28:48.775905+00	1000005.00	2026-11-30 00:28:48.604658+00	2026-11-30 00:28:48.77739+00
149d8a92-8b44-4f27-981d-0c5e6d7799e6	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1795998676224	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-30	2027-05-30	2026-11-30 00:31:16.349911+00	1000005.00	2026-11-30 00:31:16.227586+00	2026-11-30 00:31:16.351624+00
7e409461-3596-4f7b-960e-1833d489801f	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1796021618010	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-11-30	2027-05-30	2026-11-30 06:53:39.351094+00	1000005.00	2026-11-30 06:53:38.672613+00	2026-11-30 06:53:39.365251+00
07377838-4310-435d-a791-2a65500a9201	a11ce000-0000-0000-0000-000000000001	11111111-1111-1111-1111-111111111111	TKPL-1796301989428	TIET_KIEM_PHAT_LOC	Tiết Kiệm Phát Lộc	1000000.00	5.80	6	29000.00	5.00	AUTO_ROLLOVER_ALL	SETTLED	2026-12-03	2027-06-03	2026-12-03 12:46:29.590515+00	1000005.00	2026-12-03 12:46:29.462373+00	2026-12-03 12:46:29.595825+00
\.


--
-- Data for Name: scheduled_transfers; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.scheduled_transfers (id, source_user_id, target_user_id, target_phone_number, target_customer_name, amount, currency, note, frequency, day_of_month, next_execution_at, status, last_executed_at, last_transaction_id, failure_reason, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: telco_topups; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.telco_topups (id, user_id, phone_number, telco_code, topup_amount, discount_amount, net_amount, status, transaction_id, serial_number, created_at) FROM stdin;
29235f1a-a080-498a-a833-cfe33413691a	4c593659-5b96-470e-9198-35b39e60cf07	0924564623	VIETTEL	100000.0000	3000.0000	97000.0000	SUCCESS	8518292f-b598-4644-a82e-c80388ae5d39	SEN-TOPUP-2047E869	2026-11-27 07:59:06.465241+00
cbe9e9b9-eda0-4c15-b7b9-07a40953f39d	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	9e45d5e4-5eba-4860-baf0-0bc941b28416	SEN-TOPUP-4FE9EF80	2026-11-28 13:01:57.967309+00
040f53fb-e4cf-44e3-81e2-85588d3f8ce0	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	cbf1816e-70f8-4e9f-a9fe-25fb65b92cd4	SEN-TOPUP-D857C498	2026-11-28 13:16:29.81494+00
b9974da8-4b65-48fe-bf8c-9d07371de6f7	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	f749429b-0cb5-4ccb-9f4f-20ada089beaa	SEN-TOPUP-4BF733A6	2026-11-28 13:18:25.348396+00
b9138bb7-e8dd-427d-a373-a510ae4522da	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	de8dfb79-fa75-46dd-aa8f-85be8931001d	SEN-TOPUP-4412BF69	2026-11-30 00:25:45.0675+00
f7a282a7-bfdc-423e-b9e8-4a8fc48e81d6	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	a9455423-8839-475d-b53d-7ff3a4fa05fb	SEN-TOPUP-BC6102A1	2026-11-30 00:28:48.19074+00
65b04be0-22ef-499d-b017-279a6860aeb4	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	a852cd12-f978-43c6-8d51-bcc85e798a75	SEN-TOPUP-1DFA43A4	2026-11-30 00:31:15.796982+00
75e3754a-50ab-49a0-952a-f4df6892ab43	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	122a5628-bb9b-490d-a501-5acac9197e4f	SEN-TOPUP-E1056EEE	2026-11-30 06:53:36.588808+00
4c73b9e9-7ab9-42db-9442-e5b92037814f	a11ce000-0000-0000-0000-000000000001	0901234567	MOBIFONE	50000.0000	1500.0000	48500.0000	SUCCESS	116f10d5-b2f3-41aa-8735-0ef3bb336124	SEN-TOPUP-31924097	2026-12-03 12:46:29.076721+00
\.


--
-- Data for Name: transactions; Type: TABLE DATA; Schema: public; Owner: payment_db_user
--

COPY public.transactions (id, transaction_code, source_wallet_id, target_wallet_id, sender_id, receiver_id, amount, fee, currency, type, status, idempotency_key, failure_reason, note, created_at, updated_at, version, source_balance_after, target_balance_after) FROM stdin;
237b0080-5248-4316-9fb4-88bcdfd6d970	DEP-1795689607005-649	\N	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	\N	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	20000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795689606983_3434	\N	Nạp tiền mặt tại quầy BR_Q1 - BUI VAN DI	2026-11-26 10:40:08.585681+00	2026-11-26 10:40:08.585755+00	0	\N	20000000
5d5e0b6b-c332-43c3-9253-a5d0598cf932	DEP-1795689696953-985	\N	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	\N	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	2000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795689696940_1571	\N	Nạp tiền mặt tại quầy BR_Q1 - BUI VAN DI	2026-11-26 10:41:36.984259+00	2026-11-26 10:41:36.984277+00	0	\N	22000000
6156f2fd-a4ad-405f-b2dd-ab7c6a7ebaef	TXN_53015F87-324	\N	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	\N	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1795689535727	\N	Giải ngân khoản vay LN-1795689535727	2026-11-27 04:14:34.916113+00	2026-11-27 04:14:34.916147+00	0	\N	37000000
f316d6c4-df91-47a0-b657-d058fab27092	TXN_62D8D1E9-4CF	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	092f2a19-3a29-472f-a339-389553f8ab63	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	d0367cbe-17f2-4eea-9f3c-44ceb384318b	100000	0	VND	TRANSFER	SUCCESS	MOBILE-6c02fc8a-9b35-4661-aa38-68ecf4c03d0b--1795757289613863	\N	Chuyen tien	2026-11-27 05:28:11.567396+00	2026-11-27 05:28:12.839557+00	2	36900000	100000
4b58e154-3e44-4277-bc2c-8efed89cc7b3	TXN_4E9EE6BF-986	a1111111-1111-1111-1111-111111111111	b2222222-2222-2222-2222-222222222222	ca111111-1111-1111-1111-111111111111	cb222222-2222-2222-2222-222222222222	100000	0	VND	TRANSFER	SUCCESS	conn-probe-1796019467388	\N	Connectivity audit P2P	2026-11-30 06:17:48.874241+00	2026-11-30 06:17:49.037035+00	2	4900000	1100000
c253a04d-522f-4f74-8fd4-e2d33f85144d	TXN_C5467977-2F3	58ff04b7-5ea4-4393-ba6a-e876bb2ba993	092f2a19-3a29-472f-a339-389553f8ab63	6c02fc8a-9b35-4661-aa38-68ecf4c03d0b	d0367cbe-17f2-4eea-9f3c-44ceb384318b	2000000	0	VND	TRANSFER	SUCCESS	MOBILE-6c02fc8a-9b35-4661-aa38-68ecf4c03d0b--1795758774562067	\N	Chuyen tien	2026-11-27 05:52:56.534016+00	2026-11-27 05:52:57.470606+00	2	34900000	2100000
519cfca7-c2df-424c-b7b4-110e05f60e82	DEP-1795766290264-448	\N	9bb51c1e-6a50-4a82-a2fe-b8383937974c	\N	4c593659-5b96-470e-9198-35b39e60cf07	50000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795766290230_5475	\N	Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DĨ	2026-11-27 07:58:10.583766+00	2026-11-27 07:58:10.583819+00	0	\N	50000000
e85c73b1-bf9b-47ac-b591-9aece3cbdbfe	DEP-1795766328783-978	\N	9bb51c1e-6a50-4a82-a2fe-b8383937974c	\N	4c593659-5b96-470e-9198-35b39e60cf07	200000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795766328773_5161	\N	Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DĨ	2026-11-27 07:58:59.494731+00	2026-11-27 07:58:59.49476+00	0	\N	250000000
c87061a0-d547-441d-8dcc-6085fcd79a6e	LND_BEABCCF8-0	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796019623150-414	\N	Giải ngân khoản vay LN-1796019623150-414	2026-11-30 06:20:23.30156+00	2026-11-30 06:20:23.32405+00	1	\N	20000000
8e518981-bf72-47ac-ac81-676d517017af	TXN_4228F277-BA6	9bb51c1e-6a50-4a82-a2fe-b8383937974c	67b93b63-179c-4a5e-8532-a7cfbbb4baab	4c593659-5b96-470e-9198-35b39e60cf07	7854faf9-eb1c-4a85-b283-fba5ef49927c	200000	0	VND	TRANSFER	SUCCESS	MOBILE-4c593659-5b96-470e-9198-35b39e60cf07--1795766805811243	\N	Chuyen tien	2026-11-27 08:06:47.136408+00	2026-11-27 08:06:47.189618+00	2	249703000	200000
589bb671-5000-4b32-b0b2-14d7fae5a773	LNR_9144DCB9-D	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796019623150-414_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796019623150-414	2026-11-30 06:20:23.594794+00	2026-11-30 06:20:23.638345+00	1	17320000	\N
b3ccb2ce-6e87-4862-b72d-ef4fe36d68da	DEP-1796020843988-421	\N	22222222-2222-2222-2222-222222222222	\N	b0b00000-0000-0000-0000-000000000002	80000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_80m_1796020843_4269	\N	Nạp tiền mặt tại quầy BR_Q1 - Bob Tran	2026-11-30 06:40:44.287243+00	2026-11-30 06:40:44.287266+00	0	\N	85000000
c2f85e7c-a555-4b11-a9a7-819aacff075a	TXN_AB28237E-EE9	9bb51c1e-6a50-4a82-a2fe-b8383937974c	f1c61588-fe48-4103-a550-d1b84b642777	4c593659-5b96-470e-9198-35b39e60cf07	962c4b9c-17fb-4265-838c-142bdc628d92	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-4c593659-5b96-470e-9198-35b39e60cf07--1795767037799015	\N	Chuyen tien	2026-11-27 08:12:17.832318+00	2026-11-27 08:12:18.752343+00	2	229703000	20000000
2a5208f8-580d-4051-b462-bf1d8fc202b3	TXN_D98B8A1C-B98	22222222-2222-2222-2222-222222222222	11111111-1111-1111-1111-111111111111	b0b00000-0000-0000-0000-000000000002	a11ce000-0000-0000-0000-000000000001	100000	0	VND	TRANSFER	SUCCESS	idem_audit_p2p_1796020845_2598	\N	Chuyen tien P2P audit Web Quan Tri	2026-11-30 06:40:45.937983+00	2026-11-30 06:40:46.196596+00	2	84900000	89439030
64945a90-ee59-45a5-a059-41177ccdf0ae	TXN_D49CC33D-20F	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1796146428041545	\N	Chuyen tien	2026-12-01 17:34:07.14+00	2026-12-01 17:34:09.98901+00	2	256500000	124900000
2dd88ed1-b666-48d5-8789-a471bab92ac4	DEP-1796149549587-893	\N	22222222-2222-2222-2222-222222222222	\N	b0b00000-0000-0000-0000-000000000002	80000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_80m_1796149549_6928	\N	Nạp tiền mặt tại quầy BR_Q1 - Bob Tran	2026-12-01 18:25:49.722998+00	2026-12-01 18:25:49.72302+00	0	\N	284800000
b6be0ad6-3eff-4978-9e82-731cd38f6351	TXN_5EC09D53-F11	22222222-2222-2222-2222-222222222222	11111111-1111-1111-1111-111111111111	b0b00000-0000-0000-0000-000000000002	a11ce000-0000-0000-0000-000000000001	100000	0	VND	TRANSFER	SUCCESS	idem_audit_p2p_1796149550_3447	\N	Chuyen tien P2P audit Web Quan Tri	2026-12-01 18:25:50.470823+00	2026-12-01 18:25:50.50898+00	2	284700000	101095535
76f759dc-ff6a-432e-93c7-8a9ceab49556	TXN_5FB2AAB6-B84	ed710652-083d-4875-a2d2-3dba66960a04	59f8e4bb-3aab-401b-8389-0d138c970218	071db3c5-1d9d-4837-9f7d-a5552b08c1c4	5e495757-bab1-48ad-86fc-d65e1e026d8a	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1796220740396	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-12-02 14:12:28.355224+00	2026-12-02 14:12:30.567838+00	1	\N	\N
56851774-c543-4636-9bbf-b38681f28b35	TXN_0A200290-B6C	ed710652-083d-4875-a2d2-3dba66960a04	59f8e4bb-3aab-401b-8389-0d138c970218	071db3c5-1d9d-4837-9f7d-a5552b08c1c4	5e495757-bab1-48ad-86fc-d65e1e026d8a	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1796220740396	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-12-02 14:12:31.061734+00	2026-12-02 14:12:31.13347+00	1	\N	\N
84ff34d6-276a-42f1-a6b7-02f075e7b137	DEP_925DB494-E	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	FAILED	1796220747535244	\N	Nạp tiền vào ví	2026-12-02 14:12:27.833629+00	2026-12-02 14:12:33.39161+00	1	\N	\N
900ea731-63c6-4c2e-8c95-15ff896a415a	EXTD_EAAFE5C3-6	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796321952	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:19:14.261425+00	2026-12-03 18:19:14.358944+00	1	47335000	\N
31f9dabe-4d6c-417f-aa10-d62eb7ab8099	EXTD_EA9CDCD4-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	probe-sav-1796360825	\N	Mo so tiet kiem TKPL-1796360825874 (Tiết Kiệm Phát Lộc)	2026-12-04 05:07:05.917552+00	2026-12-04 05:07:05.956868+00	1	48780000	\N
6394f281-c6bc-4c12-8665-b1d1b2480bdd	LNR_A09D9319-1	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796019623150-414	\N	Tất toán trước hạn hợp đồng vay LN-1796019623150-414 (Phí tất toán sớm 1%)	2026-11-30 06:20:23.887499+00	2026-11-30 06:20:23.960838+00	1	4695000	\N
014b5146-cf22-4ec9-b8a5-99130f704d78	DEP-1796020841929-595	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	5000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_5m_1796020841_27018	\N	Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen	2026-11-30 06:40:43.760388+00	2026-11-30 06:40:43.760417+00	0	\N	89339030
a7c5668e-df2f-4d50-b47b-2a1ad003a1f0	DEP-1796020948079-244	\N	baadf17e-43c3-4a67-9f25-3897ad658c14	\N	439c52f1-7300-4545-aa85-bb777882e285	500000	0	VND	CASH_DEPOSIT	SUCCESS	e2e31_5738504	\N	Nạp tiền mặt tại quầy BR_Q1 - NGUYỄN VĂN THẬT	2026-11-30 06:42:28.121119+00	2026-11-30 06:42:28.121138+00	0	\N	500000
b0c86631-cbcc-4325-b14f-1458f7f64e34	TXN_582C9242-C95	b0ab6c9c-349f-45d3-8fe9-c8a6c097e265	8e5f868e-875c-4825-a0e3-38ffb84deaeb	e588d868-7216-4666-baaf-cf09de8dd734	aef115f2-7f96-4ff5-ab75-7364b448f805	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795830850113	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-28 01:54:12.907024+00	2026-11-28 01:54:13.62903+00	1	\N	\N
7c142591-963e-4b28-99d8-74960dd50587	DEP-1796148559602-737	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	5000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_5m_1796148559_17006	\N	Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen	2026-12-01 18:09:19.8685+00	2026-12-01 18:09:19.86855+00	0	\N	95895535
c0e9b0f2-72d9-494e-b000-eda778e1c3ac	TXN_76712A2F-47E	b0ab6c9c-349f-45d3-8fe9-c8a6c097e265	8e5f868e-875c-4825-a0e3-38ffb84deaeb	e588d868-7216-4666-baaf-cf09de8dd734	aef115f2-7f96-4ff5-ab75-7364b448f805	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795830850113	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-28 01:54:13.711964+00	2026-11-28 01:54:13.755279+00	1	\N	\N
2e2b95d5-a109-4770-9a28-1d657d9cc98c	DEP-1796148560040-458	\N	22222222-2222-2222-2222-222222222222	\N	b0b00000-0000-0000-0000-000000000002	80000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_80m_1796148559_12427	\N	Nạp tiền mặt tại quầy BR_Q1 - Bob Tran	2026-12-01 18:09:20.208008+00	2026-12-01 18:09:20.208027+00	0	\N	204900000
5fa10b5e-9ad7-4896-bcd6-7c0ed3d541ce	TXN_CE8F08CA-D78	67b93b63-179c-4a5e-8532-a7cfbbb4baab	11111111-1111-1111-1111-111111111111	7854faf9-eb1c-4a85-b283-fba5ef49927c	a11ce000-0000-0000-0000-000000000001	100000	0	VND	TRANSFER	SUCCESS	MOBILE-7854faf9-eb1c-4a85-b283-fba5ef49927c--1795830859421692	\N	Chuyen tien	2026-11-28 01:55:07.520195+00	2026-11-28 01:55:08.174483+00	2	100000	4600000
e2c54262-c885-4136-9d9d-d04d246048ba	DEP-1795832346740-482	\N	67b93b63-179c-4a5e-8532-a7cfbbb4baab	\N	7854faf9-eb1c-4a85-b283-fba5ef49927c	200000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795832346725_7477	\N	Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DÍ	2026-11-28 02:19:14.368673+00	2026-11-28 02:19:14.368708+00	0	\N	200100000
c0000000-0000-0000-0000-000000000002	TX_P2P_FAIL_CREDIT_REV	11111111-1111-1111-1111-111111111111	99999999-9999-9999-9999-999999999999	a11ce000-0000-0000-0000-000000000001	unknown-receiver-id	500000	0	VND	P2P_TRANSFER	REVERSED	idem_p2p_rev_001	CREDIT_WALLET_FAILED: Receiver wallet is locked	Auto-reversal test	2026-11-28 07:12:12.454783+00	2026-11-28 07:12:12.454783+00	0	\N	\N
c0000000-0000-0000-0000-000000000003	TX_P2P_DUP_INIT	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	100000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_dup_guard_test	\N	Idempotent test	2026-11-28 07:12:12.674224+00	2026-11-28 07:12:12.674224+00	0	\N	\N
d0ad7f04-27e2-4961-9a7a-d13a89438481	LND_95D18AF9-C	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796148985056-326	\N	Giải ngân khoản vay LN-1796148985056-326	2026-12-01 18:16:25.508969+00	2026-12-01 18:16:25.540902+00	1	\N	20000000
22cf183a-cdf3-4306-b7b2-941eecc457d0	LNR_9B022F13-4	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796149141148-139	\N	Tất toán trước hạn hợp đồng vay LN-1796149141148-139 (Phí tất toán sớm 1%)	2026-12-01 18:19:01.792275+00	2026-12-01 18:19:01.837356+00	1	4695000	\N
68db0f78-5760-49ec-814f-f6cecc5a2c8b	DEP-1796149549480-169	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	5000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_5m_1796149549_5413	\N	Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen	2026-12-01 18:25:49.521562+00	2026-12-01 18:25:49.521575+00	0	\N	100995535
c0000000-0000-0000-0000-000000005001	TX_P2P_STRESS_1	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	50000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_1	\N	Stress loop 1	2026-11-28 07:12:18.217916+00	2026-11-28 07:12:18.217916+00	0	\N	\N
c0000000-0000-0000-0000-000000005002	TX_P2P_STRESS_2	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	100000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_2	\N	Stress loop 2	2026-11-28 07:12:18.288933+00	2026-11-28 07:12:18.288933+00	0	\N	\N
c0000000-0000-0000-0000-000000005003	TX_P2P_STRESS_3	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	150000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_3	\N	Stress loop 3	2026-11-28 07:12:18.356013+00	2026-11-28 07:12:18.356013+00	0	\N	\N
c0000000-0000-0000-0000-000000005004	TX_P2P_STRESS_4	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	200000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_4	\N	Stress loop 4	2026-11-28 07:12:18.440094+00	2026-11-28 07:12:18.440094+00	0	\N	\N
f9a05bf4-4dbd-41f1-a10e-42e1223782bd	DEP-1796149937806-805	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	5000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_5m_1796149937_32074	\N	Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen	2026-12-01 18:32:17.843514+00	2026-12-01 18:32:17.843542+00	0	\N	106095535
b688ac4c-9fe6-47e5-9062-223308b3bb88	TXN_63C91EED-15B	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	1000005	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1796230479150480	\N	Chuyen tien	2026-12-02 16:54:39.447647+00	2026-12-02 16:54:39.50992+00	2	270499995	365600005
c0000000-0000-0000-0000-000000005005	TX_P2P_STRESS_5	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	250000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_5	\N	Stress loop 5	2026-11-28 07:12:18.515193+00	2026-11-28 07:12:18.515193+00	0	\N	\N
c0000000-0000-0000-0000-000000005006	TX_P2P_STRESS_6	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	300000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_6	\N	Stress loop 6	2026-11-28 07:12:18.582273+00	2026-11-28 07:12:18.582273+00	0	\N	\N
c0000000-0000-0000-0000-000000005007	TX_P2P_STRESS_7	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	350000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_7	\N	Stress loop 7	2026-11-28 07:12:18.647383+00	2026-11-28 07:12:18.647383+00	0	\N	\N
c0000000-0000-0000-0000-000000005008	TX_P2P_STRESS_8	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	400000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_8	\N	Stress loop 8	2026-11-28 07:12:18.726848+00	2026-11-28 07:12:18.726848+00	0	\N	\N
c0000000-0000-0000-0000-000000005009	TX_P2P_STRESS_9	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	450000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_9	\N	Stress loop 9	2026-11-28 07:12:18.795076+00	2026-11-28 07:12:18.795076+00	0	\N	\N
c0000000-0000-0000-0000-000000005010	TX_P2P_STRESS_10	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	500000	0	VND	P2P_TRANSFER	COMPLETED	idem_p2p_stress_10	\N	Stress loop 10	2026-11-28 07:12:18.874973+00	2026-11-28 07:12:18.874973+00	0	\N	\N
795a64d2-f658-4116-88c3-01bb4913f4d0	DEP-1795851038709-580	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	10000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795851038519_4266	\N	Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen	2026-11-28 07:30:41.185966+00	2026-11-28 07:30:41.186019+00	0	\N	14600000
15f77e86-e77f-413c-9f3f-d5080db2bfd4	DEP-1795851458182-122	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	60000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795851458167_2570	\N	Nạp tiền mặt tại quầy BR_Q1 - Alice Nguyen	2026-11-28 07:38:02.794657+00	2026-11-28 07:38:02.7947+00	0	\N	74600000
2a820ccd-db17-4f70-a163-48f78455d014	TXN_9695E0C3-BAC	f1c61588-fe48-4103-a550-d1b84b642777	11111111-1111-1111-1111-111111111111	962c4b9c-17fb-4265-838c-142bdc628d92	a11ce000-0000-0000-0000-000000000001	1000000	0	VND	TRANSFER	SUCCESS	tf_fe_1795852809286_6204	\N	Chuyển tiền ví điện tử	2026-11-28 08:00:09.379373+00	2026-11-28 08:00:09.473259+00	2	19000000	75600000
4d2030d0-b3e5-47e6-8713-258ddc696726	DEP-1795869459297-568	\N	a9d85907-f1a4-4935-ae6a-4edd6298d2de	\N	48e206f3-9b4a-492b-9afe-b089b27ee83c	50000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795869459024_1181	\N	Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DÍ	2026-11-28 12:37:43.091942+00	2026-11-28 12:37:43.09197+00	0	\N	50000000
2feeb1ba-d3dd-4cdf-ba53-67a7e031f4b6	DEP-1795869479208-639	\N	a9d85907-f1a4-4935-ae6a-4edd6298d2de	\N	48e206f3-9b4a-492b-9afe-b089b27ee83c	50000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1795869479196_3887	\N	Nạp tiền mặt tại quầy BR_Q1 - BÙI VĂN DÍ	2026-11-28 12:37:59.252001+00	2026-11-28 12:37:59.252021+00	0	\N	100000000
734b4849-4ca7-45a2-8f2d-50a60b13393e	TXN_698D0007-1C5	578dbe94-608d-442e-95c6-2e65c6b464db	476c5fdf-f496-4d00-ad72-090e02570352	3c17841d-4128-4941-bff3-224e43f82845	8c8e1cd9-6519-4bbb-b594-bb2c9580662a	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795870902157	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-28 13:01:43.753932+00	2026-11-28 13:01:43.886663+00	1	\N	\N
ed7eb434-b605-4b5c-bd37-a5443fec6355	TXN_76CE1159-F79	578dbe94-608d-442e-95c6-2e65c6b464db	476c5fdf-f496-4d00-ad72-090e02570352	3c17841d-4128-4941-bff3-224e43f82845	8c8e1cd9-6519-4bbb-b594-bb2c9580662a	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795870902157	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-28 13:01:44.611054+00	2026-11-28 13:01:44.70245+00	1	\N	\N
6dfe1400-1e91-4179-863b-04838f16b226	DEP_D515A89A-F	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1795870916169196	\N	Nạp tiền vào ví	2026-11-28 13:01:56.535682+00	2026-11-28 13:01:56.699139+00	1	\N	77600000
864ba74c-186b-43c0-aa4a-4bf070b09d32	TXN_EA1F3667-1BF	60209b45-8155-441e-b691-a88abc715fd4	68d71a4e-e513-441b-8427-25a447ef12f1	50245a19-96b4-4b7b-8a96-51442aa4cc3e	b428a7b9-e2c5-4855-9e93-86757b01bfb7	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795871769021	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-28 13:16:10.371693+00	2026-11-28 13:16:10.587427+00	1	\N	\N
cdccdcd6-0eb9-488b-8859-972946906bb2	TXN_CD18DCC2-4C7	60209b45-8155-441e-b691-a88abc715fd4	68d71a4e-e513-441b-8427-25a447ef12f1	50245a19-96b4-4b7b-8a96-51442aa4cc3e	b428a7b9-e2c5-4855-9e93-86757b01bfb7	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795871769021	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-28 13:16:10.728456+00	2026-11-28 13:16:10.863417+00	1	\N	\N
83929610-bfd0-4d80-9185-eac3f140a52d	DEP_76937844-C	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1795871787384066	\N	Nạp tiền vào ví	2026-11-28 13:16:27.930079+00	2026-11-28 13:16:28.086702+00	1	\N	79056505
52e3a091-e5cd-4c36-b0b3-5b42a6cbd77a	TXN_B8DE9313-C01	e135b718-d413-4bf1-806d-e10d13ec0265	654db2ac-0796-44b0-9480-a10d194dc431	4d59a962-fc85-487e-8af1-fcc37dbd631a	749cc6cd-82c0-4c4d-b3ad-8cf53220c939	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795871884472	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-28 13:18:05.333785+00	2026-11-28 13:18:05.639687+00	1	\N	\N
bb3bf364-5ad2-4a6a-af24-db2280dc042f	TXN_C4B17869-AC8	e135b718-d413-4bf1-806d-e10d13ec0265	654db2ac-0796-44b0-9480-a10d194dc431	4d59a962-fc85-487e-8af1-fcc37dbd631a	749cc6cd-82c0-4c4d-b3ad-8cf53220c939	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795871884472	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-28 13:18:05.882985+00	2026-11-28 13:18:05.986715+00	1	\N	\N
fb6b04eb-595f-4f2f-8079-db7ab7198e42	DEP_E7DCFD2B-0	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1795871902860018	\N	Nạp tiền vào ví	2026-11-28 13:18:23.447193+00	2026-11-28 13:18:23.92886+00	1	\N	80513010
d9b31347-577f-4b6e-837b-889ce1287fcb	LND_B8A553F4-B	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796001562685-279	\N	Giải ngân khoản vay LN-1796001562685-279	2026-11-30 01:19:23.123478+00	2026-11-30 01:19:23.233567+00	1	\N	20000000
7a07d380-a27f-4613-bafa-ca1869715fd5	TXN_31650108-D6C	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	500000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1795890274242054	\N	Chuyen tien	2026-11-28 18:24:37.122699+00	2026-11-28 18:24:39.712775+00	2	99500000	2000000
5bc4d06a-0bcc-43f7-b200-f1333deded92	TXN_8D36A7EB-2F4	5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d	e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54	d978916d-e67a-4309-bcc1-7b141cc14f2f	155d4b64-bbd0-409b-94c6-661299ff624c	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1796021590082	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-30 06:53:11.391232+00	2026-11-30 06:53:11.499162+00	1	\N	\N
41867422-c4cd-43e9-a55e-2a4bc0844da0	TXN_BA0FBB8B-A24	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	1000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1795892932278761	\N	Chuyen tien	2026-11-28 19:08:52.989137+00	2026-11-28 19:08:53.039621+00	2	98500000	3000000
aac9411e-e5ec-4d01-95b2-ccd2d00e1e97	TXN_9F692A25-164	eccdfb4d-4457-4404-ad47-ab50f2528ee3	95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4	21a7523f-cf39-4004-a555-76f1945dc218	ec135151-6321-4731-b4b1-5abec178ad19	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795998330447	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-30 00:25:38.354885+00	2026-11-30 00:25:40.906245+00	1	\N	\N
41a85338-f5f0-480b-a274-20985245e423	TXN_BD0E50B8-AE3	eccdfb4d-4457-4404-ad47-ab50f2528ee3	95cfcf5f-ed8e-4380-8dbc-fd6f869c9fd4	21a7523f-cf39-4004-a555-76f1945dc218	ec135151-6321-4731-b4b1-5abec178ad19	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795998330447	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-30 00:25:41.250802+00	2026-11-30 00:25:41.384846+00	1	\N	\N
26d563b1-9c5d-4e2e-9065-497e9f526c58	DEP_ECE3F63A-F	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	FAILED	1795998335070815	\N	Nạp tiền vào ví	2026-11-30 00:25:38.270248+00	2026-11-30 00:25:43.454115+00	1	\N	\N
3d7622e1-5748-4c02-bf7f-f0f5d99c8a12	TXN_15CD46F4-0F8	25ef68c3-c3a0-4295-9028-b70c951e937b	0c346e49-7085-4311-826f-6956144d471a	9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83	9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795998522794	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-30 00:28:44.003097+00	2026-11-30 00:28:44.067846+00	1	\N	\N
c6d40d5d-1fe0-4696-8a14-89d1e7ccea5a	TXN_3BACF31A-414	25ef68c3-c3a0-4295-9028-b70c951e937b	0c346e49-7085-4311-826f-6956144d471a	9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83	9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795998522794	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-30 00:28:44.240768+00	2026-11-30 00:28:44.284262+00	1	\N	\N
ab2a0f74-bf9d-4593-ba52-526d821a7661	DEP_92E3B1EF-1	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1795998527329065	\N	Nạp tiền vào ví	2026-11-30 00:28:47.387591+00	2026-11-30 00:28:47.449862+00	1	\N	83426020
76b5fc2e-c90c-4033-95ff-6d10b9e45203	TXN_E8507171-254	c2c75b0b-6f76-4def-b893-5790e2615793	58975958-2614-438f-bd9d-a56778c02052	c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b	389f1324-b574-4542-80bd-5a736589060b	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1795998668864	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-11-30 00:31:10.547976+00	2026-11-30 00:31:10.600584+00	1	\N	\N
de8e16ec-bcb2-4137-96f9-b87ab16f7aa9	TXN_7DEFCFE4-E9F	c2c75b0b-6f76-4def-b893-5790e2615793	58975958-2614-438f-bd9d-a56778c02052	c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b	389f1324-b574-4542-80bd-5a736589060b	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1795998668864	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-30 00:31:10.779441+00	2026-11-30 00:31:10.861862+00	1	\N	\N
e556663a-7a2c-4e1b-b571-dbbbbe7ab07d	DEP_32CAB0D1-7	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1795998674903673	\N	Nạp tiền vào ví	2026-11-30 00:31:14.967184+00	2026-11-30 00:31:15.042195+00	1	\N	84882525
b524b550-e236-45b9-91cd-458769055c1b	LND_F7A5FE34-6	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1795999741447-639	\N	Giải ngân khoản vay LN-1795999741447-639	2026-11-30 00:49:02.428519+00	2026-11-30 00:49:03.067916+00	1	\N	20000000
de6fab96-62dc-4b49-bc91-bf1bd3c936be	LNR_87D5662B-1	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1795999741447-639_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1795999741447-639	2026-11-30 00:49:03.636675+00	2026-11-30 00:49:03.686734+00	1	17320000	\N
35ff30e8-2035-4340-8749-f5b636b961c5	LNR_6589F603-8	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1795999741447-639	\N	Tất toán trước hạn hợp đồng vay LN-1795999741447-639 (Phí tất toán sớm 1%)	2026-11-30 00:49:04.097682+00	2026-11-30 00:49:04.131499+00	1	4695000	\N
781fd18b-9e20-4c00-9063-c7fe785e7b56	LND_E6D74DAD-A	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796000044929-338	\N	Giải ngân khoản vay LN-1796000044929-338	2026-11-30 00:54:05.017327+00	2026-11-30 00:54:05.041104+00	1	\N	20000000
1bb3d973-ff36-4001-a0ff-f74fd574f870	LNR_9EF2B8E1-F	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796000044929-338_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796000044929-338	2026-11-30 00:54:05.185988+00	2026-11-30 00:54:05.208724+00	1	17320000	\N
2a0a9872-2f3b-4f0d-995e-cede2c352649	LNR_157C66E1-C	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796000044929-338	\N	Tất toán trước hạn hợp đồng vay LN-1796000044929-338 (Phí tất toán sớm 1%)	2026-11-30 00:54:05.386618+00	2026-11-30 00:54:05.411853+00	1	4695000	\N
7a03a871-57f5-4e08-ac98-666832f77d76	LND_E6713814-C	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796001519159-614	\N	Giải ngân khoản vay LN-1796001519159-614	2026-11-30 01:18:41.526896+00	2026-11-30 01:18:42.792772+00	1	\N	20000000
fac56e62-f51b-4a9a-be64-ce3038922f82	LNR_D47046B9-D	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796001519159-614_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796001519159-614	2026-11-30 01:18:43.266396+00	2026-11-30 01:18:43.630613+00	1	17320000	\N
797367d4-8d42-462a-8916-9c6ea1c0b0b0	LNR_22ACCA70-6	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796001519159-614	\N	Tất toán trước hạn hợp đồng vay LN-1796001519159-614 (Phí tất toán sớm 1%)	2026-11-30 01:18:44.051482+00	2026-11-30 01:18:44.106266+00	1	4695000	\N
4b61e16b-36ec-4547-93c5-005d0c4018e2	LNR_416251A3-1	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796001562685-279_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796001562685-279	2026-11-30 01:19:23.580933+00	2026-11-30 01:19:23.657762+00	1	17320000	\N
3243322a-64a3-4fdb-994a-b1acf23240f7	LNR_082E9D98-5	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796001562685-279	\N	Tất toán trước hạn hợp đồng vay LN-1796001562685-279 (Phí tất toán sớm 1%)	2026-11-30 01:19:24.145908+00	2026-11-30 01:19:24.210003+00	1	4695000	\N
ca6e7bcb-c6c8-4723-9dae-fe78af3536a5	TXN_F3B6F15B-E18	5d4c6f4a-0add-4ac5-a7a6-b4dbe0122c8d	e2ab5ef1-b93e-4a1a-a0e8-6c02e058ec54	d978916d-e67a-4309-bcc1-7b141cc14f2f	155d4b64-bbd0-409b-94c6-661299ff624c	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1796021590082	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-11-30 06:53:11.794491+00	2026-11-30 06:53:12.175182+00	1	\N	\N
41aab04e-8bb8-4502-ac47-fc41c602c6b4	TXN_BD121DC9-D5D	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	2000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1796007638524669	\N	Chuyen tien	2026-11-30 03:00:39.616877+00	2026-11-30 03:00:40.82656+00	2	96500000	5000000
a2c3fe7d-52dd-4387-8c85-ba0490df1e89	DEP_18BDA177-0	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1796021614332140	\N	Nạp tiền vào ví	2026-11-30 06:53:34.471135+00	2026-11-30 06:53:34.734962+00	1	\N	91439030
a7b9bfc7-6b30-4fce-aec7-0cef2672adf4	LND_97EF3208-4	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796018575830-264	\N	Giải ngân khoản vay LN-1796018575830-264	2026-11-30 06:02:57.978165+00	2026-11-30 06:03:01.813607+00	1	\N	20000000
730962be-c6e4-4a6b-b334-7398ffedfc7e	LNR_C1585B32-A	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796018575830-264_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796018575830-264	2026-11-30 06:03:02.297173+00	2026-11-30 06:03:02.399258+00	1	17320000	\N
8ec44a7d-46ea-4064-a720-66e34af79fee	LNR_4F241EEC-5	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796018575830-264	\N	Tất toán trước hạn hợp đồng vay LN-1796018575830-264 (Phí tất toán sớm 1%)	2026-11-30 06:03:02.729232+00	2026-11-30 06:03:02.773673+00	1	4695000	\N
61127dd4-3080-4d89-9633-86b8ead85247	TXN_A158B6D9-906	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1796021997902481	\N	Chuyen tien	2026-11-30 07:00:11.540767+00	2026-11-30 07:00:11.593887+00	2	76500000	104900000
fcadd744-4327-408a-94a7-9f546c2d3f67	LND_E0D72D74-6	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796018617453-698	\N	Giải ngân khoản vay LN-1796018617453-698	2026-11-30 06:03:38.001365+00	2026-11-30 06:03:38.053995+00	1	\N	20000000
bd66a971-5e7d-42fb-bad0-a86a801c80f8	DEP-1796022412961-343	\N	a9d85907-f1a4-4935-ae6a-4edd6298d2de	\N	48e206f3-9b4a-492b-9afe-b089b27ee83c	200000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1796022412947_8083	\N	Nạp tiền mặt tại quầy BR_HK - BÙI VĂN DĨ	2026-11-30 07:06:58.938838+00	2026-11-30 07:06:58.938856+00	0	\N	276500000
e269d563-8782-4bf0-a4b4-ec9400f0b60a	LNR_A6A08B50-8	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796018617453-698_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796018617453-698	2026-11-30 06:03:38.954126+00	2026-11-30 06:03:39.016457+00	1	17320000	\N
e3b5d012-4661-4e60-9eb8-4fdda6622ad6	LNR_007818E1-8	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796018617453-698	\N	Tất toán trước hạn hợp đồng vay LN-1796018617453-698 (Phí tất toán sớm 1%)	2026-11-30 06:03:40.487503+00	2026-11-30 06:03:40.813994+00	1	4695000	\N
e0bfef43-20c4-4e3b-8edf-929738f07111	TXN_822B43BF-921	22222222-2222-2222-2222-222222222222	11111111-1111-1111-1111-111111111111	b0b00000-0000-0000-0000-000000000002	a11ce000-0000-0000-0000-000000000001	100000	0	VND	TRANSFER	SUCCESS	idem_audit_p2p_1796148561_26282	\N	Chuyen tien P2P audit Web Quan Tri	2026-12-01 18:09:21.601767+00	2026-12-01 18:09:21.692411+00	2	204800000	95995535
2e43ebe7-bf1a-40c8-9e2a-e211d19f2af0	LNR_98D32B23-2	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796148985056-326_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796148985056-326	2026-12-01 18:16:25.907693+00	2026-12-01 18:16:25.938319+00	1	17320000	\N
177d6176-a985-483b-bc94-46b5497ed7c1	LNR_5DB1F742-C	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796148985056-326	\N	Tất toán trước hạn hợp đồng vay LN-1796148985056-326 (Phí tất toán sớm 1%)	2026-12-01 18:16:26.272654+00	2026-12-01 18:16:26.331056+00	1	4695000	\N
6f80c2b3-690a-4e0b-bc82-59feabab7197	LND_25DCE569-7	\N	a9d85907-f1a4-4935-ae6a-4edd6298d2de	\N	48e206f3-9b4a-492b-9afe-b089b27ee83c	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796149107478-795	\N	Giải ngân khoản vay LN-1796149107478-795	2026-12-01 18:18:40.754726+00	2026-12-01 18:18:40.7974+00	1	\N	271500000
8343f9eb-03fb-4461-ac48-fabf094e82f4	LND_846A0508-7	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796149141148-139	\N	Giải ngân khoản vay LN-1796149141148-139	2026-12-01 18:19:01.250156+00	2026-12-01 18:19:01.274717+00	1	\N	20000000
b7566003-59e9-4d96-a669-838e4651e329	LNR_1DCE2EC3-7	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796149141148-139_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796149141148-139	2026-12-01 18:19:01.4633+00	2026-12-01 18:19:01.509729+00	1	17320000	\N
b76fb615-e2c9-47cf-ab6e-87c721ede8ce	DEP-1796149937954-997	\N	22222222-2222-2222-2222-222222222222	\N	b0b00000-0000-0000-0000-000000000002	80000000	0	VND	CASH_DEPOSIT	SUCCESS	idem_audit_80m_1796149937_1310	\N	Nạp tiền mặt tại quầy BR_Q1 - Bob Tran	2026-12-01 18:32:18.099641+00	2026-12-01 18:32:18.099662+00	0	\N	364700000
8d1a0209-473f-45e2-ab7f-7c1273aa1829	TXN_C0BE4A49-1AD	22222222-2222-2222-2222-222222222222	11111111-1111-1111-1111-111111111111	b0b00000-0000-0000-0000-000000000002	a11ce000-0000-0000-0000-000000000001	100000	0	VND	TRANSFER	SUCCESS	idem_audit_p2p_1796149938_15338	\N	Chuyen tien P2P audit Web Quan Tri	2026-12-01 18:32:19.012337+00	2026-12-01 18:32:19.092778+00	2	364600000	106195535
b8662d84-7e6c-411e-8ea1-a8e2d29678aa	TXN_790476EA-72A	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1796299022164426	\N	Chuyen tien	2026-12-03 11:57:16.111241+00	2026-12-03 11:57:17.402032+00	2	250499995	385600005
c3b91479-c708-4f69-88cd-40d6bb99c5e6	TXN_A4ADABAF-1ED	b5e9af2b-c6d0-41da-9044-ef4a79b8623b	c99530fd-05e2-45c1-9546-b4b96d964e53	3926c0f5-caf0-4e69-8a3e-85396e5a07be	8171ce37-a8dc-401d-b19a-11dfdea74a98	300000	0	VND	TRANSFER	FAILED	e2e-transfer-insufficient-1796301984024	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance test	2026-12-03 12:46:25.12656+00	2026-12-03 12:46:25.222415+00	1	\N	\N
e6c6f52e-134d-4ff7-8883-47f54ea252a0	EXTC_06B2AE49-B	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1000005	0	VND	SAVINGS_SETTLE	SUCCESS	idem:sav:settle:TKPL-1796360825874	\N	Tat toan so tiet kiem TKPL-1796360825874	2026-12-04 05:07:06.278148+00	2026-12-04 05:07:06.296631+00	1	\N	49780005
83f341c6-7b3b-4557-87ee-c98741e6d7dc	TXN_6B254272-68D	b5e9af2b-c6d0-41da-9044-ef4a79b8623b	c99530fd-05e2-45c1-9546-b4b96d964e53	3926c0f5-caf0-4e69-8a3e-85396e5a07be	8171ce37-a8dc-401d-b19a-11dfdea74a98	500000	0	VND	TRANSFER	FAILED	e2e-ds-insufficient-1796301984024	Không đủ số dư khả dụng (kể cả hạn mức thấu chi 0)	E2E insufficient balance	2026-12-03 12:46:25.411222+00	2026-12-03 12:46:25.446163+00	1	\N	\N
1943e5f7-19c5-4504-956f-ccb89deb4f40	DEP_AD00DC64-3	\N	11111111-1111-1111-1111-111111111111	\N	a11ce000-0000-0000-0000-000000000001	2000000	0	VND	DEPOSIT	SUCCESS	1796301988041166	\N	Nạp tiền vào ví	2026-12-03 12:46:28.14387+00	2026-12-03 12:46:28.244456+00	1	\N	110195535
0a8b4483-88eb-4231-a888-e934217a1c87	EXTD_2A38CF07-C	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796361237	\N	Mo so tiet kiem TKPL-1796361238204 (Tiết Kiệm Phát Lộc)	2026-12-04 05:13:58.211128+00	2026-12-04 05:13:58.22783+00	1	40000000	\N
a21db971-6adf-4b8e-8482-935ceddd896a	EXTC_1E1A1D1E-E	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796361237	\N	Rut goc tung phan so tiet kiem TKPL-1796361238204	2026-12-04 05:13:58.382514+00	2026-12-04 05:13:58.39672+00	1	\N	43000016
bbe65b08-21a8-4b1e-9ef5-dfb75f675ea6	EXTC_6D59A3E1-4	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796361237	\N	Tat toan so tiet kiem TKPL-1796361238204	2026-12-04 05:13:58.56702+00	2026-12-04 05:13:58.584988+00	1	\N	50000054
9dfa0d6d-2420-48d1-930b-0c3d34fa6699	EXTD_C45DD9BE-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	idem-nowal-1796361363	\N	Mo so tiet kiem TKPL-1796361363731 (Tiết Kiệm Phát Lộc)	2026-12-04 05:16:03.742163+00	2026-12-04 05:16:03.761753+00	1	49000054	\N
0f466077-1df2-435e-9753-281eb2eb1339	EXTC_36BF9F47-D	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1000005	0	VND	SAVINGS_SETTLE	SUCCESS	idem:sav:settle:TKPL-1796361363731	\N	Tat toan so tiet kiem TKPL-1796361363731	2026-12-04 05:16:03.858435+00	2026-12-04 05:16:03.881522+00	1	\N	50000059
5a7af58d-386e-4d42-a545-df76c4192a73	EXTD_E90D6E43-C	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	999999999999	0	VND	SAVINGS_DEPOSIT	FAILED	idem:sav:open:d4444444-4444-4444-4444-444444444444:a39ab25b-68c3-4b32-9d7e-74a1499840b0	Số tiền vượt hạn mức tối đa mỗi giao dịch (100000000 VND)	Mo so tiet kiem TKPL-1796361363909 (Tiết Kiệm Phát Lộc)	2026-12-04 05:16:03.917328+00	2026-12-04 05:16:03.93827+00	1	\N	\N
da68c54b-a9d2-4943-97be-40730c3895a3	EXTD_305CF5DF-0	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	50000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-topup-1796362315	\N	Mua TOPUP-50K cho 0912345678	2026-12-04 05:32:18.906876+00	2026-12-04 05:32:18.98914+00	1	49880000	\N
63fc98e8-4877-4e4f-8c80-77ed8a5cc39a	EXTD_B064A86C-8	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	100000	0	VND	VAS_GAMECARD	SUCCESS	debit:e2e-game-1796362315	\N	Mua the game GARENA-100K	2026-12-04 05:32:19.468951+00	2026-12-04 05:32:20.794953+00	1	49780000	\N
bd6fe262-f6c9-412d-878e-902815944bb9	TXN_AC7BEF4C-E7A	44444444-4444-4444-4444-444444444444	55555555-5555-5555-5555-555555555555	d4444444-4444-4444-4444-444444444444	e5555555-5555-5555-5555-555555555555	150000	0	VND	TRANSFER	SUCCESS	crypto-p2p-1796362376	\N	\N	2026-12-04 05:32:59.79386+00	2026-12-04 05:33:00.130742+00	2	49850000	1150000
0b82359a-4be0-45cf-9a2e-a14f75173f99	TXN_B6695B67-EF2	44444444-4444-4444-4444-444444444444	55555555-5555-5555-5555-555555555555	d4444444-4444-4444-4444-444444444444	e5555555-5555-5555-5555-555555555555	150000	0	VND	TRANSFER	SUCCESS	crypto-p2p-1796362397	\N	\N	2026-12-04 05:33:18.812537+00	2026-12-04 05:33:18.873614+00	2	49850000	1150000
45adc9c1-7c2c-4395-a8ad-774cb6875169	EXTD_4AFE455C-B	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796362445	\N	Mo so tiet kiem TKPL-1796362446109 (Tiết Kiệm Phát Lộc)	2026-12-04 05:34:06.429676+00	2026-12-04 05:34:06.699953+00	1	40000000	\N
2491fe68-0b72-44c8-ae2a-175bbc5cd2b1	EXTD_C34F0E00-9	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	999999999999	0	VND	SAVINGS_DEPOSIT	FAILED	idem:sav:open:d4444444-4444-4444-4444-444444444444:d4f5049b-020d-4770-a22d-7f96bc2c333b	Số tiền vượt hạn mức tối đa mỗi giao dịch (100000000 VND)	Mo so tiet kiem TKPL-1796362447453 (Tiết Kiệm Phát Lộc)	2026-12-04 05:34:07.471402+00	2026-12-04 05:34:07.494898+00	1	\N	\N
7af2cd4b-1408-4654-ba4d-ebb9e1bbd242	EXTC_6756FDB0-5	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796362445	\N	Rut goc tung phan so tiet kiem TKPL-1796362446109	2026-12-04 05:34:07.609516+00	2026-12-04 05:34:07.699283+00	1	\N	43000016
b1f66ac8-fede-4bb9-8803-998d463660be	EXTC_30EEB9E3-2	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796362445	\N	Tat toan so tiet kiem TKPL-1796362446109	2026-12-04 05:34:08.025589+00	2026-12-04 05:34:08.20261+00	1	\N	50000054
882bb0a1-53ba-4f90-a1f1-b33d8590f2ee	TXN_2300AB7E-667	44444444-4444-4444-4444-444444444444	55555555-5555-5555-5555-555555555555	d4444444-4444-4444-4444-444444444444	e5555555-5555-5555-5555-555555555555	150000	0	VND	TRANSFER	SUCCESS	crypto-p2p-1796362456	\N	\N	2026-12-04 05:34:17.893453+00	2026-12-04 05:34:18.052954+00	2	49850000	1150000
62f3f5a4-ee33-44e2-9a1f-2e93eba25ee9	EXTD_012A2BD0-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796362487	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 05:34:48.498717+00	2026-12-04 05:34:48.518484+00	1	47335000	\N
9e26c949-a8c0-4a35-a073-d497bb0cc412	EXTC_154EA7C7-9	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:3c83b616-f653-4c9f-900c-2c5dbbdf8b13	\N	Hoàn tiền lệnh SWIFT MT103-MX8JUF1A-WCMXS: E2E reject auto-refund verification	2026-12-04 05:34:50.743025+00	2026-12-04 05:34:50.783424+00	1	\N	50000000
3d198caf-9e9a-4d73-90d9-ee20ffb293bc	EXTD_FCBA3818-D	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796362487	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 05:34:51.234182+00	2026-12-04 05:34:51.288479+00	1	48607500	\N
1ab619f8-53aa-41d9-8589-9a752ecf9f03	TXN_E1F3E4BA-BD1	a9d85907-f1a4-4935-ae6a-4edd6298d2de	36e8a5fd-09b2-4398-b27f-cc6448b6036f	48e206f3-9b4a-492b-9afe-b089b27ee83c	a918bf01-fd79-49f0-b8fc-3b0967e12112	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-a918bf01-fd79-49f0-b8fc-3b0967e12112-1796309760546518	\N	Chuyen tien	2026-12-03 14:56:11.528911+00	2026-12-03 14:56:13.065721+00	2	230499995	20000000
b4538474-d1af-4a20-b2ff-a90476590dd7	EXTD_79FAC4CD-F	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796361725	\N	Mo so tiet kiem TKPL-1796361726148 (Tiết Kiệm Phát Lộc)	2026-12-04 05:22:06.6058+00	2026-12-04 05:22:07.473412+00	1	40000000	\N
6a2b9b19-65f2-4131-baa2-b34d4aa88a55	TXN_3D628F52-2C8	a9d85907-f1a4-4935-ae6a-4edd6298d2de	22222222-2222-2222-2222-222222222222	48e206f3-9b4a-492b-9afe-b089b27ee83c	b0b00000-0000-0000-0000-000000000002	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-b0b00000-0000-0000-0000-000000000002-1796309988908196	\N	Chuyen tien	2026-12-03 15:03:04.463549+00	2026-12-03 15:03:04.500281+00	2	210499995	405600005
c9eaf16d-09ef-4e72-82b1-23bbf735a111	EXTD_37E64223-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	999999999999	0	VND	SAVINGS_DEPOSIT	FAILED	idem:sav:open:d4444444-4444-4444-4444-444444444444:8646ce23-8526-4d7b-a1ec-c452877333f3	Số tiền vượt hạn mức tối đa mỗi giao dịch (100000000 VND)	Mo so tiet kiem TKPL-1796361728315 (Tiết Kiệm Phát Lộc)	2026-12-04 05:22:08.333796+00	2026-12-04 05:22:08.367702+00	1	\N	\N
25e05e71-f807-4970-ba5d-76d8bee9df19	TXN_7F5228E2-057	a9d85907-f1a4-4935-ae6a-4edd6298d2de	36e8a5fd-09b2-4398-b27f-cc6448b6036f	48e206f3-9b4a-492b-9afe-b089b27ee83c	a918bf01-fd79-49f0-b8fc-3b0967e12112	20000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-a918bf01-fd79-49f0-b8fc-3b0967e12112-1796318537205135	\N	Chuyen tien	2026-12-03 17:22:44.80151+00	2026-12-03 17:22:45.96345+00	2	190499995	40000000
88490ae6-874e-42ae-b91b-2897167ac787	EXTC_73C1DB65-0	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796361725	\N	Rut goc tung phan so tiet kiem TKPL-1796361726148	2026-12-04 05:22:08.49459+00	2026-12-04 05:22:08.544974+00	1	\N	43000016
9dfed05f-2a6d-4ca5-934f-b7050d77536c	TXN_031F1211-ED0	a9d85907-f1a4-4935-ae6a-4edd6298d2de	36e8a5fd-09b2-4398-b27f-cc6448b6036f	48e206f3-9b4a-492b-9afe-b089b27ee83c	a918bf01-fd79-49f0-b8fc-3b0967e12112	2000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-a918bf01-fd79-49f0-b8fc-3b0967e12112-1796318867374296	\N	Chuyen tien	2026-12-03 17:28:14.125159+00	2026-12-03 17:28:14.154307+00	2	188499995	42000000
6a17ec83-31ad-44c9-b5cd-9f7088d92c5f	EXTC_C83E8604-9	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796361725	\N	Tat toan so tiet kiem TKPL-1796361726148	2026-12-04 05:22:08.8539+00	2026-12-04 05:22:08.889652+00	1	\N	50000054
dd7f8836-4a6e-419c-8240-4216fec61ba3	TXN_B9B72DE2-515	a9d85907-f1a4-4935-ae6a-4edd6298d2de	36e8a5fd-09b2-4398-b27f-cc6448b6036f	48e206f3-9b4a-492b-9afe-b089b27ee83c	a918bf01-fd79-49f0-b8fc-3b0967e12112	2000000	0	VND	TRANSFER	SUCCESS	MOBILE-48e206f3-9b4a-492b-9afe-b089b27ee83c-a918bf01-fd79-49f0-b8fc-3b0967e12112-1796320214822694	\N	Chuyen tien SenBank	2026-12-03 17:50:39.353728+00	2026-12-03 17:50:39.437014+00	2	186499995	44000000
6e640267-5be3-495f-a0c7-6b2568cfc837	EXTD_3E20A130-B	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796361729	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 05:22:09.941278+00	2026-12-04 05:22:09.973147+00	1	47335000	\N
0a5389b5-9d97-4042-957e-3996ccee3eb7	EXTC_EFA5B752-6	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:4675903d-afd8-4678-ac43-3efe4a9f13a0	\N	Hoàn tiền lệnh SWIFT MT103-MX8JE5OB-JLRZG: E2E reject auto-refund verification	2026-12-04 05:22:12.43065+00	2026-12-04 05:22:12.448011+00	1	\N	50000000
d939b0a1-1767-477b-8a1d-6a202b45f68e	EXTD_BF75F96D-E	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796361729	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 05:22:12.613529+00	2026-12-04 05:22:12.62983+00	1	48607500	\N
0c499f4a-6ecb-46d3-ace6-2020f38a32af	EXTC_602C9981-8	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:4c34e0c7-ee1d-42d7-b858-6c7a7f052693	\N	Hoàn tiền lệnh SWIFT MT103-MX8JE7RH-RFI6V: Clean up PEP E2E transfer	2026-12-04 05:22:13.944093+00	2026-12-04 05:22:13.968532+00	1	\N	50000000
38408074-fe23-47af-b6c2-39d74a0e1a7e	EXTD_C07E43F8-2	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796361729	\N	Dat ve may bay VN-1823	2026-12-04 05:22:18.173635+00	2026-12-04 05:22:18.198536+00	1	49055000	\N
8548e072-e63d-4003-b9b6-8e6bce9359c2	EXTC_BEBFDAF1-6	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-E95056904F	\N	Hoàn tiền tự động đơn FLT-E95056904F do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 05:22:18.537535+00	2026-12-04 05:22:18.55719+00	1	\N	50000000
747894f3-e312-455f-b158-c6b0b5b8ee15	EXTD_FA7259C6-2	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	70000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-data-1796361729	\N	Mua ST70K cho 0912345678	2026-12-04 05:22:18.70945+00	2026-12-04 05:22:18.729138+00	1	49930000	\N
9e1ce6e1-9761-47b4-bec3-d6af16641304	EXTD_04D78B0D-A	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	50000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-topup-1796361729	\N	Mua TOPUP-50K cho 0912345678	2026-12-04 05:22:18.888708+00	2026-12-04 05:22:18.917468+00	1	49880000	\N
e9bc8c63-b24f-4463-a2b8-aff030335e7a	EXTD_38A9EB9E-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	100000	0	VND	VAS_GAMECARD	SUCCESS	debit:e2e-game-1796361729	\N	Mua the game GARENA-100K	2026-12-04 05:22:19.018398+00	2026-12-04 05:22:19.035503+00	1	49780000	\N
cae81c18-7daa-4ca9-93f9-be8138f79967	EXTD_27EDA20B-F	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796362254	\N	Mo so tiet kiem TKPL-1796362255852 (Tiết Kiệm Phát Lộc)	2026-12-04 05:30:56.171633+00	2026-12-04 05:30:56.632104+00	1	40000000	\N
5ba9bf61-6647-4169-b91a-79468b5c4ff8	EXTD_529EF5FA-8	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	999999999999	0	VND	SAVINGS_DEPOSIT	FAILED	idem:sav:open:d4444444-4444-4444-4444-444444444444:8e3a042d-8dad-48a7-9faa-8bc293caaf0d	Số tiền vượt hạn mức tối đa mỗi giao dịch (100000000 VND)	Mo so tiet kiem TKPL-1796362257782 (Tiết Kiệm Phát Lộc)	2026-12-04 05:30:57.800003+00	2026-12-04 05:30:57.910517+00	1	\N	\N
ca4f52df-64e9-4a9a-a77d-501538ba975d	EXTC_3528A574-B	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796362254	\N	Rut goc tung phan so tiet kiem TKPL-1796362255852	2026-12-04 05:30:58.257279+00	2026-12-04 05:30:58.377834+00	1	\N	43000016
3a3fde47-4ac9-4a2e-bb70-186d5b51b7ed	EXTD_768C2E7B-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796321972	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:19:32.731495+00	2026-12-03 18:19:32.752644+00	1	47335000	\N
9fb936ae-111a-4c07-97d9-d675050d6709	EXTC_DF36F939-3	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:61f76abb-0f1f-4636-a101-bdd8e0c27a40	\N	Hoàn tiền lệnh SWIFT MT103-MX7VQ0V5-8VYQT: E2E reject auto-refund verification	2026-12-03 18:19:33.572854+00	2026-12-03 18:19:33.599515+00	1	\N	50000000
e4f21875-6aed-4377-bea4-5bf7f542e0f6	EXTC_68E8AF73-6	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796362254	\N	Tat toan so tiet kiem TKPL-1796362255852	2026-12-04 05:30:59.231912+00	2026-12-04 05:30:59.333539+00	1	\N	50000054
a1f55dd7-b9b2-49fc-bcdc-bf11238f1149	EXTD_76AFCC38-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796321997	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:19:57.667623+00	2026-12-03 18:19:57.685668+00	1	47335000	\N
b4d0b012-4991-4d60-a9ca-3e5375859b71	EXTC_627A1356-0	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:06605cba-9d3e-46b1-9a07-404ef4cc9932	\N	Hoàn tiền lệnh SWIFT MT103-MX7VQK3R-6TMFH: E2E reject auto-refund verification	2026-12-03 18:19:58.492683+00	2026-12-03 18:19:58.512021+00	1	\N	50000000
c968864c-e9fb-41a5-8571-55d4abfe8abb	EXTD_DE5938D4-4	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796322012	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:20:13.380819+00	2026-12-03 18:20:13.394773+00	1	47335000	\N
c6320fc1-4893-45ff-a58e-2891880c96b6	EXTC_C1CC3BDB-5	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:12464918-7593-42ba-8966-14a6cde65f34	\N	Hoàn tiền lệnh SWIFT MT103-MX7VQW8F-BOHSG: E2E reject auto-refund verification	2026-12-03 18:20:13.998873+00	2026-12-03 18:20:14.016667+00	1	\N	50000000
194b2304-2dac-4ec5-8de3-cb2422ef4428	EXTD_750B4C76-D	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796322023	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:20:23.531433+00	2026-12-03 18:20:23.547557+00	1	47335000	\N
007ad1aa-7db1-4ed7-8ff5-bc0bd014835e	EXTC_6AC8FF59-D	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:5b320c98-a42e-4f2c-b280-925822fab1cc	\N	Hoàn tiền lệnh SWIFT MT103-MX7VR42F-5LED0: E2E reject auto-refund verification	2026-12-03 18:20:24.29436+00	2026-12-03 18:20:24.312566+00	1	\N	50000000
30e9ce53-14c0-4851-9eae-66c5102402f2	EXTD_055AF3C0-B	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796322035	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:20:36.009867+00	2026-12-03 18:20:36.025281+00	1	47335000	\N
5f02d8d8-e2a2-4b73-bf26-d9c6f520872a	EXTC_E7E8765D-9	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:d201ec97-48f1-48db-99e4-87ba255da3a9	\N	Hoàn tiền lệnh SWIFT MT103-MX7VRDP2-AL6XA: E2E reject auto-refund verification	2026-12-03 18:20:36.721855+00	2026-12-03 18:20:36.738022+00	1	\N	50000000
1e4e734f-37a1-4a6f-928e-97d3ffe29eec	EXTD_ACBDCED9-1	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796322035	\N	Dat ve may bay VN-1823	2026-12-03 18:20:39.375963+00	2026-12-03 18:20:39.391168+00	1	49055000	\N
0fed6546-61f9-4df3-bac2-3572281ae03c	EXTC_71DAD5DA-7	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-9AE03316A8	\N	Hoàn tiền tự động đơn FLT-9AE03316A8 do đối tác IMEDIA_FLIGHT thất bại	2026-12-03 18:20:39.63609+00	2026-12-03 18:20:39.649711+00	1	\N	50000000
5e35cf70-9251-4f73-b089-93af665475a6	EXTD_9CAE790D-6	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796322665	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-03 18:31:06.670458+00	2026-12-03 18:31:06.808974+00	1	47335000	\N
9d9e156f-0e7f-436a-b58c-b138204a4c77	EXTC_EA0E43FF-3	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:3c98f4c5-de4b-4b70-ae6a-dc4f4e3bb3e8	\N	Hoàn tiền lệnh SWIFT MT103-MX7W4VMF-3ZU80: E2E reject auto-refund verification	2026-12-03 18:31:08.500844+00	2026-12-03 18:31:08.534192+00	1	\N	50000000
cefcbd4e-d295-4e51-90ce-04a8a12fdb35	EXTD_152591E7-8	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796322665	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-03 18:31:08.714199+00	2026-12-03 18:31:08.742204+00	1	48607500	\N
4a8d2ce7-2d41-40d4-bd7b-4bb31d3e14e1	EXTC_F95C2870-7	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:cd4e03b5-edca-484b-b684-4d9b86b8010a	\N	Hoàn tiền lệnh SWIFT MT103-MX7W4XVA-KITE5: Clean up PEP E2E transfer	2026-12-03 18:31:09.670447+00	2026-12-03 18:31:09.693282+00	1	\N	50000000
b1ffe884-5138-4578-afdc-dd7b74ead7de	EXTD_FF2A922F-C	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796322665	\N	Dat ve may bay VN-1823	2026-12-03 18:31:12.449342+00	2026-12-03 18:31:12.467252+00	1	49055000	\N
56d06ffe-fb8b-44e3-8134-879ac5fb4e31	EXTC_B082D8FA-8	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-E44FA1D4F2	\N	Hoàn tiền tự động đơn FLT-E44FA1D4F2 do đối tác IMEDIA_FLIGHT thất bại	2026-12-03 18:31:12.743305+00	2026-12-03 18:31:12.763031+00	1	\N	50000000
70f889a8-d570-44e3-9e7f-5c6eb4433f32	EXTD_5A9E466E-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796358977	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 04:36:19.507127+00	2026-12-04 04:36:22.033947+00	1	47335000	\N
36cdd826-57c4-46d5-aaf0-199fa0f207d1	EXTC_714399ED-5	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:e7f15ca0-9339-4684-b2f7-dfc66f03d341	\N	Hoàn tiền lệnh SWIFT MT103-MX8HR6FP-E2486: E2E reject auto-refund verification	2026-12-04 04:36:25.9849+00	2026-12-04 04:36:26.046716+00	1	\N	50000000
b1edcc55-3b00-4e81-8851-ae774ee72e4f	EXTD_4BFD815A-E	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796358977	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 04:36:26.297315+00	2026-12-04 04:36:26.321022+00	1	48607500	\N
a5af796d-8d26-41cd-a411-c0ff763f4fea	EXTC_6130CCF5-5	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:1683c532-8801-44d8-9a93-cd5a34bae118	\N	Hoàn tiền lệnh SWIFT MT103-MX8HRCNO-C5FLA: Clean up PEP E2E transfer	2026-12-04 04:36:27.884562+00	2026-12-04 04:36:27.929317+00	1	\N	50000000
f8e39125-44ff-4d39-90d8-4f724ced4a87	EXTD_F7C435A9-2	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796362260	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 05:31:05.285056+00	2026-12-04 05:31:05.395064+00	1	47335000	\N
834da544-6cf3-4179-8258-b1902e31e874	EXTD_7B7BBB0A-3	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796358977	\N	Dat ve may bay VN-1823	2026-12-04 04:36:33.507448+00	2026-12-04 04:36:33.545659+00	1	49055000	\N
a3ce3644-bc18-452d-a90d-a23dc9ef359b	EXTC_0D4A4C3E-9	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-8F811E71DB	\N	Hoàn tiền tự động đơn FLT-8F811E71DB do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 04:36:33.96691+00	2026-12-04 04:36:33.997983+00	1	\N	50000000
ea78fe7a-901c-42e5-9c90-91110b8f3d7a	EXTD_A9294806-4	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796359832	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 04:50:33.789153+00	2026-12-04 04:50:33.826762+00	1	47335000	\N
6102a13d-dc6b-4387-bbdf-341228a3bf39	EXTC_BB2DC4E6-2	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:24a7d148-ec40-4d28-82af-6df963ef3e92	\N	Hoàn tiền lệnh SWIFT MT103-MX8I9IJ3-5M5ZE: E2E reject auto-refund verification	2026-12-04 04:50:37.754266+00	2026-12-04 04:50:37.785585+00	1	\N	50000000
7b4637a1-d9f2-4f69-b25e-10218ae1cc71	EXTD_DB6DA780-9	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796359832	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 04:50:38.013577+00	2026-12-04 04:50:38.038107+00	1	48607500	\N
2df1ba01-1bec-4689-91a6-428b469a4d5a	EXTC_B95D1A02-F	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:a766fe7a-d147-4fde-bd19-84b1214b6258	\N	Hoàn tiền lệnh SWIFT MT103-MX8I9LUS-9SVT4: Clean up PEP E2E transfer	2026-12-04 04:50:39.697189+00	2026-12-04 04:50:39.731721+00	1	\N	50000000
20f04279-60ab-4a08-8099-9287ab728800	EXTD_920AB51E-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796359832	\N	Dat ve may bay VN-1823	2026-12-04 04:50:46.886011+00	2026-12-04 04:50:46.952457+00	1	49055000	\N
2f63b873-76d0-4125-b5a6-01945c5c7bea	EXTC_3698A4D2-8	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-A39B97DCA6	\N	Hoàn tiền tự động đơn FLT-A39B97DCA6 do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 04:50:47.570809+00	2026-12-04 04:50:47.61017+00	1	\N	50000000
5ed2d7d2-511b-4eec-af87-eb31c107dfad	EXTD_A386EC28-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796359874	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 04:51:15.435341+00	2026-12-04 04:51:15.478536+00	1	47335000	\N
aef702a0-9c16-472b-9c0c-254e989e7045	EXTC_5411E611-E	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:2f1c4716-e123-41b3-b20d-59247b7f2785	\N	Hoàn tiền lệnh SWIFT MT103-MX8IAERP-2R5VC: E2E reject auto-refund verification	2026-12-04 04:51:20.65315+00	2026-12-04 04:51:20.684959+00	1	\N	50000000
119038cf-7f71-416f-92a4-9c65d51d61cb	EXTD_55155EF5-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796359874	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 04:51:20.920411+00	2026-12-04 04:51:21.025939+00	1	48607500	\N
328bca36-a098-4330-a65a-9568b75869b6	EXTC_741F6347-E	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:8485e3f9-e735-4f96-b78e-018e87aad58b	\N	Hoàn tiền lệnh SWIFT MT103-MX8IAIZ4-4DQ3V: Clean up PEP E2E transfer	2026-12-04 04:51:24.770893+00	2026-12-04 04:51:24.811343+00	1	\N	50000000
c1a67e0a-9ab8-4d20-ba98-5f17e92902a3	EXTD_31C81403-A	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796359874	\N	Dat ve may bay VN-1823	2026-12-04 04:51:31.80085+00	2026-12-04 04:51:31.941072+00	1	49055000	\N
03f2422b-19bf-4465-be46-bb0cc451343b	EXTC_978D3C30-4	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-B426BBD45F	\N	Hoàn tiền tự động đơn FLT-B426BBD45F do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 04:51:34.591195+00	2026-12-04 04:51:35.022813+00	1	\N	50000000
123fdf09-df98-4a07-8e4c-379dee417e1a	EXTD_BF066D16-9	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796360295	\N	Mo so tiet kiem TKPL-1796360295900 (Tiết Kiệm Phát Lộc)	2026-12-04 04:58:15.971809+00	2026-12-04 04:58:15.997823+00	1	40000000	\N
4ca8a694-1b84-4b99-ac70-e2bab8953103	EXTC_1606DCDA-3	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796360295	\N	Rut goc tung phan so tiet kiem TKPL-1796360295900	2026-12-04 04:58:16.322274+00	2026-12-04 04:58:16.342798+00	1	\N	43000016
3b20c3f0-fe5f-4865-9246-9d25d67a3879	EXTC_4E0D1243-7	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796360295	\N	Tat toan so tiet kiem TKPL-1796360295900	2026-12-04 04:58:16.649517+00	2026-12-04 04:58:16.672814+00	1	\N	50000054
3b2ea04f-2475-47d4-89c7-aecd1de36900	EXTD_9CD095A9-F	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796360450	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 05:00:50.800689+00	2026-12-04 05:00:50.83779+00	1	47335000	\N
a68d508b-a8f9-4e70-8479-babcfe6a8266	EXTC_37DFBB41-C	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:aa0ff091-9fd9-41e8-a462-2f6db1abfafb	\N	Hoàn tiền lệnh SWIFT MT103-MX8IMQPI-0HNCF: E2E reject auto-refund verification	2026-12-04 05:00:52.86527+00	2026-12-04 05:00:52.899459+00	1	\N	50000000
f79fae93-2285-48ab-be40-52caaefb7266	EXTD_3F6FA609-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796360450	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 05:00:53.063665+00	2026-12-04 05:00:53.082602+00	1	48607500	\N
1e94c36e-c898-4e06-8c66-4f1b50d5c122	EXTC_53C4C94D-C	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:ffa3d791-7c75-4cc2-b01c-c6735d2c1964	\N	Hoàn tiền lệnh SWIFT MT103-MX8IMSGN-OORK1: Clean up PEP E2E transfer	2026-12-04 05:00:54.043408+00	2026-12-04 05:00:54.063643+00	1	\N	50000000
3049d81f-a538-424d-9db8-fe9c2dfeb7ce	EXTD_409D2245-C	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796360450	\N	Dat ve may bay VN-1823	2026-12-04 05:00:57.410426+00	2026-12-04 05:00:57.436522+00	1	49055000	\N
671c6d68-57e9-4a8a-b3c5-0f57e6b065a9	EXTC_315220AE-2	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-BB1FA092C7	\N	Hoàn tiền tự động đơn FLT-BB1FA092C7 do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 05:00:57.807759+00	2026-12-04 05:00:57.830045+00	1	\N	50000000
344a3e5a-cd5e-47d3-ab2a-244cf3a72dac	EXTD_8735E96F-6	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	70000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-data-1796360450	\N	Mua ST70K cho 0912345678	2026-12-04 05:00:57.97961+00	2026-12-04 05:00:58.003485+00	1	49930000	\N
25e9f842-6a95-477f-a881-ba9aef00e2da	EXTC_D1FFFAF4-E	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:1fe8b2f1-14b4-4bc9-86cf-48ad94bd545f	\N	Hoàn tiền lệnh SWIFT MT103-MX8JPMOP-IAMSM: E2E reject auto-refund verification	2026-12-04 05:31:47.237506+00	2026-12-04 05:31:47.452681+00	1	\N	50000000
ad770a83-610d-4078-8af5-12be98c791b9	EXTD_D7ACE83F-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	50000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-topup-1796360450	\N	Mua TOPUP-50K cho 0912345678	2026-12-04 05:00:58.171667+00	2026-12-04 05:00:58.198202+00	1	49880000	\N
01ec14bb-c19d-491c-86cd-5165dffa3df8	EXTD_42EAC16D-3	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	100000	0	VND	VAS_GAMECARD	SUCCESS	debit:e2e-game-1796360450	\N	Mua the game GARENA-100K	2026-12-04 05:00:58.434159+00	2026-12-04 05:00:58.475026+00	1	49780000	\N
c01d7925-c1a0-43b0-baea-93be062d6c88	EXTD_3BF8ADEF-F	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796362260	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 05:31:50.103951+00	2026-12-04 05:31:50.19883+00	1	48607500	\N
add4e903-e1b4-4257-8651-4604b72f1499	EXTD_90DA9B7A-B	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796360508	\N	Mo so tiet kiem TKPL-1796360509077 (Tiết Kiệm Phát Lộc)	2026-12-04 05:01:49.099927+00	2026-12-04 05:01:49.136607+00	1	40000000	\N
c264949b-2242-4689-9f9b-43ff331acb53	EXTC_CB85E78D-F	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796360508	\N	Rut goc tung phan so tiet kiem TKPL-1796360509077	2026-12-04 05:01:49.512981+00	2026-12-04 05:01:49.542843+00	1	\N	43000016
ed0a926c-1fae-469d-8c62-a0af11c4c70f	EXTD_D5860934-2	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796362315	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 05:31:56.116159+00	2026-12-04 05:31:56.139106+00	1	47335000	\N
a5dcf5e8-e2ed-4130-9a36-720aff34818d	EXTC_6E79BCF0-4	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796360508	\N	Tat toan so tiet kiem TKPL-1796360509077	2026-12-04 05:01:49.820305+00	2026-12-04 05:01:49.864897+00	1	\N	50000054
b00bd721-ca33-4bca-b127-69f7a7f0efa7	EXTD_401F6E83-C	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796360510	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 05:01:51.550083+00	2026-12-04 05:01:51.577116+00	1	47335000	\N
0299746d-5431-4a09-bbac-891e1935a4dd	EXTC_E59B91FF-8	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:65962518-e977-46b6-8ef3-d288433a6d53	\N	Hoàn tiền lệnh SWIFT MT103-MX8JQQ0K-011U0: E2E reject auto-refund verification	2026-12-04 05:32:00.317662+00	2026-12-04 05:32:00.408709+00	1	\N	50000000
76359619-a986-471e-86bf-69e3b51c9f79	EXTC_D8AF9110-D	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:eaad9c69-b532-475b-96dd-edf282d5ee13	\N	Hoàn tiền lệnh SWIFT MT103-MX8IO1LG-EJUSA: E2E reject auto-refund verification	2026-12-04 05:01:53.633693+00	2026-12-04 05:01:53.652322+00	1	\N	50000000
0cda8077-1fb3-458e-8a02-87f265dc0c1f	EXTD_1361C7FC-0	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796360510	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 05:01:53.794288+00	2026-12-04 05:01:53.813687+00	1	48607500	\N
193c0982-00ea-400d-904e-7d22c110f61f	EXTD_D1DC82E6-9	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796362315	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 05:32:00.82511+00	2026-12-04 05:32:00.85883+00	1	48607500	\N
82c9a97e-711a-41ea-bb01-106985d71836	EXTC_B6794E61-5	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:7d5dff13-33c5-4c81-a154-0b228da86d54	\N	Hoàn tiền lệnh SWIFT MT103-MX8IO3BX-58WD5: Clean up PEP E2E transfer	2026-12-04 05:01:54.678969+00	2026-12-04 05:01:54.693049+00	1	\N	50000000
2d7654b8-c255-4e1d-8592-6fcd3ced4dca	EXTD_A82D3CD3-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796360510	\N	Dat ve may bay VN-1823	2026-12-04 05:01:57.506595+00	2026-12-04 05:01:57.520939+00	1	49055000	\N
61444234-176a-4d14-b511-b378a112222e	EXTC_9FFFB669-7	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:1c0b3583-68c6-4ac7-b81e-a0f4a6cb99eb	\N	Hoàn tiền lệnh SWIFT MT103-MX8JQTJP-R4ZSW: Clean up PEP E2E transfer	2026-12-04 05:32:03.018476+00	2026-12-04 05:32:03.07361+00	1	\N	50000000
95f8cf4c-540a-485d-b55f-8416022fb474	EXTC_613B3A2D-D	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-05A6B2BD01	\N	Hoàn tiền tự động đơn FLT-05A6B2BD01 do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 05:01:57.847581+00	2026-12-04 05:01:57.866123+00	1	\N	50000000
bd69a54a-4ebd-4acf-b313-e6d86313b0f4	EXTD_0A427818-9	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	70000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-data-1796360510	\N	Mua ST70K cho 0912345678	2026-12-04 05:01:58.030972+00	2026-12-04 05:01:58.047546+00	1	49930000	\N
3cd18a20-d73b-4a98-b6f9-af72a1041a5e	EXTD_C4BAE496-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796362315	\N	Dat ve may bay VN-1823	2026-12-04 05:32:16.263085+00	2026-12-04 05:32:16.300258+00	1	49055000	\N
198ab8fa-8291-4251-9581-c038b6ba06f7	EXTD_C8F25035-0	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	50000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-topup-1796360510	\N	Mua TOPUP-50K cho 0912345678	2026-12-04 05:01:58.154435+00	2026-12-04 05:01:58.171256+00	1	49880000	\N
ca522c7e-57fb-4d2d-ae87-de9fa2d95d48	EXTD_A356208F-8	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	100000	0	VND	VAS_GAMECARD	SUCCESS	debit:e2e-game-1796360510	\N	Mua the game GARENA-100K	2026-12-04 05:01:58.271815+00	2026-12-04 05:01:58.291737+00	1	49780000	\N
b8bf6bc7-397b-43ee-ba43-0076d20ca873	EXTC_A8A28F07-E	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-F47AC4F150	\N	Hoàn tiền tự động đơn FLT-F47AC4F150 do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 05:32:17.647256+00	2026-12-04 05:32:17.767758+00	1	\N	50000000
e796ca0f-338f-4f4d-9134-a1f10185297c	EXTD_B0014641-6	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	70000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-data-1796362315	\N	Mua ST70K cho 0912345678	2026-12-04 05:32:18.404686+00	2026-12-04 05:32:18.463442+00	1	49930000	\N
8ae7f0cb-c70e-4274-946e-c4db6b002076	EXTC_499B290C-7	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:e38d0185-1b8a-4df4-b015-7696fae68328	\N	Hoàn tiền lệnh SWIFT MT103-MX8JUH2R-GBGTN: Clean up PEP E2E transfer	2026-12-04 05:34:53.548924+00	2026-12-04 05:34:53.588637+00	1	\N	50000000
797bc92f-8c6c-4de6-9df2-f812ecea907f	EXTD_764D1F2A-3	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796362487	\N	Dat ve may bay VN-1823	2026-12-04 05:35:00.730048+00	2026-12-04 05:35:00.747051+00	1	49055000	\N
4695407a-4330-41f9-8606-4442fc7563b7	EXTC_A7103670-4	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-DC4D233311	\N	Hoàn tiền tự động đơn FLT-DC4D233311 do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 05:35:01.256561+00	2026-12-04 05:35:01.276336+00	1	\N	50000000
8b48fd5d-96ac-4eee-b1f6-f6f016c1c757	EXTD_03E0F52D-8	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	50000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-topup-1796362487	\N	Mua TOPUP-50K cho 0912345678	2026-12-04 05:35:01.592664+00	2026-12-04 05:35:01.614815+00	1	49880000	\N
9e96c974-2dc0-4c25-9c8c-1116ecd479aa	EXTD_22AF8FAB-7	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	100000	0	VND	VAS_GAMECARD	SUCCESS	debit:e2e-game-1796362487	\N	Mua the game GARENA-100K	2026-12-04 05:35:01.757263+00	2026-12-04 05:35:01.77821+00	1	49780000	\N
c1965bab-dc3b-4b52-b359-3cae82b25fb9	TXN_62585E3E-2B5	36e8a5fd-09b2-4398-b27f-cc6448b6036f	a9d85907-f1a4-4935-ae6a-4edd6298d2de	a918bf01-fd79-49f0-b8fc-3b0967e12112	48e206f3-9b4a-492b-9afe-b089b27ee83c	2000000	0	VND	TRANSFER	SUCCESS	MOBILE-a918bf01-fd79-49f0-b8fc-3b0967e12112-48e206f3-9b4a-492b-9afe-b089b27ee83c-1796362693224648	\N	Chuyen tien	2026-12-04 05:38:12.833678+00	2026-12-04 05:38:12.862469+00	2	42000000	188499995
8b0b8de9-8583-4aac-983d-aa70e747aa32	EXTD_C206796A-3	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	70000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-data-1796362487	\N	Mua ST70K cho 0912345678	2026-12-04 05:35:01.456209+00	2026-12-04 05:35:01.474443+00	1	49930000	\N
34afd391-fb9c-4cb7-8153-a92b91c406c4	EXTD_D4BD52C7-6	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796364921	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 06:15:25.208072+00	2026-12-04 06:15:26.598497+00	1	37335000	\N
5814da1e-9adb-436d-a51c-389f41cbfc38	EXTD_CB91A06D-D	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796364922	\N	Mo so tiet kiem TKPL-1796364924423 (Tiết Kiệm Phát Lộc)	2026-12-04 06:15:24.846503+00	2026-12-04 06:15:26.601492+00	1	40000000	\N
c0000000-0000-0000-0000-000000000001	TX_E2E_REAL_500K_001	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222222	a11ce000-0000-0000-0000-000000000001	b0b00000-0000-0000-0000-000000000002	500000	0	VND	P2P_TRANSFER	COMPLETED	idem_tx_500k_20261018_001	\N	Real E2E Transfer 500,000 VND from Alice to Bob	2026-12-04 06:15:58.211244+00	2026-12-04 06:15:58.211244+00	0	\N	\N
ace29003-b06c-44ed-aef8-a9e9b1fae741	LND_57A1F6FC-0	\N	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	15000000	0	VND	LOAN_DISBURSEMENT	SUCCESS	idem:loan:disb:LN-1796364975623-517	\N	Giải ngân khoản vay LN-1796364975623-517	2026-12-04 06:16:16.225314+00	2026-12-04 06:16:16.645433+00	1	\N	20000000
e5eb586e-ceb5-4727-9e87-918627b5d6f1	LNR_98209768-4	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	2680000	0	VND	LOAN_REPAYMENT	SUCCESS	idem:loan:repay:LN-1796364975623-517_T1	\N	Thanh toán kỳ nợ số 1 hợp đồng LN-1796364975623-517	2026-12-04 06:16:17.106897+00	2026-12-04 06:16:17.152476+00	1	17320000	\N
ef8f2f76-f64e-491a-a8ba-06369f192926	LNR_6EDC65E4-5	33333333-3333-3333-3333-333333333333	\N	c3333333-3333-3333-3333-333333333333	\N	12625000	125000	VND	LOAN_EARLY_SETTLEMENT	SUCCESS	idem:loan:settle:LN-1796364975623-517	\N	Tất toán trước hạn hợp đồng vay LN-1796364975623-517 (Phí tất toán sớm 1%)	2026-12-04 06:16:17.509858+00	2026-12-04 06:16:17.533257+00	1	4695000	\N
b6ca84da-c109-40ea-9ac1-bc6a17dd72b1	EXTD_5CE264CD-D	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	2665000	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-swift-1796364977	\N	SWIFT 100.00 USD toi NGUYEN VAN NAM (DEUTDEFF)	2026-12-04 06:16:18.674984+00	2026-12-04 06:16:18.706934+00	1	47335000	\N
916843b0-c38e-4947-a078-0e86d524e474	EXTC_39A887E1-B	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	2665000	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:ac292e3b-f815-4b00-8f38-82990b64c7e2	\N	Hoàn tiền lệnh SWIFT MT103-MX8LBSGG-YURYH: E2E reject auto-refund verification	2026-12-04 06:16:21.66781+00	2026-12-04 06:16:21.685322+00	1	\N	50000000
49a69183-a0a8-4c96-ab63-a29ee9d24264	EXTD_4F23840A-4	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	1392500	120000	VND	SWIFT_TRANSFER	SUCCESS	debit:e2e-pep-1796364977	\N	SWIFT 50.00 USD toi ALEXEI VOLKOV (SABRRUMM)	2026-12-04 06:16:21.883341+00	2026-12-04 06:16:21.907971+00	1	48607500	\N
5ae75c72-cfca-40ac-a7fc-8c10d0a13c72	EXTC_46CB54A4-8	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	1392500	0	VND	SWIFT_REFUND	SUCCESS	swift-refund:18b76587-175b-426f-8400-02608756638d	\N	Hoàn tiền lệnh SWIFT MT103-MX8LBUWR-N3RK0: Clean up PEP E2E transfer	2026-12-04 06:16:23.028813+00	2026-12-04 06:16:23.049695+00	1	\N	50000000
198aa864-49d9-4b4b-a863-b458173d9c21	EXTD_B7BA877E-1	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	945000	0	VND	VAS_FLIGHT	SUCCESS	debit:e2e-flt-1796364977	\N	Dat ve may bay VN-1823	2026-12-04 06:16:26.472775+00	2026-12-04 06:16:26.498761+00	1	49055000	\N
8d907a54-f0f3-489f-80b1-2f2aac3ab9f9	EXTC_A65B2B97-9	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	945000	0	VND	VAS_REFUND	SUCCESS	vas-refund:FLT-0478FCF46D	\N	Hoàn tiền tự động đơn FLT-0478FCF46D do đối tác IMEDIA_FLIGHT thất bại	2026-12-04 06:16:26.990364+00	2026-12-04 06:16:27.01513+00	1	\N	50000000
4d7241d6-52ad-4c46-b6b1-facae89f8ad7	EXTD_4E8C00F0-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	70000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-data-1796364977	\N	Mua ST70K cho 0912345678	2026-12-04 06:16:27.230784+00	2026-12-04 06:16:27.259977+00	1	49930000	\N
795e015a-a7c5-44da-9903-6eda32d4e330	EXTD_3BCB4473-D	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	50000	0	VND	VAS_TELCO	SUCCESS	debit:e2e-topup-1796364977	\N	Mua TOPUP-50K cho 0912345678	2026-12-04 06:16:27.449432+00	2026-12-04 06:16:27.47847+00	1	49880000	\N
46151022-b768-464f-bdd5-8a6b16202a02	EXTD_84AAD7E7-5	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	100000	0	VND	VAS_GAMECARD	SUCCESS	debit:e2e-game-1796364977	\N	Mua the game GARENA-100K	2026-12-04 06:16:27.643197+00	2026-12-04 06:16:27.673279+00	1	49780000	\N
73a176f2-77ef-4fe2-8aaa-d92eb0482277	EXTD_1075DCE7-1	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	10000000	0	VND	SAVINGS_DEPOSIT	SUCCESS	e2e-sav-open-1796364988	\N	Mo so tiet kiem TKPL-1796364989267 (Tiết Kiệm Phát Lộc)	2026-12-04 06:16:29.277589+00	2026-12-04 06:16:29.299937+00	1	40000000	\N
991bbfb6-1576-4b09-910f-59cd61626a83	EXTD_4998C525-F	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	\N	999999999999	0	VND	SAVINGS_DEPOSIT	FAILED	idem:sav:open:d4444444-4444-4444-4444-444444444444:4bf6ea00-f79b-4081-9c6c-5e4e6ab0c7bf	Số tiền vượt hạn mức tối đa mỗi giao dịch (100000000 VND)	Mo so tiet kiem TKPL-1796364989776 (Tiết Kiệm Phát Lộc)	2026-12-04 06:16:29.787029+00	2026-12-04 06:16:29.815451+00	1	\N	\N
a8b07f42-c0cb-4ff4-8f8d-e411fd4b3cd8	EXTC_7589092F-8	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	3000016	0	VND	SAVINGS_PARTIAL_WITHDRAW	SUCCESS	e2e-sav-wdp-1796364988	\N	Rut goc tung phan so tiet kiem TKPL-1796364989267	2026-12-04 06:16:29.92505+00	2026-12-04 06:16:29.949542+00	1	\N	43000016
df56a5f7-c9d5-4ff1-9057-4bf4e4b03059	EXTC_5F632599-7	\N	44444444-4444-4444-4444-444444444444	\N	d4444444-4444-4444-4444-444444444444	7000038	0	VND	SAVINGS_SETTLE	SUCCESS	e2e-sav-settle-1796364988	\N	Tat toan so tiet kiem TKPL-1796364989267	2026-12-04 06:16:30.464981+00	2026-12-04 06:16:30.500421+00	1	\N	50000054
a9e3bd8d-064d-4110-9ee5-a8abff2d3b67	DEP-1796370299266-971	\N	70bfa254-2482-4536-bb22-27ade7be7690	\N	a6a81609-fbc3-4f47-a060-ea377e164413	200000000	0	VND	CASH_DEPOSIT	SUCCESS	dep_fe_1796370299141_4287	\N	Nạp tiền mặt tại quầy BR_Q1 - NGUYEN THANH NAM	2026-12-04 07:45:06.337346+00	2026-12-04 07:45:06.337417+00	0	\N	200000000
\.


--
-- Name: deposit_limits_id_seq; Type: SEQUENCE SET; Schema: public; Owner: payment_db_user
--

SELECT pg_catalog.setval('public.deposit_limits_id_seq', 2, true);


--
-- Name: aml_case_events aml_case_events_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.aml_case_events
    ADD CONSTRAINT aml_case_events_pkey PRIMARY KEY (id);


--
-- Name: aml_cases aml_cases_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.aml_cases
    ADD CONSTRAINT aml_cases_pkey PRIMARY KEY (id);


--
-- Name: bank_accounts bank_accounts_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.bank_accounts
    ADD CONSTRAINT bank_accounts_pkey PRIMARY KEY (id);


--
-- Name: banks banks_bin_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.banks
    ADD CONSTRAINT banks_bin_key UNIQUE (bin);


--
-- Name: banks banks_code_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.banks
    ADD CONSTRAINT banks_code_key UNIQUE (code);


--
-- Name: banks banks_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.banks
    ADD CONSTRAINT banks_pkey PRIMARY KEY (id);


--
-- Name: beneficiaries beneficiaries_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.beneficiaries
    ADD CONSTRAINT beneficiaries_pkey PRIMARY KEY (id);


--
-- Name: bill_subscriptions bill_subscriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.bill_subscriptions
    ADD CONSTRAINT bill_subscriptions_pkey PRIMARY KEY (id);


--
-- Name: bills bills_bill_id_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.bills
    ADD CONSTRAINT bills_bill_id_key UNIQUE (bill_id);


--
-- Name: bills bills_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.bills
    ADD CONSTRAINT bills_pkey PRIMARY KEY (id);


--
-- Name: cards cards_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.cards
    ADD CONSTRAINT cards_pkey PRIMARY KEY (id);


--
-- Name: cash_deposits cash_deposits_deposit_code_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.cash_deposits
    ADD CONSTRAINT cash_deposits_deposit_code_key UNIQUE (deposit_code);


--
-- Name: cash_deposits cash_deposits_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.cash_deposits
    ADD CONSTRAINT cash_deposits_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: cash_deposits cash_deposits_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.cash_deposits
    ADD CONSTRAINT cash_deposits_pkey PRIMARY KEY (id);


--
-- Name: cash_in_transit_orders cash_in_transit_orders_order_code_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.cash_in_transit_orders
    ADD CONSTRAINT cash_in_transit_orders_order_code_key UNIQUE (order_code);


--
-- Name: cash_in_transit_orders cash_in_transit_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.cash_in_transit_orders
    ADD CONSTRAINT cash_in_transit_orders_pkey PRIMARY KEY (id);


--
-- Name: deposit_limits deposit_limits_branch_id_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.deposit_limits
    ADD CONSTRAINT deposit_limits_branch_id_key UNIQUE (branch_id);


--
-- Name: deposit_limits deposit_limits_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.deposit_limits
    ADD CONSTRAINT deposit_limits_pkey PRIMARY KEY (id);


--
-- Name: dispute_cases dispute_cases_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.dispute_cases
    ADD CONSTRAINT dispute_cases_pkey PRIMARY KEY (id);


--
-- Name: dispute_events dispute_events_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.dispute_events
    ADD CONSTRAINT dispute_events_pkey PRIMARY KEY (id);


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: funding_sources funding_sources_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.funding_sources
    ADD CONSTRAINT funding_sources_pkey PRIMARY KEY (id);


--
-- Name: loan_contracts loan_contracts_contract_number_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.loan_contracts
    ADD CONSTRAINT loan_contracts_contract_number_key UNIQUE (contract_number);


--
-- Name: loan_contracts loan_contracts_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.loan_contracts
    ADD CONSTRAINT loan_contracts_pkey PRIMARY KEY (id);


--
-- Name: loan_schedule_items loan_schedule_items_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.loan_schedule_items
    ADD CONSTRAINT loan_schedule_items_pkey PRIMARY KEY (id);


--
-- Name: lottery_draws lottery_draws_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.lottery_draws
    ADD CONSTRAINT lottery_draws_pkey PRIMARY KEY (id);


--
-- Name: lottery_tickets lottery_tickets_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.lottery_tickets
    ADD CONSTRAINT lottery_tickets_pkey PRIMARY KEY (id);


--
-- Name: lottery_tickets lottery_tickets_ticket_code_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.lottery_tickets
    ADD CONSTRAINT lottery_tickets_ticket_code_key UNIQUE (ticket_code);


--
-- Name: money_requests money_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.money_requests
    ADD CONSTRAINT money_requests_pkey PRIMARY KEY (id);


--
-- Name: outbox_events outbox_events_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.outbox_events
    ADD CONSTRAINT outbox_events_pkey PRIMARY KEY (id);


--
-- Name: savings_accounts savings_accounts_account_number_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.savings_accounts
    ADD CONSTRAINT savings_accounts_account_number_key UNIQUE (account_number);


--
-- Name: savings_accounts savings_accounts_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.savings_accounts
    ADD CONSTRAINT savings_accounts_pkey PRIMARY KEY (id);


--
-- Name: scheduled_transfers scheduled_transfers_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.scheduled_transfers
    ADD CONSTRAINT scheduled_transfers_pkey PRIMARY KEY (id);


--
-- Name: telco_topups telco_topups_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.telco_topups
    ADD CONSTRAINT telco_topups_pkey PRIMARY KEY (id);


--
-- Name: transactions transactions_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.transactions
    ADD CONSTRAINT transactions_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: transactions transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.transactions
    ADD CONSTRAINT transactions_pkey PRIMARY KEY (id);


--
-- Name: transactions transactions_transaction_code_key; Type: CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.transactions
    ADD CONSTRAINT transactions_transaction_code_key UNIQUE (transaction_code);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: idx_aml_case_events_case_created; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_aml_case_events_case_created ON public.aml_case_events USING btree (case_id, created_at);


--
-- Name: idx_aml_cases_status_sla; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_aml_cases_status_sla ON public.aml_cases USING btree (status, sla_due_at);


--
-- Name: idx_aml_cases_transaction; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_aml_cases_transaction ON public.aml_cases USING btree (transaction_id);


--
-- Name: idx_bank_accounts_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_bank_accounts_user ON public.bank_accounts USING btree (user_id);


--
-- Name: idx_beneficiaries_user_created; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_beneficiaries_user_created ON public.beneficiaries USING btree (user_id, created_at DESC);


--
-- Name: idx_bill_sub_status_day; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_bill_sub_status_day ON public.bill_subscriptions USING btree (status, auto_debit_day);


--
-- Name: idx_bill_sub_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_bill_sub_user ON public.bill_subscriptions USING btree (user_id);


--
-- Name: idx_bills_bill_id; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_bills_bill_id ON public.bills USING btree (bill_id);


--
-- Name: idx_bills_customer; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_bills_customer ON public.bills USING btree (customer_code, status);


--
-- Name: idx_bills_paid_by_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_bills_paid_by_user ON public.bills USING btree (paid_by_user_id, status);


--
-- Name: idx_cards_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cards_user ON public.cards USING btree (user_id);


--
-- Name: idx_cards_user_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cards_user_status ON public.cards USING btree (user_id, status);


--
-- Name: idx_cash_deposits_account; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cash_deposits_account ON public.cash_deposits USING btree (account_number);


--
-- Name: idx_cash_deposits_branch; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cash_deposits_branch ON public.cash_deposits USING btree (branch_id);


--
-- Name: idx_cash_deposits_maker; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cash_deposits_maker ON public.cash_deposits USING btree (maker_id);


--
-- Name: idx_cash_deposits_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cash_deposits_status ON public.cash_deposits USING btree (status);


--
-- Name: idx_cash_deposits_status_created; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cash_deposits_status_created ON public.cash_deposits USING btree (status, created_at DESC);


--
-- Name: idx_cit_branches; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cit_branches ON public.cash_in_transit_orders USING btree (from_branch_id, to_branch_id);


--
-- Name: idx_cit_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_cit_status ON public.cash_in_transit_orders USING btree (status);


--
-- Name: idx_dispute_cases_customer; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_dispute_cases_customer ON public.dispute_cases USING btree (customer_id);


--
-- Name: idx_dispute_cases_status_created; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_dispute_cases_status_created ON public.dispute_cases USING btree (status, created_at DESC);


--
-- Name: idx_dispute_cases_transaction; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_dispute_cases_transaction ON public.dispute_cases USING btree (transaction_id);


--
-- Name: idx_dispute_events_dispute_created; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_dispute_events_dispute_created ON public.dispute_events USING btree (dispute_id, created_at);


--
-- Name: idx_funding_sources_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_funding_sources_user ON public.funding_sources USING btree (user_id);


--
-- Name: idx_loan_contracts_cic; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_contracts_cic ON public.loan_contracts USING btree (cic_group);


--
-- Name: idx_loan_schedule_contract; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_schedule_contract ON public.loan_schedule_items USING btree (loan_contract_id);


--
-- Name: idx_loan_schedule_contract_term; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_schedule_contract_term ON public.loan_schedule_items USING btree (loan_contract_id, term_number);


--
-- Name: idx_loan_schedule_due; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_schedule_due ON public.loan_schedule_items USING btree (due_date);


--
-- Name: idx_loan_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_status ON public.loan_contracts USING btree (status);


--
-- Name: idx_loan_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_user ON public.loan_contracts USING btree (user_id);


--
-- Name: idx_loan_user_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_loan_user_status ON public.loan_contracts USING btree (user_id, status);


--
-- Name: idx_lottery_tickets_period; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_lottery_tickets_period ON public.lottery_tickets USING btree (draw_period);


--
-- Name: idx_lottery_tickets_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_lottery_tickets_user ON public.lottery_tickets USING btree (user_id);


--
-- Name: idx_outbox_aggregate; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_outbox_aggregate ON public.outbox_events USING btree (aggregate_type, aggregate_id);


--
-- Name: idx_outbox_pending_relay; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_outbox_pending_relay ON public.outbox_events USING btree (created_at) WHERE ((status)::text = 'PENDING'::text);


--
-- Name: idx_outbox_status_created; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_outbox_status_created ON public.outbox_events USING btree (status, created_at);


--
-- Name: idx_savings_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_savings_status ON public.savings_accounts USING btree (status);


--
-- Name: idx_savings_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_savings_user ON public.savings_accounts USING btree (user_id);


--
-- Name: idx_savings_user_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_savings_user_status ON public.savings_accounts USING btree (user_id, status);


--
-- Name: idx_sched_next_exec; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_sched_next_exec ON public.scheduled_transfers USING btree (status, next_execution_at);


--
-- Name: idx_sched_source_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_sched_source_user ON public.scheduled_transfers USING btree (source_user_id);


--
-- Name: idx_telco_topups_user; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_telco_topups_user ON public.telco_topups USING btree (user_id);


--
-- Name: idx_transactions_receiver; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_transactions_receiver ON public.transactions USING btree (receiver_id, created_at DESC);


--
-- Name: idx_transactions_sender; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_transactions_sender ON public.transactions USING btree (sender_id, created_at DESC);


--
-- Name: idx_transactions_source_wallet; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_transactions_source_wallet ON public.transactions USING btree (source_wallet_id);


--
-- Name: idx_transactions_status; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_transactions_status ON public.transactions USING btree (status);


--
-- Name: idx_transactions_target_wallet; Type: INDEX; Schema: public; Owner: payment_db_user
--

CREATE INDEX idx_transactions_target_wallet ON public.transactions USING btree (target_wallet_id);


--
-- Name: aml_case_events aml_case_events_case_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.aml_case_events
    ADD CONSTRAINT aml_case_events_case_id_fkey FOREIGN KEY (case_id) REFERENCES public.aml_cases(id);


--
-- Name: bank_accounts bank_accounts_bank_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.bank_accounts
    ADD CONSTRAINT bank_accounts_bank_id_fkey FOREIGN KEY (bank_id) REFERENCES public.banks(id);


--
-- Name: dispute_events dispute_events_dispute_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.dispute_events
    ADD CONSTRAINT dispute_events_dispute_id_fkey FOREIGN KEY (dispute_id) REFERENCES public.dispute_cases(id) ON DELETE CASCADE;


--
-- Name: loan_schedule_items loan_schedule_items_loan_contract_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: payment_db_user
--

ALTER TABLE ONLY public.loan_schedule_items
    ADD CONSTRAINT loan_schedule_items_loan_contract_id_fkey FOREIGN KEY (loan_contract_id) REFERENCES public.loan_contracts(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict XLJDZT0iW1yHgE6a2nvoqgR0LzGgwyucvJnA3Wi8EMJAJYg1eT79fUeqYkrnfOS

--
-- Database "postgres" dump
--

--
-- PostgreSQL database dump
--

\restrict c5ZCaA3FGVoW4TBKlpkR7k9c88RlOQnOkCOxlzr1Ejl3QLcTXkFxpEsYLxmgYWR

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
-- Name: postgres; Type: DATABASE; Schema: -; Owner: payment_db_user
--

CREATE DATABASE postgres WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE postgres OWNER TO payment_db_user;

\unrestrict c5ZCaA3FGVoW4TBKlpkR7k9c88RlOQnOkCOxlzr1Ejl3QLcTXkFxpEsYLxmgYWR
\connect postgres
\restrict c5ZCaA3FGVoW4TBKlpkR7k9c88RlOQnOkCOxlzr1Ejl3QLcTXkFxpEsYLxmgYWR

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
-- Name: DATABASE postgres; Type: COMMENT; Schema: -; Owner: payment_db_user
--

COMMENT ON DATABASE postgres IS 'default administrative connection database';


--
-- PostgreSQL database dump complete
--

\unrestrict c5ZCaA3FGVoW4TBKlpkR7k9c88RlOQnOkCOxlzr1Ejl3QLcTXkFxpEsYLxmgYWR

--
-- PostgreSQL database cluster dump complete
--

