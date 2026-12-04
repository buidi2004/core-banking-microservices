--
-- PostgreSQL database cluster dump
--

\restrict t7FdmoWxqSZsiVaKb4x3Gwb6xnBngE6uA2PLe9nnEcfIKX5rbK6ClVFiAX4aMJt

SET default_transaction_read_only = off;

SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;

--
-- Drop databases (except postgres and template1)
--

DROP DATABASE IF EXISTS ewallet_identity_db;




--
-- Drop roles
--

DROP ROLE IF EXISTS identity_db_user;


--
-- Roles
--

CREATE ROLE identity_db_user;
ALTER ROLE identity_db_user WITH SUPERUSER INHERIT CREATEROLE CREATEDB LOGIN REPLICATION BYPASSRLS PASSWORD 'SCRAM-SHA-256$4096:DQPujlQ3vBFmQ48mkieiUQ==$LZoC+7AfuUxCgWJ+GeRH2BCXla3EvI4LUDBJKVnzKRE=:A6qsmiSB8BGpMtSXXVjIbEB9oBfP7XDyNKq8fIdUinE=';

--
-- User Configurations
--








\unrestrict t7FdmoWxqSZsiVaKb4x3Gwb6xnBngE6uA2PLe9nnEcfIKX5rbK6ClVFiAX4aMJt

--
-- Databases
--

--
-- Database "template1" dump
--

--
-- PostgreSQL database dump
--

\restrict tAbReTzx1gp98ZYpCEG0HVi8ZcgXBU7o149OFaxnONdcxjkzqqTGxSeCkvW2UqP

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
-- Name: template1; Type: DATABASE; Schema: -; Owner: identity_db_user
--

CREATE DATABASE template1 WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE template1 OWNER TO identity_db_user;

\unrestrict tAbReTzx1gp98ZYpCEG0HVi8ZcgXBU7o149OFaxnONdcxjkzqqTGxSeCkvW2UqP
\connect template1
\restrict tAbReTzx1gp98ZYpCEG0HVi8ZcgXBU7o149OFaxnONdcxjkzqqTGxSeCkvW2UqP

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
-- Name: DATABASE template1; Type: COMMENT; Schema: -; Owner: identity_db_user
--

COMMENT ON DATABASE template1 IS 'default template for new databases';


--
-- Name: template1; Type: DATABASE PROPERTIES; Schema: -; Owner: identity_db_user
--

ALTER DATABASE template1 IS_TEMPLATE = true;


\unrestrict tAbReTzx1gp98ZYpCEG0HVi8ZcgXBU7o149OFaxnONdcxjkzqqTGxSeCkvW2UqP
\connect template1
\restrict tAbReTzx1gp98ZYpCEG0HVi8ZcgXBU7o149OFaxnONdcxjkzqqTGxSeCkvW2UqP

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
-- Name: DATABASE template1; Type: ACL; Schema: -; Owner: identity_db_user
--

REVOKE CONNECT,TEMPORARY ON DATABASE template1 FROM PUBLIC;
GRANT CONNECT ON DATABASE template1 TO PUBLIC;


--
-- PostgreSQL database dump complete
--

\unrestrict tAbReTzx1gp98ZYpCEG0HVi8ZcgXBU7o149OFaxnONdcxjkzqqTGxSeCkvW2UqP

--
-- Database "ewallet_identity_db" dump
--

--
-- PostgreSQL database dump
--

\restrict 2BFcCsmAth1eQvQovR3aOuZ3vhOaEnQOhpXkNsMxFcThDUv1sQqGduaWozuyqLo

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
-- Name: ewallet_identity_db; Type: DATABASE; Schema: -; Owner: identity_db_user
--

CREATE DATABASE ewallet_identity_db WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE ewallet_identity_db OWNER TO identity_db_user;

\unrestrict 2BFcCsmAth1eQvQovR3aOuZ3vhOaEnQOhpXkNsMxFcThDUv1sQqGduaWozuyqLo
\connect ewallet_identity_db
\restrict 2BFcCsmAth1eQvQovR3aOuZ3vhOaEnQOhpXkNsMxFcThDUv1sQqGduaWozuyqLo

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
-- Name: flyway_schema_history; Type: TABLE; Schema: public; Owner: identity_db_user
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


ALTER TABLE public.flyway_schema_history OWNER TO identity_db_user;

--
-- Name: user_biometric_templates; Type: TABLE; Schema: public; Owner: identity_db_user
--

CREATE TABLE public.user_biometric_templates (
    user_id character varying(36) NOT NULL,
    embedding_json text NOT NULL,
    model_version character varying(64) DEFAULT 'arcface-w600k-r50'::character varying NOT NULL,
    source_session_id character varying(64),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.user_biometric_templates OWNER TO identity_db_user;

--
-- Name: user_kyc_images; Type: TABLE; Schema: public; Owner: identity_db_user
--

CREATE TABLE public.user_kyc_images (
    user_id character varying(36) NOT NULL,
    chip_photo_b64 text,
    front_image_b64 text,
    back_image_b64 text,
    selfie_image_b64 text,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.user_kyc_images OWNER TO identity_db_user;

--
-- Name: user_kycs; Type: TABLE; Schema: public; Owner: identity_db_user
--

CREATE TABLE public.user_kycs (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    document_type character varying(20) NOT NULL,
    document_number character varying(50) NOT NULL,
    front_image_url character varying(255) NOT NULL,
    back_image_url character varying(255),
    face_image_url character varying(255) NOT NULL,
    ocr_extracted_data jsonb,
    verification_status character varying(20) DEFAULT 'PENDING'::character varying NOT NULL,
    reject_reason text,
    verified_by character varying(36),
    verified_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    liveness_score double precision,
    face_similarity double precision,
    ekyc_session_id character varying(64),
    decision character varying(32)
);


ALTER TABLE public.user_kycs OWNER TO identity_db_user;

--
-- Name: user_profiles; Type: TABLE; Schema: public; Owner: identity_db_user
--

CREATE TABLE public.user_profiles (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    avatar_url character varying(255),
    date_of_birth date,
    address text,
    gender character varying(10),
    identity_card_number character varying(20),
    identity_card_issued_date date,
    identity_card_issued_place character varying(100),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.user_profiles OWNER TO identity_db_user;

--
-- Name: user_sessions; Type: TABLE; Schema: public; Owner: identity_db_user
--

CREATE TABLE public.user_sessions (
    id character varying(36) NOT NULL,
    user_id character varying(36) NOT NULL,
    device_id character varying(100) NOT NULL,
    device_name character varying(100),
    device_os character varying(50),
    ip_address character varying(45),
    user_agent text,
    refresh_token_hash character varying(255) NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    is_revoked boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    last_accessed_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.user_sessions OWNER TO identity_db_user;

--
-- Name: users; Type: TABLE; Schema: public; Owner: identity_db_user
--

CREATE TABLE public.users (
    id character varying(36) NOT NULL,
    phone_number character varying(15) NOT NULL,
    password_hash character varying(255) NOT NULL,
    full_name character varying(100),
    email character varying(100),
    role character varying(20) DEFAULT 'ROLE_USER'::character varying NOT NULL,
    status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    kyc_tier character varying(20) DEFAULT 'UNVERIFIED'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    branch_id character varying(50) DEFAULT 'BR_MAIN'::character varying,
    username character varying(50),
    pin_hash character varying(255),
    pin_failed_attempts integer DEFAULT 0 NOT NULL,
    pin_locked_until timestamp with time zone,
    account_alias character varying(50),
    biometric_payment_enabled boolean DEFAULT true NOT NULL,
    biometric_threshold_amount bigint DEFAULT 10000000 NOT NULL
);


ALTER TABLE public.users OWNER TO identity_db_user;

--
-- Data for Name: flyway_schema_history; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.flyway_schema_history (installed_rank, version, description, type, script, checksum, installed_by, installed_on, execution_time, success) FROM stdin;
1	1	<< Flyway Baseline >>	BASELINE	<< Flyway Baseline >>	\N	identity_db_user	2026-11-26 09:31:39.230594	0	t
2	2	add teller manager roles	SQL	V2__add_teller_manager_roles.sql	-722353777	identity_db_user	2026-11-26 09:31:39.326538	34	t
3	3	add username	SQL	V3__add_username.sql	76289745	identity_db_user	2026-11-26 09:31:39.432829	33	t
4	4	add transaction pin	SQL	V4__add_transaction_pin.sql	1337515961	identity_db_user	2026-11-26 09:31:39.494951	10	t
5	5	add performance indexes	SQL	V5__add_performance_indexes.sql	2106549065	identity_db_user	2026-11-26 09:31:39.532072	35	t
6	6	add account alias	SQL	V6__add_account_alias.sql	1552054204	identity_db_user	2026-11-26 09:31:39.593711	21	t
7	7	add identifier and session performance indexes	SQL	V7__add_identifier_and_session_performance_indexes.sql	1185569497	identity_db_user	2026-11-26 09:31:39.648832	23	t
8	8	add biometric template and ekyc metadata	SQL	V8__add_biometric_template_and_ekyc_metadata.sql	-1435854139	identity_db_user	2026-11-27 07:12:26.114901	55	t
9	9	add biometric payment settings	SQL	V9__add_biometric_payment_settings.sql	1750962038	identity_db_user	2026-11-27 07:12:26.223676	10	t
10	10	add kyc document images	SQL	V10__add_kyc_document_images.sql	-1611326820	identity_db_user	2026-11-28 02:49:21.478596	29	t
11	11	optimize login indexes	SQL	V11__optimize_login_indexes.sql	1706050423	identity_db_user	2026-12-04 06:07:45.33871	93	t
\.


--
-- Data for Name: user_biometric_templates; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.user_biometric_templates (user_id, embedding_json, model_version, source_session_id, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: user_kyc_images; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.user_kyc_images (user_id, chip_photo_b64, front_image_b64, back_image_b64, selfie_image_b64, updated_at) FROM stdin;
\.


--
-- Data for Name: user_kycs; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.user_kycs (id, user_id, document_type, document_number, front_image_url, back_image_url, face_image_url, ocr_extracted_data, verification_status, reject_reason, verified_by, verified_at, created_at, liveness_score, face_similarity, ekyc_session_id, decision) FROM stdin;
kyc-alice-0000-0000-000000000001	a11ce000-0000-0000-0000-000000000001	NATIONAL_ID	079204001234	https://storage.banking.internal/kyc/alice_front.jpg	\N	https://storage.banking.internal/kyc/alice_face.jpg	\N	VERIFIED	\N	system_auto_checker	2026-12-04 06:15:56.98132+00	2026-12-04 06:15:56.98132+00	\N	\N	\N	\N
kyc-bob-0000-0000-000000000002	b0b00000-0000-0000-0000-000000000002	NATIONAL_ID	079204005678	https://storage.banking.internal/kyc/bob_front.jpg	\N	https://storage.banking.internal/kyc/bob_face.jpg	\N	VERIFIED	\N	system_auto_checker	2026-12-04 06:15:56.982555+00	2026-12-04 06:15:56.982555+00	\N	\N	\N	\N
\.


--
-- Data for Name: user_profiles; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.user_profiles (id, user_id, avatar_url, date_of_birth, address, gender, identity_card_number, identity_card_issued_date, identity_card_issued_place, created_at, updated_at) FROM stdin;
aaee13cb-fbee-43d2-ab84-32b5566e785f	962c4b9c-17fb-4265-838c-142bdc628d92	\N	\N	\N	\N	\N	\N	\N	2026-11-27 07:15:04.32832+00	2026-11-27 07:15:04.328561+00
f11ef08e-a95c-45f4-8072-7ebc884b0cff	d978916d-e67a-4309-bcc1-7b141cc14f2f	\N	\N	\N	\N	\N	\N	\N	2026-11-30 06:53:10.432342+00	2026-11-30 06:53:10.432394+00
131dab52-7829-4a5e-b3b4-374ba1194649	155d4b64-bbd0-409b-94c6-661299ff624c	\N	\N	\N	\N	\N	\N	\N	2026-11-30 06:53:10.953951+00	2026-11-30 06:53:10.953977+00
917a0e84-667d-44b3-b358-e5f204010ef1	e588d868-7216-4666-baaf-cf09de8dd734	\N	\N	\N	\N	\N	\N	\N	2026-11-28 01:54:11.407748+00	2026-11-28 01:54:11.40778+00
2dd15b83-8c83-489f-a05d-36a790c5b098	aef115f2-7f96-4ff5-ab75-7364b448f805	\N	\N	\N	\N	\N	\N	\N	2026-11-28 01:54:11.625238+00	2026-11-28 01:54:11.625264+00
25906051-bf58-40be-be33-950e7b05dda7	071db3c5-1d9d-4837-9f7d-a5552b08c1c4	\N	\N	\N	\N	\N	\N	\N	2026-12-02 14:12:23.680427+00	2026-12-02 14:12:23.680476+00
51d2adb1-f671-4cfb-aa13-38be59db8304	5e495757-bab1-48ad-86fc-d65e1e026d8a	\N	\N	\N	\N	\N	\N	\N	2026-12-02 14:12:24.194277+00	2026-12-02 14:12:24.194327+00
92feb942-30de-4af2-91f5-006fcaf6183d	3c17841d-4128-4941-bff3-224e43f82845	\N	\N	\N	\N	\N	\N	\N	2026-11-28 13:01:42.681049+00	2026-11-28 13:01:42.681078+00
aa1b118d-7d39-46e4-9a70-13c18e32da49	8c8e1cd9-6519-4bbb-b594-bb2c9580662a	\N	\N	\N	\N	\N	\N	\N	2026-11-28 13:01:42.978575+00	2026-11-28 13:01:42.978625+00
0c729f30-efd5-4356-83d3-e3caa0580ad4	50245a19-96b4-4b7b-8a96-51442aa4cc3e	\N	\N	\N	\N	\N	\N	\N	2026-11-28 13:16:09.217994+00	2026-11-28 13:16:09.218021+00
762dfd1e-310a-439f-ac14-253b44da2715	b428a7b9-e2c5-4855-9e93-86757b01bfb7	\N	\N	\N	\N	\N	\N	\N	2026-11-28 13:16:09.760657+00	2026-11-28 13:16:09.760684+00
3bdc9a4c-efea-4e40-b2d7-1aa0e2d4758a	4d59a962-fc85-487e-8af1-fcc37dbd631a	\N	\N	\N	\N	\N	\N	\N	2026-11-28 13:18:04.673881+00	2026-11-28 13:18:04.673898+00
30e715da-5e76-44d6-a838-1c53d5c13dd1	749cc6cd-82c0-4c4d-b3ad-8cf53220c939	\N	\N	\N	\N	\N	\N	\N	2026-11-28 13:18:04.980922+00	2026-11-28 13:18:04.980952+00
665eda8a-1359-44ec-bf7f-d8851cc9e803	3926c0f5-caf0-4e69-8a3e-85396e5a07be	\N	\N	\N	\N	\N	\N	\N	2026-12-03 12:46:24.353926+00	2026-12-03 12:46:24.353988+00
23d10859-d8bd-4e38-a4b2-013135ee155f	21a7523f-cf39-4004-a555-76f1945dc218	\N	\N	\N	\N	\N	\N	\N	2026-11-30 00:25:34.064486+00	2026-11-30 00:25:34.064577+00
38b8e930-a70d-47e1-b435-d2d1694bec09	ec135151-6321-4731-b4b1-5abec178ad19	\N	\N	\N	\N	\N	\N	\N	2026-11-30 00:25:34.53249+00	2026-11-30 00:25:34.532568+00
3e538942-ac8e-4b5e-a5b4-1cea6deef16e	9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83	\N	\N	\N	\N	\N	\N	\N	2026-11-30 00:28:43.222511+00	2026-11-30 00:28:43.222551+00
1ae609af-ea3b-4783-ad17-e8d93eaf359e	9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56	\N	\N	\N	\N	\N	\N	\N	2026-11-30 00:28:43.554535+00	2026-11-30 00:28:43.554652+00
d658558e-fa0e-42db-855b-3a26059ca6f9	c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b	\N	\N	\N	\N	\N	\N	\N	2026-11-30 00:31:09.625483+00	2026-11-30 00:31:09.625528+00
6d6f8e9f-6cc5-475a-bf72-9887d78bded7	389f1324-b574-4542-80bd-5a736589060b	\N	\N	\N	\N	\N	\N	\N	2026-11-30 00:31:10.14986+00	2026-11-30 00:31:10.149926+00
fcae3c97-39f1-4920-99bc-af76899fc226	8171ce37-a8dc-401d-b19a-11dfdea74a98	\N	\N	\N	\N	\N	\N	\N	2026-12-03 12:46:24.662388+00	2026-12-03 12:46:24.662441+00
acef4fcc-b8a0-4f52-b04f-fe4c89d3d8b2	a6a81609-fbc3-4f47-a060-ea377e164413	\N	2005-10-06	Hiep Xương, Phú Tân, An Giang	MALE	089205001468	\N	\N	2026-12-04 07:36:39.149667+00	2026-12-04 07:37:30.034941+00
\.


--
-- Data for Name: user_sessions; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.user_sessions (id, user_id, device_id, device_name, device_os, ip_address, user_agent, refresh_token_hash, expires_at, is_revoked, created_at, last_accessed_at) FROM stdin;
47736392-a264-49db-a263-abaae550444a	m0000001-0000-0000-0000-000000000001	e2e-31	\N	\N	172.18.0.1	Python-urllib/3.12	d20d010a352e4fe595eea4d14ec1726c819cc799fdd461df224cb357465c9222	2026-12-07 06:42:21.417759+00	f	2026-11-30 06:41:39.710358+00	2026-11-30 06:42:21.420797+00
35ab78da-44c7-4df3-879c-0f5ce5c58653	t0000001-0000-0000-0000-000000000001	e2e-31	\N	\N	172.18.0.1	Python-urllib/3.12	c7a96d0f20c05004d35c664164688e9258927829b1a4c514906b0043f693f6b7	2026-12-07 06:42:21.758442+00	f	2026-11-30 06:41:39.837839+00	2026-11-30 06:42:21.762002+00
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: identity_db_user
--

COPY public.users (id, phone_number, password_hash, full_name, email, role, status, kyc_tier, created_at, updated_at, branch_id, username, pin_hash, pin_failed_attempts, pin_locked_until, account_alias, biometric_payment_enabled, biometric_threshold_amount) FROM stdin;
t0000001-0000-0000-0000-000000000001	0911000001	$2a$10$Bcg3rjT7oYME6TAZkU8yiuHtvX01FWxsKYWWV/Zl3vuQdHgRxciZy	Teller Nguyễn Văn A	teller1@banking.example.com	ROLE_TELLER	ACTIVE	VERIFIED	2026-11-26 09:31:39.375204+00	2026-11-26 09:31:39.375204+00	BR_Q1	teller1	\N	0	\N	\N	t	10000000
t0000002-0000-0000-0000-000000000002	0911000002	$2a$10$Bcg3rjT7oYME6TAZkU8yiuHtvX01FWxsKYWWV/Zl3vuQdHgRxciZy	Teller Trần Thị B	teller2@banking.example.com	ROLE_TELLER	ACTIVE	VERIFIED	2026-11-26 09:31:39.375204+00	2026-11-26 09:31:39.375204+00	BR_HK	teller2	\N	0	\N	\N	t	10000000
m0000001-0000-0000-0000-000000000001	0911000003	$2a$10$Bcg3rjT7oYME6TAZkU8yiuHtvX01FWxsKYWWV/Zl3vuQdHgRxciZy	Manager Lê Hoàng C	manager1@banking.example.com	ROLE_MANAGER	ACTIVE	VERIFIED	2026-11-26 09:31:39.375204+00	2026-11-26 09:31:39.375204+00	BR_Q1	manager1	\N	0	\N	\N	t	10000000
e588d868-7216-4666-baaf-cf09de8dd734	0913085011	$2a$10$L8AOf3SCnpRDRuvKxBEftei0fGmJLsV1QQJUStEya80HOwbUe7cS6	Nguyen Van A E2E Real	sender_1795830850113@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 01:54:11.400137+00	2026-11-28 01:54:11.524552+00	BR_MAIN	\N	$2a$10$nAH3DRiKXPfkT5lp2dXqc.iMpH7Rjgc8MYZYrYvICbi2x1F/.slNm	0	\N	\N	t	10000000
aef115f2-7f96-4ff5-ab75-7364b448f805	0923085011	$2a$10$rqqsr.7/6tZErlFh.0j5QeJq2HV2HDsKm1if0fxf/nhngkwqxceSi	Tran Thi B E2E Real	receiver_1795830850113@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 01:54:11.623413+00	2026-11-28 01:54:11.623433+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
8c8e1cd9-6519-4bbb-b594-bb2c9580662a	0927090215	$2a$10$gBLviqdUeFN96AifHXnD..Mea5YkY3x3WuFDq7pusENRnY12jU0T6	Tran Thi B E2E Real	receiver_1795870902157@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 13:01:42.976267+00	2026-11-28 13:01:42.976304+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
50245a19-96b4-4b7b-8a96-51442aa4cc3e	0917176902	$2a$10$1eShsogWZr.kx9fZT.0EMeGWiTt4Ol1Avm8xlIka/4Cg8jVUDa.1y	Nguyen Van A E2E Real	sender_1795871769021@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 13:16:09.215974+00	2026-11-28 13:16:09.510671+00	BR_MAIN	\N	$2a$10$IH0krwYnH/Sk9WYfXf2iXeC.o1N0KYCpKc1b/HhliXcYbZpzflQqa	0	\N	\N	t	10000000
b428a7b9-e2c5-4855-9e93-86757b01bfb7	0927176902	$2a$10$LcjDqAHQ1o7ZmXUQOYKcSuiXjgsjpjz/6pXJt4WR7igISia8ijT62	Tran Thi B E2E Real	receiver_1795871769021@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 13:16:09.758527+00	2026-11-28 13:16:09.758562+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
962c4b9c-17fb-4265-838c-142bdc628d92	0926369504	$2a$10$14rnCLK3/7mqBfwfBgS3xe7yiUB4WnY99vWhj6PH05C5dEFdsAeNq	Tran Thi B E2E Real	receiver_1795763695042@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-27 07:15:04.326325+00	2026-11-27 07:15:04.326395+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
4d59a962-fc85-487e-8af1-fcc37dbd631a	0917188447	$2a$10$ISiJgpALuraZbK6lWk6OOOkju8s5n9J1bGC2mTB8/lEiUIvCo0.gm	Nguyen Van A E2E Real	sender_1795871884472@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 13:18:04.672337+00	2026-11-28 13:18:04.865351+00	BR_MAIN	\N	$2a$10$l4TExhC976D/YT4alP28tOCnPVNlEX8A3i1e9VagnmsvgzxINs3cm	0	\N	\N	t	10000000
749cc6cd-82c0-4c4d-b3ad-8cf53220c939	0927188447	$2a$10$NQ.mZPcvv2QQtMzUrcuojOWUfYd.4O5dp8cd0xdvcBOn7i8KQOGdO	Tran Thi B E2E Real	receiver_1795871884472@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 13:18:04.979465+00	2026-11-28 13:18:04.979485+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
21a7523f-cf39-4004-a555-76f1945dc218	0919833044	$2a$10$u4EGPvhlVpCOxLo9DiGDq.aRF0F.f5dNVeGDeGehFG.RwuBt9o8LW	Nguyen Van A E2E Real	sender_1795998330447@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 00:25:34.041083+00	2026-11-30 00:25:34.342838+00	BR_MAIN	\N	$2a$10$VXTv.72uIpjVkTV6thrk/ulUuSxEYvtcA/ascQj7239F/OwhORzNK	0	\N	\N	t	10000000
ec135151-6321-4731-b4b1-5abec178ad19	0929833044	$2a$10$ldTq9quO0Negy262kzKnv./xgYBJ3rrH7JPwQLRzNwekT2q65nK.W	Tran Thi B E2E Real	receiver_1795998330447@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 00:25:34.528808+00	2026-11-30 00:25:34.52886+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
c7d0c1d1-5fa5-4d9f-990a-18c6b89a384b	0919866886	$2a$10$TK3RwOcBgKphIPzdxGSkNuiFa7KdS2aQOJFQ.3JAOa6.BiFOK9BLq	Nguyen Van A E2E Real	sender_1795998668864@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 00:31:09.622204+00	2026-11-30 00:31:09.98221+00	BR_MAIN	\N	$2a$10$a7t3EtDdE83bGni0Nns8d.Mfx2SLi5UP4JtFzGERXIdvwDAnSqG2i	0	\N	\N	t	10000000
3c17841d-4128-4941-bff3-224e43f82845	0917090215	$2a$10$YL1351nOU5NdlZoRBErl/.g0axLFUUTX.n5uJ5rXh97WzTTNggiVe	Nguyen Van A E2E Real	sender_1795870902157@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-28 13:01:42.678464+00	2026-11-28 13:01:42.823778+00	BR_MAIN	\N	$2a$10$eBM42xt/SGwc7XsKqV3JmeChZSi/IknSBZp73mHe4ISbcS9FlC8q2	0	\N	\N	t	10000000
9a6f8808-e5e6-4ddf-ad23-bcd8f1097e83	0919852279	$2a$10$QKX8tISt.2CPQflJY30LDOxX4V274OdS6WiHpw2h1NnoUyZb.kdAC	Nguyen Van A E2E Real	sender_1795998522794@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 00:28:43.220089+00	2026-11-30 00:28:43.381101+00	BR_MAIN	\N	$2a$10$7hox3sf8bzmGywg1xVyZhOnvfxr0BPxN9uigr8HqayzILUGLStAKS	0	\N	\N	t	10000000
9b63dbd3-2a0a-4adc-bc89-50a1e8d18f56	0929852279	$2a$10$/F//nBUJgynkBfTvx20zaugaUDMiS4vy6Ww2mQ1YtU5n0A0tMqdeO	Tran Thi B E2E Real	receiver_1795998522794@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 00:28:43.551204+00	2026-11-30 00:28:43.551267+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
389f1324-b574-4542-80bd-5a736589060b	0929866886	$2a$10$cL4MS2lYpVQJXo6zcc9D5OxfgyT5re19N2uLR36tPpLVF2I3hUKaa	Tran Thi B E2E Real	receiver_1795998668864@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 00:31:10.146479+00	2026-11-30 00:31:10.146544+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
d978916d-e67a-4309-bcc1-7b141cc14f2f	0912159008	$2a$10$Z6k7yQOT114XsXPUbi6/EecFxuEGzuDkVP13Oi.mETGBeZQLj1mkC	Nguyen Van A E2E Real	sender_1796021590082@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 06:53:10.429786+00	2026-11-30 06:53:10.833979+00	BR_MAIN	\N	$2a$10$zkdku4KvL4olOuGivkeIxu7xAGCBNgdQRe32qHJk3gyjC1fZqfrFi	0	\N	\N	t	10000000
155d4b64-bbd0-409b-94c6-661299ff624c	0922159008	$2a$10$u6jfFWsq987QFnvPUbueIeFl2WYZ97.czmQJqfKghYEY8dEJ/NyBW	Tran Thi B E2E Real	receiver_1796021590082@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-11-30 06:53:10.952662+00	2026-11-30 06:53:10.952684+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
071db3c5-1d9d-4837-9f7d-a5552b08c1c4	0912074039	$2a$10$5tanBQZv8OMeF2ITtLWDlOj2vuQ56O0vXoCy4rtApPLRa3ZBqd5x6	Nguyen Van A E2E Real	sender_1796220740396@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-12-02 14:12:23.638601+00	2026-12-02 14:12:23.989246+00	BR_MAIN	\N	$2a$10$uJzU3knuKyhrjEUg2GXVUuPJJMc.LmHFrIdh1OI3DwMv3T1ElaDai	0	\N	\N	t	10000000
5e495757-bab1-48ad-86fc-d65e1e026d8a	0922074039	$2a$10$JQb4vT1XB0FUIFpCqGYPiOI5YgC/DX823pcSU1n94poctuApVWe2W	Tran Thi B E2E Real	receiver_1796220740396@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-12-02 14:12:24.191209+00	2026-12-02 14:12:24.191245+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
3926c0f5-caf0-4e69-8a3e-85396e5a07be	0910198402	$2a$10$/3PxZI6wZ5yZEFapTark2eJ3fdSa9oZDXTT6v64D7B3CjwHs7SEw.	Nguyen Van A E2E Real	sender_1796301984024@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-12-03 12:46:24.349118+00	2026-12-03 12:46:24.497346+00	BR_MAIN	\N	$2a$10$ewaL.UA6c5TkBZ/60Ljsb.XpFNWXZIbrVGWPIXHZUDWoe2JoW1inK	0	\N	\N	t	10000000
8171ce37-a8dc-401d-b19a-11dfdea74a98	0920198402	$2a$10$vmcJ6aIX.E.c5QakPD8uX./7ZC9AyeSWHdlW9eE/EShjeBxGR6RdK	Tran Thi B E2E Real	receiver_1796301984024@banking.com	ROLE_USER	ACTIVE	UNVERIFIED	2026-12-03 12:46:24.658606+00	2026-12-03 12:46:24.658752+00	BR_MAIN	\N	\N	0	\N	\N	t	10000000
a11ce000-0000-0000-0000-000000000001	0901234567	$2a$10$Bcg3rjT7oYME6TAZkU8yiuHtvX01FWxsKYWWV/Zl3vuQdHgRxciZy	Alice Nguyen	alice_e2e_real@banking.com	ROLE_USER	ACTIVE	VERIFIED	2026-12-04 06:15:56.979392+00	2026-12-04 06:15:56.979392+00	BR_MAIN	alice	\N	0	\N	\N	t	10000000
b0b00000-0000-0000-0000-000000000002	0909876543	$2a$10$Bcg3rjT7oYME6TAZkU8yiuHtvX01FWxsKYWWV/Zl3vuQdHgRxciZy	Bob Tran	bob_e2e_real@banking.com	ROLE_USER	ACTIVE	VERIFIED	2026-12-04 06:15:56.980709+00	2026-12-04 06:15:56.980709+00	BR_MAIN	bob	\N	0	\N	\N	t	10000000
a6a81609-fbc3-4f47-a060-ea377e164413	0978654321	$2a$10$/wABKJ4ca2.WoElHWl4bnuF/CoH8C1iHA2kfsMUNWdsrsSjsuuLaW	NGUYEN THANH NAM	buidi7174@gmail.com	ROLE_USER	ACTIVE	VERIFIED	2026-12-04 07:36:39.145421+00	2026-12-04 07:37:40.822562+00	BR_MAIN	\N	$2a$10$2s3z1byW82neXwzpi/9kFesOX7UfdQl9b7vXjyFXhDbdTxQTMYQ.y	0	\N	\N	t	10000000
\.


--
-- Name: flyway_schema_history flyway_schema_history_pk; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.flyway_schema_history
    ADD CONSTRAINT flyway_schema_history_pk PRIMARY KEY (installed_rank);


--
-- Name: user_biometric_templates user_biometric_templates_pkey; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_biometric_templates
    ADD CONSTRAINT user_biometric_templates_pkey PRIMARY KEY (user_id);


--
-- Name: user_kyc_images user_kyc_images_pkey; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_kyc_images
    ADD CONSTRAINT user_kyc_images_pkey PRIMARY KEY (user_id);


--
-- Name: user_kycs user_kycs_pkey; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_kycs
    ADD CONSTRAINT user_kycs_pkey PRIMARY KEY (id);


--
-- Name: user_profiles user_profiles_identity_card_number_key; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_profiles
    ADD CONSTRAINT user_profiles_identity_card_number_key UNIQUE (identity_card_number);


--
-- Name: user_profiles user_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_profiles
    ADD CONSTRAINT user_profiles_pkey PRIMARY KEY (id);


--
-- Name: user_profiles user_profiles_user_id_key; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_profiles
    ADD CONSTRAINT user_profiles_user_id_key UNIQUE (user_id);


--
-- Name: user_sessions user_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_sessions
    ADD CONSTRAINT user_sessions_pkey PRIMARY KEY (id);


--
-- Name: users users_account_alias_key; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_account_alias_key UNIQUE (account_alias);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_phone_number_key; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_phone_number_key UNIQUE (phone_number);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: users users_username_key; Type: CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_username_key UNIQUE (username);


--
-- Name: flyway_schema_history_s_idx; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX flyway_schema_history_s_idx ON public.flyway_schema_history USING btree (success);


--
-- Name: idx_kycs_pending_created; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_kycs_pending_created ON public.user_kycs USING btree (created_at) WHERE ((verification_status)::text = 'PENDING'::text);


--
-- Name: idx_kycs_status; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_kycs_status ON public.user_kycs USING btree (verification_status);


--
-- Name: idx_kycs_user_id; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_kycs_user_id ON public.user_kycs USING btree (user_id);


--
-- Name: idx_profiles_user_id; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_profiles_user_id ON public.user_profiles USING btree (user_id);


--
-- Name: idx_sessions_expires_at; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_sessions_expires_at ON public.user_sessions USING btree (expires_at);


--
-- Name: idx_sessions_token_hash; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_sessions_token_hash ON public.user_sessions USING btree (refresh_token_hash);


--
-- Name: idx_sessions_user_device; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_sessions_user_device ON public.user_sessions USING btree (user_id, device_id);


--
-- Name: idx_sessions_user_id; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_sessions_user_id ON public.user_sessions USING btree (user_id);


--
-- Name: idx_users_account_alias; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_account_alias ON public.users USING btree (account_alias);


--
-- Name: idx_users_branch_role; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_branch_role ON public.users USING btree (branch_id, role);


--
-- Name: idx_users_lower_account_alias; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_lower_account_alias ON public.users USING btree (lower((account_alias)::text));


--
-- Name: idx_users_lower_email; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_lower_email ON public.users USING btree (lower((email)::text));


--
-- Name: idx_users_lower_email_pattern; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_lower_email_pattern ON public.users USING btree (lower((email)::text) text_pattern_ops);


--
-- Name: idx_users_lower_username; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_lower_username ON public.users USING btree (lower((username)::text));


--
-- Name: idx_users_phone; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_phone ON public.users USING btree (phone_number);


--
-- Name: idx_users_status; Type: INDEX; Schema: public; Owner: identity_db_user
--

CREATE INDEX idx_users_status ON public.users USING btree (status);


--
-- Name: user_biometric_templates user_biometric_templates_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_biometric_templates
    ADD CONSTRAINT user_biometric_templates_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_kyc_images user_kyc_images_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_kyc_images
    ADD CONSTRAINT user_kyc_images_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_kycs user_kycs_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_kycs
    ADD CONSTRAINT user_kycs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_profiles user_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_profiles
    ADD CONSTRAINT user_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_sessions user_sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: identity_db_user
--

ALTER TABLE ONLY public.user_sessions
    ADD CONSTRAINT user_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict 2BFcCsmAth1eQvQovR3aOuZ3vhOaEnQOhpXkNsMxFcThDUv1sQqGduaWozuyqLo

--
-- Database "postgres" dump
--

--
-- PostgreSQL database dump
--

\restrict q212ddqOdOnbnxSUoJsokRGQjabs3uYYdd74884no5cq3NpOZDmHCbKL4OEe43o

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
-- Name: postgres; Type: DATABASE; Schema: -; Owner: identity_db_user
--

CREATE DATABASE postgres WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


ALTER DATABASE postgres OWNER TO identity_db_user;

\unrestrict q212ddqOdOnbnxSUoJsokRGQjabs3uYYdd74884no5cq3NpOZDmHCbKL4OEe43o
\connect postgres
\restrict q212ddqOdOnbnxSUoJsokRGQjabs3uYYdd74884no5cq3NpOZDmHCbKL4OEe43o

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
-- Name: DATABASE postgres; Type: COMMENT; Schema: -; Owner: identity_db_user
--

COMMENT ON DATABASE postgres IS 'default administrative connection database';


--
-- PostgreSQL database dump complete
--

\unrestrict q212ddqOdOnbnxSUoJsokRGQjabs3uYYdd74884no5cq3NpOZDmHCbKL4OEe43o

--
-- PostgreSQL database cluster dump complete
--

