-- ## iitp DB Schemas - Initial setup - Creation and Delete if tables exists 
-- ## ver 0.1.12 last updated data : 2025.10.31
-- ## Only for PostgreSQL
-- ## 기초 데이터용 테이블 생성 스크립트 ( 제외 : "mv_poi" table )
-- ## Designing a Custom Database Schema for KOSIS OpenAPI Integration (KOSIS OpenAPI 연동 맞춤으로 DB DDL 설계)


-- ################################################
-- ## 고아 시퀀스 삭제 (더 이상 어떤 테이블 컬럼에도 연결되지 않은 시퀀스) 
-- ################################################

DO $$
DECLARE
    orphan_seq RECORD;
BEGIN
    FOR orphan_seq IN
        SELECT n.nspname AS schema_name,
               c.relname AS sequence_name
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE c.relkind = 'S' -- 시퀀스만
          AND NOT EXISTS (
              -- 직접적으로 OWNED BY 컬럼과 연결된 시퀀스는 제외
              SELECT 1
              FROM pg_depend d
              JOIN pg_attribute a ON d.refobjid = a.attrelid AND d.refobjsubid = a.attnum
              WHERE d.objid = c.oid
                AND d.classid = 'pg_class'::regclass
                AND d.refclassid = 'pg_class'::regclass
                AND (d.deptype = 'a' OR d.deptype = 'i')  -- 'a' 자동 의존성, 'i' 내부 의존성 포함
          )
          AND NOT EXISTS (
              -- identity 컬럼이 사용하는 시퀀스 제외
              SELECT 1
              FROM pg_attribute a
              JOIN pg_class t ON t.oid = a.attrelid
              WHERE a.attidentity IN ('a','d') -- 'a' = always identity, 'd' = default identity
                AND t.relkind = 'r'
                AND (SELECT pg_get_serial_sequence(t.relname, a.attname)) = n.nspname || '.' || c.relname
          )
    LOOP
        RAISE NOTICE '고아 시퀀스 발견: %.% - 삭제합니다.', orphan_seq.schema_name, orphan_seq.sequence_name;
        EXECUTE format('DROP SEQUENCE IF EXISTS %I.%I', orphan_seq.schema_name, orphan_seq.sequence_name);
    END LOOP;
END
$$;



-- ################################################
-- ## 시스템 테이블 생성 
-- ################################################


-- #### 시스템 공통 코드 테이블 ####
-- # public.sys_common_code definition

-- Drop table

DROP TABLE IF EXISTS public.sys_common_code;

CREATE TABLE public.sys_common_code (
	grp_id varchar(44) NOT NULL, -- 코드 그룹 ID (예: GENDER, REGION)
	grp_nm varchar(80) NOT NULL, -- 코드 그룹 이름 (예: 성별, 지역)
	code_id varchar(36) NOT NULL, -- 코드 ID (예: M, F, 1000)
	code_nm varchar(64) NOT NULL, -- 코드 이름 (예: 남성, 여성, 컴퓨터)
	
	parent_grp_id varchar(40) NULL, -- 상위 그룹 ID (optional)
	parent_code_id varchar(40) NULL, -- 상위 코드 ID (optional) (동일 그룹 내 계층형 코드 구조)
	
	code_type bpchar(1) NOT NULL, -- 코드 타입 코드 타입: B(서비스용), A(관리자서비스용) S(시스템용)
	code_lvl int4 DEFAULT 1 NULL, -- 코드 계층 레벨
	sort_order int2 DEFAULT 0 NULL, -- 정렬 순서 (UI 정렬 등에 사용)
	use_yn bpchar(1) DEFAULT 'Y'::bpchar NULL, -- 사용 여부 (Y: 사용, N: 미사용)
	del_yn bpchar(1) DEFAULT 'N'::bpchar NULL, -- 삭제 여부: N(정상), Y(삭제)
	code_des varchar(255) NULL, -- 코드 설명
	memo varchar(255) NULL, -- 메모: 버전정등 기타 기록 정보
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 생성 시각 (UTC)
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 수정 시각 (UTC)
	deleted_at timestamptz NULL, -- 삭제 일시 (논리 삭제 시 기록)
	created_by varchar(40) NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
	updated_by varchar(40) NULL, -- 수정자 ID
	deleted_by varchar(40) NULL, -- 삭제 처리자 ID 또는 시스템
	CONSTRAINT pkey_sys_common_code PRIMARY KEY (grp_id, code_id)
);
CREATE INDEX idx_sys_common_code_grp_parent ON public.sys_common_code USING btree (grp_id, parent_code_id);
CREATE INDEX idx_sys_common_code_type_grp_sort ON public.sys_common_code USING btree (code_type, grp_id, code_lvl, sort_order);
COMMENT ON TABLE public.sys_common_code IS '시스템 공통 코드 테이블';

-- Column comments

COMMENT ON COLUMN public.sys_common_code.grp_id IS '코드 그룹 ID (예: GENDER, REGION)';
COMMENT ON COLUMN public.sys_common_code.grp_nm IS '코드 그룹 이름 (예: 성별, 지역)';
COMMENT ON COLUMN public.sys_common_code.parent_grp_id IS '상위 그룹 ID (optional)';
COMMENT ON COLUMN public.sys_common_code.code_id IS '코드 ID (예: M, F, 1000)';
COMMENT ON COLUMN public.sys_common_code.parent_code_id IS '상위 코드 ID (optional) (동일 그룹 내 계층형 코드 구조)';
COMMENT ON COLUMN public.sys_common_code.code_nm IS '코드 이름 (예: 남성, 여성, 컴퓨터)';
COMMENT ON COLUMN public.sys_common_code.code_type IS '코드 타입 코드 타입: B(서비스용), A(관리자서비스용) S(시스템용)';
COMMENT ON COLUMN public.sys_common_code.code_lvl IS '코드 계층 레벨';
COMMENT ON COLUMN public.sys_common_code.sort_order IS '정렬 순서 (UI 정렬 등에 사용)';
COMMENT ON COLUMN public.sys_common_code.use_yn IS '사용 여부 (Y: 사용, N: 미사용)';
COMMENT ON COLUMN public.sys_common_code.del_yn IS '삭제 여부: N(정상), Y(삭제)';
COMMENT ON COLUMN public.sys_common_code.code_des IS '코드 설명';
COMMENT ON COLUMN public.sys_common_code.memo IS '메모: 버전정등 기타 기록 정보';
COMMENT ON COLUMN public.sys_common_code.created_at IS '생성 시각 (UTC)';
COMMENT ON COLUMN public.sys_common_code.updated_at IS '수정 시각 (UTC)';
COMMENT ON COLUMN public.sys_common_code.deleted_at IS '삭제 일시 (논리 삭제 시 기록)';
COMMENT ON COLUMN public.sys_common_code.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.sys_common_code.updated_by IS '수정자 ID';
COMMENT ON COLUMN public.sys_common_code.deleted_by IS '삭제 처리자 ID 또는 시스템';



-- #### SYS-외부 연동 OPENAPI 정보 테이블 (IITP-> 외부 Sys) ####
-- # public.sys_ext_api_info definition

-- Drop table if table exists
DROP TABLE IF EXISTS public.sys_ext_api_info;

-- Create table
CREATE TABLE public.sys_ext_api_info (
	ext_api_id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	if_name varchar(60) NOT NULL, -- 연동 이름
	ext_sys varchar(20) NOT NULL, -- 연동 시스템 Code , "ext_sys_code" comm code 참조
	ext_url varchar(300) NOT NULL, -- 연동 기본 url
	auth varchar(200) NULL, --  연동 인증키 
	data_format varchar(20) NULL, -- 데이타 형식 Array형태, "data_format" common code ( 예: JSON, XML 등)
	latest_sync_time timestamptz NULL, -- 최근 데이터 수집 시간
	memo varchar(100) NULL,
	status bpchar(1) DEFAULT 'A'::bpchar NOT NULL, -- 상태 : "data_status" comm code (예:P/R/A/I/D)
	del_yn bpchar(1) DEFAULT 'N'::bpchar NOT NULL, -- 삭제여부 (Y: 삭제)
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	deleted_at timestamptz NULL, -- 삭제 일시 (논리 삭제 시 기록)
	created_by varchar(40) NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
	updated_by varchar(40) NULL, -- 데이터 수정자
	deleted_by varchar(40) NULL, -- 데이터 삭제자
	CONSTRAINT pkey_sys_ext_api_info PRIMARY KEY (ext_api_id)
);
CREATE UNIQUE INDEX uidx_sys_ext_api_info_if_name ON public.sys_ext_api_info USING btree (if_name);
CREATE INDEX idx_sys_ext_api_info_ext ON public.sys_ext_api_info USING btree (ext_sys);
COMMENT ON TABLE public.sys_ext_api_info IS 'SYS-외부 연동 open api  정보 테이블 (IITP-> 외부 Sys) ';

-- Column comments

COMMENT ON COLUMN public.sys_ext_api_info.ext_api_id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.sys_ext_api_info.if_name IS '연동 이름';
COMMENT ON COLUMN public.sys_ext_api_info.ext_sys IS '연동 시스템 Code , "ext_sys_code" comm code 참조';
COMMENT ON COLUMN public.sys_ext_api_info.ext_url IS '연동 기본 url';
COMMENT ON COLUMN public.sys_ext_api_info.auth IS '연동 인증키 ';
COMMENT ON COLUMN public.sys_ext_api_info.data_format IS '데이타 포멧 ( 예: JSON, XML 등)';
COMMENT ON COLUMN public.sys_ext_api_info.latest_sync_time IS '최근 데이터 수집 시간';
COMMENT ON COLUMN public.sys_ext_api_info.del_yn IS '삭제여부 (Y: 삭제)';
COMMENT ON COLUMN public.sys_ext_api_info.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.sys_ext_api_info.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.sys_ext_api_info.deleted_at IS '삭제 일시 (논리 삭제 시 기록)';
COMMENT ON COLUMN public.sys_ext_api_info.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.sys_ext_api_info.updated_by IS '데이터 수정자';
COMMENT ON COLUMN public.sys_ext_api_info.deleted_by IS '데이터 삭제자';




-- ################################################
-- ## Open Api User 인증 키 관련 테이블 생성 
-- ################################################


-- #### IITP Open Api User  정보 테이블 (Client -> IITP) ####

-- # public.open_api_user definition

DROP TABLE IF EXISTS public.open_api_user;


CREATE TABLE public.open_api_user (
	user_id BIGSERIAL NOT NULL, -- system id, 고유 식별자 (자동 증가)
	login_id VARCHAR(128) NOT NULL,  -- user login id(e-mail)
	password CHAR(60) NOT NULL,	 -- user login password (bcrypt Hassing)
	user_name VARCHAR(90) NOT NULL, -- user name
	
	status char(1) DEFAULT 'A'  NOT NULL, -- 데이터 상태,  "data_status" comm code 참조
	del_yn char(1) DEFAULT 'N'::bpchar NOT NULL, -- 삭제여부 (Y: 삭제)
	
	latest_key_created_at timestamptz, -- 마지막으로 KEY 발급받은 시간 
	latest_login_at timestamptz, -- latest login time 
	
	affiliation VARCHAR(200), -- user 소속
	note VARCHAR(600), -- 비고
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	deleted_at timestamptz NULL, -- 삭제 일시 (논리 삭제 시 기록)
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
	updated_by varchar(40) NULL, -- 데이터 수정자
	deleted_by varchar(40) NULL, -- 데이터 삭제자
	
	CONSTRAINT pkey_open_api_user PRIMARY KEY (user_id)
);

CREATE UNIQUE INDEX uidx_open_api_user_login ON public.open_api_user USING btree (login_id);
CREATE INDEX idx_open_api_user_name ON public.open_api_user USING btree (user_name);
COMMENT ON TABLE public.open_api_user IS 'IITP Open Api User 정보 테이블(IITP API 사용자)';

COMMENT ON COLUMN public.open_api_user.user_id IS ' system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.open_api_user.login_id IS 'User login id(e-mail)';
COMMENT ON COLUMN public.open_api_user.password IS 'User login password (bcrypt Hassing)';
COMMENT ON COLUMN public.open_api_user.user_name IS 'User name';

COMMENT ON COLUMN public.open_api_user.status IS '"data_status" comm code 참조';
COMMENT ON COLUMN public.open_api_user.del_yn IS '삭제여부 (Y: 삭제)';

COMMENT ON COLUMN public.open_api_user.affiliation IS 'User 소속';
COMMENT ON COLUMN public.open_api_user.note IS '비고';

COMMENT ON COLUMN public.open_api_user.latest_key_created_at IS '마지막으로 KEY 발급받은 시간';
COMMENT ON COLUMN public.open_api_user.latest_login_at IS '마지막 로그인 시각';

COMMENT ON COLUMN public.open_api_user.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.open_api_user.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.open_api_user.deleted_at IS '삭제 일시 (논리 삭제 시 기록)';
COMMENT ON COLUMN public.open_api_user.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.open_api_user.updated_by IS '데이터 수정자';
COMMENT ON COLUMN public.open_api_user.deleted_by IS '데이터 삭제자';



-- #### IITP Open Api Auth Key 정보 테이블 ####

-- # public.open_api_auth_key definition

DROP TABLE IF EXISTS public.open_api_auth_key ;
CREATE TABLE public.open_api_auth_key  (
	key_id BIGSERIAL NOT NULL, -- system id, 고유 식별자 (자동 증가)
	user_id int4 NOT NULL,  -- api user sys id. open_api_user.user_id
	auth_key VARCHAR(60) NOT NULL,	 -- api auth key
	active_yn char(1) DEFAULT 'Y'::bpchar NOT NULL , -- 활성화 여부 (Y:활성화)
	start_dt DATE,	 -- api auth key 유효 시작일
	end_dt DATE,	 -- api auth key 유효 종료일
	del_yn char(1) DEFAULT 'N'::bpchar NOT NULL, -- 삭제여부 (Y: 삭제)
	key_name VARCHAR(120) NOT NULL, -- api key name 
	key_desc VARCHAR(600) NOT NULL, -- api key 사용 목적 
	key_reject_reason VARCHAR(600),  --  api key 허가 거절 이유
	active_at timestamptz, -- key 활성화된 일시
	latest_acc_at timestamptz, -- latest access time 
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	deleted_at timestamptz NULL, -- 삭제 일시 (논리 삭제 시 기록)
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
	updated_by varchar(40) NULL, -- 데이터 수정자
	deleted_by varchar(40) NULL, -- 데이터 삭제자
	CONSTRAINT pkey_open_api_auth_key  PRIMARY KEY (key_id)
);
CREATE UNIQUE INDEX uidx_open_api_auth_key_authkey ON public.open_api_auth_key USING btree (auth_key);
CREATE INDEX idx_open_api_auth_key_user_date ON public.open_api_auth_key USING btree (user_id, start_dt, end_dt);
COMMENT ON TABLE public.open_api_auth_key IS 'IITP Open Api Auth Key 정보 테이블';


COMMENT ON COLUMN public.open_api_auth_key.key_id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.open_api_auth_key.user_id IS ' api user sys id. open_api_user.user_id';
COMMENT ON COLUMN public.open_api_auth_key.auth_key IS ' api auth key';
COMMENT ON COLUMN public.open_api_auth_key.active_yn IS '활성화 여부 (Y:활성화)';
COMMENT ON COLUMN public.open_api_auth_key.start_dt IS ' api auth key 유효 시작일';
COMMENT ON COLUMN public.open_api_auth_key.start_dt IS ' api auth key 유효 종료일';
COMMENT ON COLUMN public.open_api_auth_key.del_yn IS '삭제여부 (Y: 삭제)';

COMMENT ON COLUMN public.open_api_auth_key.key_name IS 'api key name';
COMMENT ON COLUMN public.open_api_auth_key.key_desc IS 'api key 사용 목적';
COMMENT ON COLUMN public.open_api_auth_key.key_reject_reason IS 'api key 허가 거절 이유';


COMMENT ON COLUMN public.open_api_auth_key.active_at IS 'key 활성화된 일시';
COMMENT ON COLUMN public.open_api_auth_key.latest_acc_at IS 'latest access time ';

COMMENT ON COLUMN public.open_api_auth_key.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.open_api_auth_key.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.open_api_auth_key.deleted_at IS '삭제 일시 (논리 삭제 시 기록)';
COMMENT ON COLUMN public.open_api_auth_key.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.open_api_auth_key.updated_by IS '데이터 수정자';
COMMENT ON COLUMN public.open_api_auth_key.deleted_by IS '데이터 삭제자';



-- ################################################
-- ## 기초 데이터 - KOSIS 원천 통계 데이터 수집 API 정보 테이블 생성
-- ################################################



-- #### [주의] 통계 데이터 수집으로 sys_stats_src_api_info 테이블의 데이터가 변경되면, sys_data_summary_info 테이블 데이터도 update 해야 함. 

-- # public.sys_stats_src_api_info definition
DROP TABLE IF EXISTS public.sys_stats_src_api_info;

CREATE TABLE public.sys_stats_src_api_info (
	stat_api_id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	ext_api_id int4 NOT NULL, -- 연동 시스템 정보 ID, sys_ext_api_info.ext_api_id
	
	status char(1) DEFAULT 'A'  NOT NULL, -- 데이터 상태,  "data_status" comm code 참조
	del_yn char(1) DEFAULT 'N'::bpchar NOT NULL, -- 삭제여부 (Y: 삭제)
	
	stat_title varchar(300) NOT NULL, -- 데이터명
	stat_tbl_id varchar(40) NOT NULL, -- 원데이터 통계 id
	
	use_base_url_yn char(1) NOT NULL, -- 기본 url 필요 여부(Y/N). "Y" 이면 이면 sys_ext_api_info.ext_url 사용
	api_data_url varchar(600) NOT NULL, -- 연동할 stas data API URL Info(json {"url":, "format":}), {API_AUTH_KEY}를 실제 Key로 치환, {PRD_CNT}를 몇년치 데이터를 가져올지 치환 
	api_meta_url varchar(400) ,          -- 연동할 stat meta API URL Info(json {"url":, "format":}), {API_AUTH_KEY}를 실제 Key로 치환  
	api_latest_chn_dt_url varchar(400) , -- 연동할 stat latest change date API URL Info(json {"url":, "format":}), {API_AUTH_KEY}를 실제 Key로 치환  
	
	intg_col_map jsonb NULL, -- 통합 테이블 칸 배치 규칙 (NULL=종전 규칙, v1.9.0). 키 c1|c2|c3|itm_id → 원본 칼럼 C1~C4|ITM|null, item_obj=메타에서 항목으로 다룰 분류 OBJ_ID

	latest_sync_time timestamptz NULL, -- 최근 데이터 수집 시간
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	deleted_at timestamptz NULL, -- 삭제 일시 (논리 삭제 시 기록)
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
	updated_by varchar(40) NULL, -- 데이터 수정자
	deleted_by varchar(40) NULL, -- 데이터 삭제자
	CONSTRAINT pkey_sys_st_src_api_info PRIMARY KEY (stat_api_id),
	CONSTRAINT chk_sys_st_src_api_info_intg_col_map CHECK (intg_col_map IS NULL OR jsonb_typeof(intg_col_map) = 'object')
);
CREATE UNIQUE INDEX uidx_sys_st_src_api_info_ext_id_tbl_id ON public.sys_stats_src_api_info USING btree (ext_api_id, stat_tbl_id);
COMMENT ON TABLE public.sys_stats_src_api_info IS '통계성 데이터 수집 API 정보';

-- Column comments
COMMENT ON COLUMN public.sys_stats_src_api_info.stat_api_id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.sys_stats_src_api_info.ext_api_id IS '연동 시스템 정보 ID, sys_ext_api_info.ext_api_id';

COMMENT ON COLUMN public.sys_stats_src_api_info.status IS '"data_status" comm code 참조';
COMMENT ON COLUMN public.sys_stats_src_api_info.del_yn IS '삭제여부 (Y: 삭제)';

COMMENT ON COLUMN public.sys_stats_src_api_info.stat_title IS '통계명';
COMMENT ON COLUMN public.sys_stats_src_api_info.stat_tbl_id IS '원데이터 통계 id';

COMMENT ON COLUMN public.sys_stats_src_api_info.use_base_url_yn IS '기본 url 필요 여부(Y/N). "Y" 이면 이면 sys_ext_api_info.ext_url 사용';
COMMENT ON COLUMN public.sys_stats_src_api_info.api_data_url IS '연동할 stas data API URL Inof(json {"url":, "format":}), {API_AUTH_KEY}를 실제 Key로 치환, {PRD_CNT}를 몇년치 데이터를 가져올지 치환';
COMMENT ON COLUMN public.sys_stats_src_api_info.api_meta_url IS '연동할 stat meta API URL Inof(json {"url":, "format":}), {API_AUTH_KEY}를 실제 Key로 치환';
COMMENT ON COLUMN public.sys_stats_src_api_info.api_latest_chn_dt_url IS '연동할 stat latest change date API URL Inof(json {"url":, "format":}), {API_AUTH_KEY}를 실제 Key로 치환';

COMMENT ON COLUMN public.sys_stats_src_api_info.intg_col_map IS '통합 테이블 칸 배치 규칙(jsonb, NULL=종전 규칙). 키 c1|c2|c3|itm_id → 원본 칼럼 C1~C4|ITM|null, item_obj=메타에서 항목으로 다룰 분류 OBJ_ID. 예: {"c3":null,"itm_id":"C3","item_obj":"D"}';
COMMENT ON COLUMN public.sys_stats_src_api_info.latest_sync_time IS '최근 데이터 수집 시간';
COMMENT ON COLUMN public.sys_stats_src_api_info.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.sys_stats_src_api_info.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.sys_stats_src_api_info.deleted_at IS '삭제 일시 (논리 삭제 시 기록)';
COMMENT ON COLUMN public.sys_stats_src_api_info.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.sys_stats_src_api_info.updated_by IS '데이터 수정자';
COMMENT ON COLUMN public.sys_stats_src_api_info.deleted_by IS '데이터 삭제자';


-- ################################################
-- ## 데이터 수집 배치 실행 기록·운영 설정 (v1.9.0)
-- ################################################

-- # public.sys_batch_run_log definition
DROP TABLE IF EXISTS public.sys_batch_run_log;

CREATE TABLE public.sys_batch_run_log (
    run_id        bigint GENERATED BY DEFAULT AS IDENTITY NOT NULL, -- system id, 고유 식별자 (자동 증가)
    ext_sys       varchar(40) NOT NULL,      -- 외부 시스템 식별자 (KOSIS, GBIS, ...) — 같은 값끼리 연속 실패·복구를 판단한다
    run_mode      varchar(10) NULL,          -- 실행 모드 (file: 파일 저장만 / db: 적재까지)
    run_scope     varchar(10) NULL,          -- 수집 범위 (ALL / PARTIAL)
    started_at    timestamptz NOT NULL,      -- 시작 시각
    finished_at   timestamptz NULL,          -- 종료 시각
    exit_code     smallint NOT NULL,         -- 종료 코드 (0 성공 / 2 일부 실패 / 1 치명적 오류)
    status        varchar(10) NOT NULL,      -- SUCCESS | PARTIAL | ERROR
    targets       int DEFAULT 0 NOT NULL,    -- 대상 건수
    ok_cnt        int DEFAULT 0 NOT NULL,    -- 성공 건수 (db 모드는 적재 성공, file 모드는 수집 성공)
    fail_cnt      int DEFAULT 0 NOT NULL,    -- 실패 건수 (수집 실패 + 적재 실패)
    failures      jsonb NULL,                -- 실패 목록 [{"id":통계표ID,"stage":"collect|db","reason":사유}]
    error_summary varchar(1000) NULL,        -- 실패 요약 한 줄 (배치 전체 오류 포함)
    alert_status  varchar(10) NULL,          -- 알림 처리 결과: SENT | SKIP | FAIL | NONE
    alert_detail  varchar(500) NULL,         -- 알림 처리 상세 (발송 대상 수, 건너뛴 이유, 실패 사유)
    created_at    timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
    CONSTRAINT pkey_sys_batch_run_log PRIMARY KEY (run_id)
);
CREATE INDEX idx_sys_batch_run_log_sys_started
    ON public.sys_batch_run_log USING btree (ext_sys, started_at DESC);

COMMENT ON TABLE  public.sys_batch_run_log IS '데이터 수집 배치 실행 기록 (실행 1회 = 1행)';
COMMENT ON COLUMN public.sys_batch_run_log.run_id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.sys_batch_run_log.ext_sys IS '외부 시스템 식별자 (sys_ext_api_info.ext_sys)';
COMMENT ON COLUMN public.sys_batch_run_log.run_mode IS '실행 모드 (file / db)';
COMMENT ON COLUMN public.sys_batch_run_log.run_scope IS '수집 범위 (ALL / PARTIAL)';
COMMENT ON COLUMN public.sys_batch_run_log.started_at IS '시작 시각';
COMMENT ON COLUMN public.sys_batch_run_log.finished_at IS '종료 시각';
COMMENT ON COLUMN public.sys_batch_run_log.exit_code IS '종료 코드 (0 성공 / 2 일부 실패 / 1 치명적 오류)';
COMMENT ON COLUMN public.sys_batch_run_log.status IS 'SUCCESS | PARTIAL | ERROR';
COMMENT ON COLUMN public.sys_batch_run_log.targets IS '대상 건수';
COMMENT ON COLUMN public.sys_batch_run_log.ok_cnt IS '성공 건수';
COMMENT ON COLUMN public.sys_batch_run_log.fail_cnt IS '실패 건수 (수집 실패 + 적재 실패)';
COMMENT ON COLUMN public.sys_batch_run_log.failures IS '실패 목록 [{"id","stage","reason"}]';
COMMENT ON COLUMN public.sys_batch_run_log.error_summary IS '실패 요약 한 줄';
COMMENT ON COLUMN public.sys_batch_run_log.alert_status IS '알림 처리 결과 (SENT / SKIP / FAIL / NONE)';
COMMENT ON COLUMN public.sys_batch_run_log.alert_detail IS '알림 처리 상세';
COMMENT ON COLUMN public.sys_batch_run_log.created_at IS '레코드 생성 시각';

-- # public.sys_ops_setting definition
DROP TABLE IF EXISTS public.sys_ops_setting;

CREATE TABLE public.sys_ops_setting (
    setting_key   varchar(60) NOT NULL,               -- 설정 키
    setting_value varchar(1000) DEFAULT '' NOT NULL,  -- 설정 값
    description   varchar(300) NULL,                  -- 설정 설명
    updated_at    timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 마지막 수정 시각
    updated_by    varchar(40) NULL,                   -- 마지막 수정자
    CONSTRAINT pkey_sys_ops_setting PRIMARY KEY (setting_key)
);
COMMENT ON TABLE  public.sys_ops_setting IS '운영 설정 (키/값)';
COMMENT ON COLUMN public.sys_ops_setting.setting_key IS '설정 키';
COMMENT ON COLUMN public.sys_ops_setting.setting_value IS '설정 값';
COMMENT ON COLUMN public.sys_ops_setting.description IS '설정 설명';
COMMENT ON COLUMN public.sys_ops_setting.updated_at IS '마지막 수정 시각';
COMMENT ON COLUMN public.sys_ops_setting.updated_by IS '마지막 수정자';






-- ################################################
-- ## 기초 데이터 - KOSIS 원천 통계 데이터 관련 테이블 생성
-- ################################################


-- # public.stats_src_data_info definition

-- First, delete the related foreign key link table.
--- FR_KEY with stats_src_data_info
-- KOSIS 원천 통계 데이터 
-- DROP TABLE IF EXISTS public.stats_kosis_origin_data;
-- DROP TABLE IF EXISTS public.stats_kosis_metadata_code;

-- 주거 자립 현황
DROP TABLE IF EXISTS public.stats_dis_reg_natl_by_new;
DROP TABLE IF EXISTS public.stats_dis_reg_sido_by_type_sev_gen;
DROP TABLE IF EXISTS public.stats_dis_reg_natl_by_age_type_sev_gen;
DROP TABLE IF EXISTS public.stats_dis_life_supp_need_lvl;
DROP TABLE IF EXISTS public.stats_dis_life_maincarer;
DROP TABLE IF EXISTS public.stats_dis_life_primcarer;
DROP TABLE IF EXISTS public.stats_dis_life_supp_field;
-- 건강 관리 현황
DROP TABLE IF EXISTS public.stats_dis_hlth_medical_usage;
DROP TABLE IF EXISTS public.stats_dis_hlth_disease_cost_sub;
DROP TABLE IF EXISTS public.stats_dis_hlth_sport_exec_type;
DROP TABLE IF EXISTS public.stats_dis_hlth_exrc_best_aid;
-- 보조기기 사용 현황
DROP TABLE IF EXISTS public.stats_dis_aid_device_usage;
DROP TABLE IF EXISTS public.stats_dis_aid_device_need;
-- 진로 교육 현황
DROP TABLE IF EXISTS public.stats_dis_edu_voca_exec;
DROP TABLE IF EXISTS public.stats_dis_edu_voca_exec_way;
-- 고용 현황
DROP TABLE IF EXISTS public.stats_dis_emp_natl;
DROP TABLE IF EXISTS public.stats_dis_emp_natl_public;
DROP TABLE IF EXISTS public.stats_dis_emp_natl_private;
DROP TABLE IF EXISTS public.stats_dis_emp_natl_gov_org;
DROP TABLE IF EXISTS public.stats_dis_emp_natl_dis_type_sev;
DROP TABLE IF EXISTS public.stats_dis_emp_natl_dis_type_indust;
-- 사회망 현황
DROP TABLE IF EXISTS public.stats_dis_soc_partic_freq;
DROP TABLE IF EXISTS public.stats_dis_soc_contact_cntfreq;
-- 편의 시설 제공 현황
DROP TABLE IF EXISTS public.stats_dis_fclty_welfare_usage; 
 

-- Drop table

-- #### [주의] 통계 데이터 수집으로 sys_stats_src_api_info, stats_src_data_info 테이블의 데이터가 변경되면, sys_data_summary_info 테이블 데이터도 update 해야 함. 

DROP TABLE IF EXISTS public.stats_src_data_info;

-- Create table
--- dt 타입을 명시하는 것이 필요할 것 같음( 특정 통계는 dt가 string 인 경우가 존재, 대부분은 숫자형(NUMERIC(15,3)) )
CREATE TABLE public.stats_src_data_info (
	src_data_id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	ext_api_id int4 NOT NULL, -- 연동 시스템 정보 ID, sys_ext_api_info.ext_api_id
	ext_sys varchar(10) NULL, -- 데이터 수집한 외부 시스템 코드, "ext_sys_code" comm code 참조. ext_api_id.ext_sys_code 코드와 동일
	stat_api_id int4 NOT NULL, -- 데이터 수집 API 정보 ID, sys_stats_src_api_info.stat_api_id
	
	intg_tbl_id VARCHAR(50) NOT NULL,           -- 데이터 동합할 내부 db table id
	
	stat_title varchar(300) NOT NULL, -- 데이터명
	stat_org_id varchar(12) NOT NULL, -- 작성기관 코드 , "stats_src_orgId" comm code 참조
	stat_survey_name varchar(300) NOT NULL, -- 조사명
    stat_pub_dt varchar(12) NOT NULL, -- 작성시점
	
	periodicity varchar(10) not NULL, -- 데이터 수집 주기 (예: 년,2년...)
	collect_start_dt varchar(12) NOT NULL, -- 데이터 수집 기간-시작 (예: 2019-01 ~ 2024-12 이면 2019-01)
	collect_end_dt varchar(12) NOT NULL, -- 데이터 수집 기간-종료 (예: 2019-01 ~ 2024-12 이면 2024-12)
	
	stat_tbl_id varchar(40) NOT NULL, -- 원데이터 통계 id
	stat_tbl_name varchar(300) NOT NULL, -- 원데이터 통계표명

	
	stat_latest_chn_dt varchar(12) NOT NULL, -- 수집기관 최종 자료갱신일 (예:2024-07-19)
	stat_data_ref_dt varchar(12) NULL, -- KOSIS 통계 데이터를 iitp 시스템에서 마지막 수집/참조 일자 (예:2024-07-19)
	
	avail_cat_cols varchar(40) NULL, -- 사용가능한 Categories (c1~c3) 예: "["c1","c2"]"
	
	status char(1) DEFAULT 'A'  NOT NULL, -- 데이터 상태,  "data_status" comm code 참조
	del_yn bpchar(1) DEFAULT 'N'::bpchar NOT NULL, -- 삭제여부 (Y: 삭제)
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	deleted_at timestamptz NULL, -- 삭제 일시 (논리 삭제 시 기록)
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
	updated_by varchar(40) NULL, -- 데이터 수정자
	deleted_by varchar(40) NULL, -- 데이터 삭제자
	CONSTRAINT pkey_st_src_data_info PRIMARY KEY (src_data_id)
);
CREATE UNIQUE INDEX uidx_st_src_data_info_title ON public.stats_src_data_info USING btree (stat_title );
CREATE UNIQUE INDEX uidx_st_src_data_info_ext_id_tbl_id ON public.stats_src_data_info USING btree (ext_api_id, stat_tbl_id );
COMMENT ON TABLE public.stats_src_data_info IS '통계성 데이터 수집 소스 데이터 정보';

-- Column comments

COMMENT ON COLUMN public.stats_src_data_info.src_data_id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_src_data_info.ext_api_id IS '연동 시스템 정보 ID, sys_ext_api_info.ext_api_id';
COMMENT ON COLUMN public.stats_src_data_info.ext_sys IS '데이터 수집한 외부 시스템 코드, "ext_sys_code" comm code 참조. ext_api_id.ext_sys_code 코드와 동일';
COMMENT ON COLUMN public.stats_src_data_info.stat_api_id IS '데이터 수집 API 정보 ID, sys_stats_src_api_info.stat_api_id';


COMMENT ON COLUMN public.stats_src_data_info.intg_tbl_id IS '데이터 동합할 내부 db table id';
COMMENT ON COLUMN public.stats_src_data_info.stat_title IS '통계명';
COMMENT ON COLUMN public.stats_src_data_info.stat_org_id IS '작성기관 코드 , "stats_src_orgId" comm code 참조';
COMMENT ON COLUMN public.stats_src_data_info.stat_survey_name IS '조사명';
COMMENT ON COLUMN public.stats_src_data_info.periodicity IS '데이터 수집 주기  (예: 년,2년...)';
COMMENT ON COLUMN public.stats_src_data_info.collect_start_dt IS '데이터 수집 기간-시작 (예: 2019-01 ~ 2024-12 이면 2019-01)';
COMMENT ON COLUMN public.stats_src_data_info.collect_end_dt IS '데이터 수집 기간-종료 (예: 2019-01 ~ 2024-12 이면 2024-12)';
COMMENT ON COLUMN public.stats_src_data_info.stat_tbl_id IS '원데이터 통계 id';
COMMENT ON COLUMN public.stats_src_data_info.stat_tbl_name IS '원데이터 통계표명';
COMMENT ON COLUMN public.stats_src_data_info.stat_latest_chn_dt IS '수집기관 최종 자료갱신일 (예:2024-07-19)';
COMMENT ON COLUMN public.stats_src_data_info.stat_data_ref_dt IS 'KOSIS 통계 데이터를 iitp 시스템에서 마지막 수집/참조 일자';
COMMENT ON COLUMN public.stats_src_data_info.avail_cat_cols IS '사용가능한 Categories (c1~c3) 예: "["c1","c2"]"';


COMMENT ON COLUMN public.stats_src_data_info.status IS '"data_status" comm code 참조';
COMMENT ON COLUMN public.stats_src_data_info.del_yn IS '삭제여부 (Y: 삭제)';

COMMENT ON COLUMN public.stats_src_data_info.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_src_data_info.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_src_data_info.deleted_at IS '삭제 일시 (논리 삭제 시 기록)';
COMMENT ON COLUMN public.stats_src_data_info.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_src_data_info.updated_by IS '데이터 수정자';
COMMENT ON COLUMN public.stats_src_data_info.deleted_by IS '데이터 삭제자';



-- #### KOSIS 원천 통계 데이터의 분류/항목 코드 정보 ####

-- # public.stats_kosis_metadata_code definition

-- Drop table if table exists
DROP TABLE IF EXISTS public.stats_kosis_metadata_code;

CREATE TABLE stats_kosis_metadata_code (
    id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
    src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
    tbl_id VARCHAR(40) NOT NULL,           -- 통계표ID
    
    obj_id VARCHAR(40) NOT null	,	-- 분류 ID
    obj_nm VARCHAR(300) NOT NULL,	-- 분류명 (한글)
   
    itm_id VARCHAR(40) NOT NULL,	-- 자료코드 ID
    itm_nm VARCHAR(300) NOT NULL,	-- 자료코드명 (한글)
    
    up_itm_id VARCHAR(40),			-- 상위 자료코드 ID
    obj_id_sn SMALLINT,				-- 분류값 순번
    
    unit_id VARCHAR(40),			-- 단위 ID
    unit_nm VARCHAR(20),			-- 
   
    stat_latest_chn_dt date,         -- 수집기관 최종 자료갱신일 (예:2024-07-19)
    
    created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
    created_by VARCHAR(50),
    updated_by VARCHAR(50),
    CONSTRAINT pkey_st_kosis_metadata_code PRIMARY KEY (id)
);

CREATE UNIQUE INDEX uidx_st_kosis_metadata_code_obj_itm_id_latest ON public.stats_kosis_metadata_code USING btree (src_data_id, tbl_id, obj_id, itm_id, stat_latest_chn_dt);

COMMENT ON TABLE public.stats_kosis_metadata_code IS '수집해 온 KOSIS 원천 통계 데이터의 분류/항목 코드 정보';

COMMENT ON COLUMN public.stats_kosis_metadata_code.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_kosis_metadata_code.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_kosis_metadata_code.tbl_id IS '통계표 ID';

COMMENT ON COLUMN public.stats_kosis_metadata_code.obj_id IS '분류 ID';
COMMENT ON COLUMN public.stats_kosis_metadata_code.obj_nm IS '분류명 (한글)';
COMMENT ON COLUMN public.stats_kosis_metadata_code.itm_id IS '자료코드 ID';
COMMENT ON COLUMN public.stats_kosis_metadata_code.itm_nm IS '자료코드명 (한글)';

COMMENT ON COLUMN public.stats_kosis_metadata_code.up_itm_id IS '상위 자료코드 ID';
COMMENT ON COLUMN public.stats_kosis_metadata_code.obj_id_sn IS '분류값 순번';
COMMENT ON COLUMN public.stats_kosis_metadata_code.unit_id IS '단위 ID';
COMMENT ON COLUMN public.stats_kosis_metadata_code.unit_nm IS '단위명 (한글)';

COMMENT ON COLUMN public.stats_kosis_metadata_code.stat_latest_chn_dt IS '수집기관 최종 자료갱신일 (예:2024-07-19)';

COMMENT ON COLUMN public.stats_kosis_metadata_code.created_at IS '생성 일시';
COMMENT ON COLUMN public.stats_kosis_metadata_code.created_by IS '생성자';
COMMENT ON COLUMN public.stats_kosis_metadata_code.updated_at IS '최종 수정 일시';
COMMENT ON COLUMN public.stats_kosis_metadata_code.updated_by IS '최종 수정자';



-- #### KOSIS 원천 통계 데이터 ####

-- # public.stats_kosis_origin_data definition

-- Drop table if table exists
DROP TABLE IF EXISTS public.stats_kosis_origin_data;

-- Create table
CREATE TABLE stats_kosis_origin_data (
    id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
    src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
    
    
    org_id int2 NOT NULL,           -- 기관코드
    tbl_id VARCHAR(40) NOT NULL,           -- 통계표ID
    tbl_nm VARCHAR(300) NOT NULL,          -- 통계표명
	
    c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), c4 VARCHAR(24), -- 분류값 ID1 ~ 4, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류'
	
    c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), c4_obj_nm VARCHAR(300), -- 분류명1 ~ 4
	
    c1_nm VARCHAR(300) NOT NULL, c2_nm VARCHAR(300), c3_nm VARCHAR(300), c4_nm VARCHAR(300), -- 분류값 명1 ~ 4

	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    itm_nm VARCHAR(300) NOT NULL,         -- 항목명
    
    unit_nm VARCHAR(20),                 -- 단위명
	
    prd_se VARCHAR(2) NOT NULL,                    -- 수록주기
    prd_de VARCHAR(10) NOT NULL,                     -- 수록시점
	
    dt  VARCHAR(100)  NOT NULL,                       -- 수치 값
	
    lst_chn_de VARCHAR(10),                 -- 데이터별 최종수정일 (예:2024-07-19)
  
    stat_latest_chn_dt VARCHAR(10),         -- 수집기관 최종 자료갱신일 (예:2024-07-19)
    data_ref_dt date NULL, 					-- KOSIS 통계 데이터를 iitp 시스템에서 마지막 수집/참조 일자
    
    created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
    created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조
    
	CONSTRAINT pkey_stats_kosis_org_data PRIMARY KEY (id)
);

CREATE INDEX idx_st_kosis_org_data_src_data_org_tbl_id ON public.stats_kosis_origin_data USING btree (src_data_id, org_id,tbl_id );
CREATE INDEX idx_st_kosis_org_data_src_data_latest_chn_dt ON public.stats_kosis_origin_data USING btree (src_data_id, stat_latest_chn_dt );
COMMENT ON TABLE public.stats_kosis_origin_data IS '수집해 온 KOSIS 원천 통계 데이터';


-- 필드별 COMMENT 추가
COMMENT ON COLUMN public.stats_kosis_origin_data.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_kosis_origin_data.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';


COMMENT ON COLUMN public.stats_kosis_origin_data.org_id IS '기관 코드';
COMMENT ON COLUMN public.stats_kosis_origin_data.tbl_id IS '통계표 ID';
COMMENT ON COLUMN public.stats_kosis_origin_data.tbl_nm IS '통계표명';

COMMENT ON COLUMN public.stats_kosis_origin_data.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_kosis_origin_data.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_kosis_origin_data.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_kosis_origin_data.c4 IS '분류값 ID4, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';


COMMENT ON COLUMN public.stats_kosis_origin_data.c1_obj_nm IS '분류명1';
COMMENT ON COLUMN public.stats_kosis_origin_data.c2_obj_nm IS '분류명2';
COMMENT ON COLUMN public.stats_kosis_origin_data.c3_obj_nm IS '분류명3';
COMMENT ON COLUMN public.stats_kosis_origin_data.c4_obj_nm IS '분류명4';


COMMENT ON COLUMN public.stats_kosis_origin_data.c1_nm IS '분류값 명1';
COMMENT ON COLUMN public.stats_kosis_origin_data.c2_nm IS '분류값 명2';
COMMENT ON COLUMN public.stats_kosis_origin_data.c3_nm IS '분류값 명3';
COMMENT ON COLUMN public.stats_kosis_origin_data.c4_nm IS '분류값 명4';

COMMENT ON COLUMN public.stats_kosis_origin_data.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';
COMMENT ON COLUMN public.stats_kosis_origin_data.itm_nm IS '항목명, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_kosis_origin_data.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_kosis_origin_data.prd_se IS '수록주기';
COMMENT ON COLUMN public.stats_kosis_origin_data.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_kosis_origin_data.dt IS '수치 값';

COMMENT ON COLUMN public.stats_kosis_origin_data.lst_chn_de IS '데이터별 최종수정일 (예:2024-07-19)';
COMMENT ON COLUMN public.stats_kosis_origin_data.stat_latest_chn_dt IS '수집기관 최종 자료갱신일 (예:2024-07-19)';

COMMENT ON COLUMN public.stats_kosis_origin_data.data_ref_dt IS 'KOSIS 통계 데이터를 iitp 시스템에서 마지막 수집/참조 일자 (예:2024-07-19)';

COMMENT ON COLUMN public.stats_kosis_origin_data.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_kosis_origin_data.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';



-- ################################################
-- ## 기초 데이터 - 통합된 KOSIS 통계 데이터 관련 테이블 생성
-- ################################################


-- #### 주거 자립 현황 ####

-- # public.stats_dis_reg_natl_by_new definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_reg_natl_by_new;

CREATE TABLE public.stats_dis_reg_natl_by_new (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3

    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID, 
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_reg_natl_by_new PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_reg_natl_by_new_year_c1t3 ON public.stats_dis_reg_natl_by_new USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_reg_natl_by_new IS '기초-주거 자립 현황- 전국 장애인 신규등록 장애인 현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_new.updated_by IS '데이터 수정자';


-- public.stats_dis_reg_natl_by_new foreign keys

ALTER TABLE public.stats_dis_reg_natl_by_new ADD CONSTRAINT fk_st_dis_reg_natl_by_new FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_reg_natl_by_age_type_sev_gen definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_reg_natl_by_age_type_sev_gen;

CREATE TABLE public.stats_dis_reg_natl_by_age_type_sev_gen (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_reg_natl_by_age_type_sev_gen PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_reg_natl_by_age_type_sev_gen_year_c1t3 ON public.stats_dis_reg_natl_by_age_type_sev_gen USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_reg_natl_by_age_type_sev_gen IS '기초-주거 자립 현황-전국 연령별,장애등급별,성별 등록장애인수';

-- Column comments

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_reg_natl_by_age_type_sev_gen.updated_by IS '데이터 수정자';


-- public.stats_dis_reg_natl_by_age_type_sev_gen foreign keys

ALTER TABLE public.stats_dis_reg_natl_by_age_type_sev_gen ADD CONSTRAINT fk_st_dis_reg_natl_by_age_type_sev_gen FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_reg_sido_by_type_sev_gen definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_reg_sido_by_type_sev_gen;

CREATE TABLE public.stats_dis_reg_sido_by_type_sev_gen (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_reg_sido_by_type_sev_gen PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_reg_sido_by_type_sev_gen_year_c1t3 ON public.stats_dis_reg_sido_by_type_sev_gen USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_reg_sido_by_type_sev_gen IS '기초-주거 자립 현황-시도별,장애유형별,장애정도별,성별 등록장애인수';

-- Column comments

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_reg_sido_by_type_sev_gen.updated_by IS '데이터 수정자';


-- public.stats_dis_reg_sido_by_type_sev_gen foreign keys

ALTER TABLE public.stats_dis_reg_sido_by_type_sev_gen ADD CONSTRAINT fk_st_dis_reg_sido_by_type_sev_gen FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_life_supp_need_lvl definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_life_supp_need_lvl;

CREATE TABLE public.stats_dis_life_supp_need_lvl (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_life_supp_need_lvl PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_life_supp_need_lvl_year_c1t3 ON public.stats_dis_life_supp_need_lvl USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_life_supp_need_lvl IS '기초-주거 자립 현황-일상생활 필요 지원 정도';

-- Column comments

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_life_supp_need_lvl.updated_by IS '데이터 수정자';


-- public.stats_dis_life_supp_need_lvl foreign keys

ALTER TABLE public.stats_dis_life_supp_need_lvl ADD CONSTRAINT fk_st_dis_life_supp_need_lvl FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_life_maincarer definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_life_maincarer;

CREATE TABLE public.stats_dis_life_maincarer (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_life_maincarer PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_life_maincarer_year_c1t3 ON public.stats_dis_life_maincarer USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_life_maincarer IS '기초-주거 자립 현황-주로 지원해주는 사람의 유형';

-- Column comments

COMMENT ON COLUMN public.stats_dis_life_maincarer.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_life_maincarer.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_life_maincarer.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_life_maincarer.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_maincarer.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_maincarer.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_life_maincarer.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_life_maincarer.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_life_maincarer.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_life_maincarer.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_life_maincarer.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_life_maincarer.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_life_maincarer.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_life_maincarer.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_life_maincarer.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_life_maincarer.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_life_maincarer.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_life_maincarer.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_life_maincarer.updated_by IS '데이터 수정자';


-- public.stats_dis_life_maincarer foreign keys

ALTER TABLE public.stats_dis_life_maincarer ADD CONSTRAINT fk_st_dis_life_maincarer FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_life_primcarer definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_life_primcarer;

CREATE TABLE public.stats_dis_life_primcarer (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_life_primcarer PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_life_primcarer_year_c1t3 ON public.stats_dis_life_primcarer USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_life_primcarer  IS '기초-주거 자립 현황-일상생활 도와주는 사람(1순위)';

-- Column comments

COMMENT ON COLUMN public.stats_dis_life_primcarer.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_life_primcarer.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_life_primcarer.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_life_primcarer.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_primcarer.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_primcarer.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_life_primcarer.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_life_primcarer.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_life_primcarer.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_life_primcarer.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_life_primcarer.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_life_primcarer.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_life_primcarer.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_life_primcarer.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_life_primcarer.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_life_primcarer.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_life_primcarer.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_life_primcarer.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_life_primcarer.updated_by IS '데이터 수정자';


-- public.stats_dis_life_primcarer foreign keys

ALTER TABLE public.stats_dis_life_primcarer ADD CONSTRAINT fk_st_dis_life_primcarer FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);


-- # public.stats_dis_life_supp_field definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_life_supp_field;

CREATE TABLE public.stats_dis_life_supp_field (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_life_supp_field PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_life_supp_field_year_c1t3 ON public.stats_dis_life_supp_field USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_life_supp_field  IS '기초-주거 자립 현황-도움받는 분야';

-- Column comments

COMMENT ON COLUMN public.stats_dis_life_supp_field.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_life_supp_field.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_life_supp_field.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_life_supp_field.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_supp_field.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_life_supp_field.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_life_supp_field.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_life_supp_field.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_life_supp_field.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_life_supp_field.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_life_supp_field.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_life_supp_field.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_life_supp_field.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_life_supp_field.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_life_supp_field.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_life_supp_field.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_life_supp_field.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_life_supp_field.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_life_supp_field.updated_by IS '데이터 수정자';


-- public.stats_dis_life_supp_field foreign keys

ALTER TABLE public.stats_dis_life_supp_field ADD CONSTRAINT fk_st_dis_life_supp_field FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);




-- #### 건강 관리 현황 ####

-- # public.stats_dis_hlth_medical_usage definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_hlth_medical_usage;

CREATE TABLE public.stats_dis_hlth_medical_usage (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1 ~ 3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
	
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_hlth_medi_usage PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_hlth_medi_usageyear_c1t3 ON public.stats_dis_hlth_medical_usage USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_hlth_medical_usage IS '기초-건강 관리 현황-장애인 의료이용 현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_hlth_medical_usage.updated_by IS '데이터 수정자';


-- public.stats_dis_hlth_medical_usage foreign keys

ALTER TABLE public.stats_dis_hlth_medical_usage ADD CONSTRAINT fk_st_dis_hlth_medi_usage FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);


-- # public.stats_dis_hlth_disease_cost_sub definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_hlth_disease_cost_sub;

CREATE TABLE public.stats_dis_hlth_disease_cost_sub (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1 ~ 3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
	
	dt  VARCHAR(100)  NOT NULL,                       -- 수치 값
    -- dt  NUMERIC(15,3)  NOT NULL,                       -- 수치 값
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_hlth_dcost_sub PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_hlth_dcost_subyear_c1t3 ON public.stats_dis_hlth_disease_cost_sub USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_hlth_disease_cost_sub IS '기초-건강 관리 현황-장애인 장애유형별 다빈도질환별 진료비현황: 소분류 (maj(대)/mid(중)/sub(소))';

-- Column comments

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_hlth_disease_cost_sub.updated_by IS '데이터 수정자';


-- public.stats_dis_hlth_disease_cost_sub foreign keys

ALTER TABLE public.stats_dis_hlth_disease_cost_sub ADD CONSTRAINT fk_st_dis_hlth_dcost_sub FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);


-- # public.stats_dis_hlth_sport_exec_type definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_hlth_sport_exec_type;

CREATE TABLE public.stats_dis_hlth_sport_exec_type (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1 ~ 3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
	
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_hlth_sport_exec_type PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_hlth_sport_exec_type_year_c1t3 ON public.stats_dis_hlth_sport_exec_type USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_hlth_sport_exec_type IS '기초-건강 관리 현황-장애인 생활체육 실행 유형';

-- Column comments

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_hlth_sport_exec_type.updated_by IS '데이터 수정자';


-- public.stats_dis_hlth_sport_exec_type foreign keys

ALTER TABLE public.stats_dis_hlth_sport_exec_type ADD CONSTRAINT fk_st_dis_hlth_sport_exec_type FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);


-- # public.stats_dis_hlth_exrc_best_aid definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_hlth_exrc_best_aid;

CREATE TABLE public.stats_dis_hlth_exrc_best_aid (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1 ~ 3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
	
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_hlth_exrc_best_aid PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_hlth_exrc_best_aid_year_c1t3 ON public.stats_dis_hlth_exrc_best_aid USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_hlth_exrc_best_aid IS '기초-건강 관리 현황-운동 시 가장 도움이 되는 지원 사항';

-- Column comments

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_hlth_exrc_best_aid.updated_by IS '데이터 수정자';


-- public.stats_dis_hlth_exrc_best_aid foreign keys

ALTER TABLE public.stats_dis_hlth_exrc_best_aid ADD CONSTRAINT fk_st_dis_hlth_exrc_best_aid FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);




-- #### 보조기기 사용 현황 ####

-- # public.stats_dis_aid_device_usage definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_aid_device_usage;

CREATE TABLE public.stats_dis_aid_device_usage (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
	
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_aid_device_usage PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_aid_device_usage_year_c1t3 ON public.stats_dis_aid_device_usage USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_aid_device_usage IS '기초-보조기기 사용 현황-장애인보조기기 사용여부';

-- Column comments

COMMENT ON COLUMN public.stats_dis_aid_device_usage.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_aid_device_usage.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_aid_device_usage.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_aid_device_usage.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_aid_device_usage.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_aid_device_usage.updated_by IS '데이터 수정자';


-- public.stats_dis_aid_device_usage foreign keys

ALTER TABLE public.stats_dis_aid_device_usage ADD CONSTRAINT fk_st_dis_aid_device_usage FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);


-- # public.stats_dis_aid_device_need definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_aid_device_need;

CREATE TABLE public.stats_dis_aid_device_need (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_aid_device_need PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_aid_device_need_year_c1t3 ON public.stats_dis_aid_device_need USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_aid_device_need IS '기초-보조기기 사용 현황-장애인보조기기 필요여부';

-- Column comments

COMMENT ON COLUMN public.stats_dis_aid_device_need.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_aid_device_need.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_aid_device_need.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_aid_device_need.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_aid_device_need.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_aid_device_need.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_aid_device_need.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_aid_device_need.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_aid_device_need.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_aid_device_need.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_aid_device_need.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_aid_device_need.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_aid_device_need.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_aid_device_need.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_aid_device_need.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_aid_device_need.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_aid_device_need.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_aid_device_need.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_aid_device_need.updated_by IS '데이터 수정자';


-- public.stats_dis_aid_device_need foreign keys

ALTER TABLE public.stats_dis_aid_device_need ADD CONSTRAINT fk_st_dis_aid_device_need FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);





-- #### 진로 교육 현황 ####


-- # public.stats_dis_edu_voca_exec definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_edu_voca_exec;

CREATE TABLE public.stats_dis_edu_voca_exec (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_edu_voca_exec PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_edu_voca_exec_year_c1t3 ON public.stats_dis_edu_voca_exec USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_edu_voca_exec IS '기초-진로 교육 현황-장애인 진로 및 직업교육 실시 여부';

-- Column comments

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_edu_voca_exec.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_edu_voca_exec.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_edu_voca_exec.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec.updated_by IS '데이터 수정자';


-- public.stats_dis_edu_voca_exec foreign keys

ALTER TABLE public.stats_dis_edu_voca_exec ADD CONSTRAINT fk_st_dis_edu_voca_exec FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_edu_voca_exec_way definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_edu_voca_exec_way;

CREATE TABLE public.stats_dis_edu_voca_exec_way (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_edu_voca_exec_way PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_edu_voca_exec_way_year_c1t3 ON public.stats_dis_edu_voca_exec_way USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_edu_voca_exec_way IS '기초-진로 교육 현황-장애인 진로 및 직업교육 운영 방법';

-- Column comments

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_edu_voca_exec_way.updated_by IS '데이터 수정자';


-- public.stats_dis_edu_voca_exec_way foreign keys

ALTER TABLE public.stats_dis_edu_voca_exec_way ADD CONSTRAINT fk_st_dis_edu_voca_exec_way FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);





-- #### 고용 현황 ####

-- # public.stats_dis_emp_natl definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_emp_natl;

CREATE TABLE public.stats_dis_emp_natl (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_emp_natl PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emp_natl_year_c1t3 ON public.stats_dis_emp_natl USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_emp_natl IS '기초-고용 현황-장애인 근로자 고용현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_emp_natl.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_emp_natl.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_emp_natl.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_emp_natl.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_emp_natl.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_emp_natl.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_emp_natl.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_emp_natl.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_emp_natl.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_emp_natl.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_emp_natl.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_emp_natl.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_emp_natl.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_emp_natl.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_emp_natl.updated_by IS '데이터 수정자';


-- public.stats_dis_emp_natl foreign keys

ALTER TABLE public.stats_dis_emp_natl ADD CONSTRAINT fk_st_dis_emp_natl FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_emp_natl_public definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_emp_natl_public;

CREATE TABLE public.stats_dis_emp_natl_public (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_emp_natl_pub PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emp_natl_pub_year_c1t3 ON public.stats_dis_emp_natl_public USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_emp_natl_public IS '기초-고용 현황-공공기관 장애인고용 현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_emp_natl_public.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_emp_natl_public.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_public.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_public.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_emp_natl_public.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_emp_natl_public.updated_by IS '데이터 수정자';


-- public.stats_dis_emp_natl_public foreign keys

ALTER TABLE public.stats_dis_emp_natl_public ADD CONSTRAINT fk_st_dis_emp_natl_pub FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_emp_natl_private definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_emp_natl_private;

CREATE TABLE public.stats_dis_emp_natl_private (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_emp_natl_priv PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emp_natl_priv_year_c1t3 ON public.stats_dis_emp_natl_private USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_emp_natl_private IS '기초-고용 현황-민간기업 장애인고용 현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_emp_natl_private.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_emp_natl_private.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_private.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_private.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_emp_natl_private.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_emp_natl_private.updated_by IS '데이터 수정자';


-- public.stats_dis_emp_natl_private foreign keys

ALTER TABLE public.stats_dis_emp_natl_private ADD CONSTRAINT fk_st_dis_emp_natl_priv FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_emp_natl_gov_org definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_emp_natl_gov_org;

CREATE TABLE public.stats_dis_emp_natl_gov_org (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_emp_natl_gov_org PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emp_natl_gov_org_year_c1t3 ON public.stats_dis_emp_natl_gov_org USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_emp_natl_gov_org IS '기초-고용 현황-정부부문 장애인고용 현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_emp_natl_gov_org.updated_by IS '데이터 수정자';


-- public.stats_dis_emp_natl_gov_org foreign keys

ALTER TABLE public.stats_dis_emp_natl_gov_org ADD CONSTRAINT fk_st_dis_emp_natl_gov_org FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_emp_natl_dis_type_sev definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_emp_natl_dis_type_sev;

CREATE TABLE public.stats_dis_emp_natl_dis_type_sev (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_emp_natl_dis_ty_sev PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emp_natl_dis_ty_sev_year_c1t3 ON public.stats_dis_emp_natl_dis_type_sev USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_emp_natl_dis_type_sev IS '기초-고용 현황-장애유형 및 장애정도별 장애인 근로자 고용현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_sev.updated_by IS '데이터 수정자';


-- public.stats_dis_emp_natl_dis_type_sev foreign keys

ALTER TABLE public.stats_dis_emp_natl_dis_type_sev ADD CONSTRAINT fk_st_dis_emp_natl_dis_ty_sev FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_emp_natl_dis_type_indust definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_emp_natl_dis_type_indust;

CREATE TABLE public.stats_dis_emp_natl_dis_type_indust (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_emp_natl_dis_ty_ind PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emp_natl_dis_ty_ind_year_c1t3 ON public.stats_dis_emp_natl_dis_type_indust USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_emp_natl_dis_type_indust IS '기초-고용 현황-장애유형 및 산업별 장애인 근로자 고용현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_emp_natl_dis_type_indust.updated_by IS '데이터 수정자';


-- public.stats_dis_emp_natl_dis_type_indust foreign keys

ALTER TABLE public.stats_dis_emp_natl_dis_type_indust ADD CONSTRAINT fk_st_dis_emp_natl_dis_ty_ind FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- #### 사회망 현황 ####


-- # public.stats_dis_soc_partic_freq definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_soc_partic_freq;

CREATE TABLE public.stats_dis_soc_partic_freq (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_soc_partic_freq PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_soc_partic_freq_year_c1t3 ON public.stats_dis_soc_partic_freq USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_soc_partic_freq IS '기초-사회망 현황-장애인의 사회 참여';

-- Column comments

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_soc_partic_freq.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_soc_partic_freq.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_soc_partic_freq.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_soc_partic_freq.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_soc_partic_freq.updated_by IS '데이터 수정자';


-- public.stats_dis_soc_partic_freq foreign keys

ALTER TABLE public.stats_dis_soc_partic_freq ADD CONSTRAINT fk_st_dis_soc_partic_freq FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);



-- # public.stats_dis_soc_contact_cntfreq definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_soc_contact_cntfreq;

CREATE TABLE public.stats_dis_soc_contact_cntfreq (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_soc_contact_cntfreq PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_soc_contact_cntfreq_year_c1t3 ON public.stats_dis_soc_contact_cntfreq USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_soc_contact_cntfreq IS '기초-사회망 현황-가까이 지내는 친구, 이웃, 지인 수 및 만남 빈도';

-- Column comments

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_soc_contact_cntfreq.updated_by IS '데이터 수정자';


-- public.stats_dis_soc_contact_cntfreq foreign keys

ALTER TABLE public.stats_dis_soc_contact_cntfreq ADD CONSTRAINT fk_st_dis_soc_contact_cntfreq FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);






-- #### 편의 시설 제공 현황 ####


-- # public.stats_dis_fclty_welfare_usage definition

-- Drop table

-- DROP TABLE IF EXISTS public.stats_dis_fclty_welfare_usage;

CREATE TABLE public.stats_dis_fclty_welfare_usage (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL, -- system id, 고유 식별자 (자동 증가)
	src_data_id int4 NOT NULL, -- 소스 데이터 정보 ID, stats_src_data_info.src_data_id
	
	prd_de int2 NOT NULL, -- 수록시점, 연도 (예: 2024)
	
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24), -- 분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류
	-- c1_obj_nm VARCHAR(300) NOT NULL, c2_obj_nm VARCHAR(300), c3_obj_nm VARCHAR(300), -- -- 분류명1 ~ 3
	
    itm_id VARCHAR(24) NOT NULL,           -- 항목 ID
    
    unit_nm VARCHAR(20),                 -- 단위명
    
    dt  NUMERIC(15,3),                         -- 수치 값
    dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	
    lst_chn_de date,                 -- 데이터별 최종수정일
	src_latest_chn_dt date,         -- 수집기관 최종 자료갱신일
	
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP, -- 레코드 수정 시각
	created_by varchar(40) NOT NULL, -- 데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조 (BACH, MANUAL, user id)
	updated_by varchar(40) NULL, -- 데이터 수정자
	
	CONSTRAINT pkey_st_dis_fclty_welfare_usage PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_fclty_welfare_usage_year_c1t3 ON public.stats_dis_fclty_welfare_usage USING btree (prd_de, c1, c2, c3);
COMMENT ON TABLE public.stats_dis_fclty_welfare_usage IS '기초-편의 시설 제공 현황-사회복지시설 이용 현황';

-- Column comments

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.src_data_id IS '소스 데이터 정보 ID, stats_src_data_info.src_data_id';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.prd_de IS '수록시점, 연도 (예: 2024)';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.c1 IS '분류값 ID1, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.c2 IS '분류값 ID2, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.c3 IS '분류값 ID3, C#의 group은 c#_obj_nm, meta에서 obj_nm=c#_obj_nm으로 매칭, itm_id는 별도 분류';

-- COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.c1_obj_nm IS '분류명1';
-- COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.c2_obj_nm IS '분류명2';
-- COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.c3_obj_nm IS '분류명3';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.itm_id IS '항목 ID, meta에서 obj_id = ITEM or obj_nm=항목으로 매핑';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.unit_nm IS '단위명';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.prd_de IS '수록시점';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.dt IS '수치 값';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.lst_chn_de IS ' 데이터별 최종 수정일';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.src_latest_chn_dt IS ' 수집기관 최종 자료갱신일';

COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.created_at IS '레코드 생성 시각';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.updated_at IS '레코드 수정 시각';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.created_by IS '데이터 생성자 (SYS-BACH, SYS-MANUAL, BY-USER, admin name), "sys_work_type" comm code 참조';
COMMENT ON COLUMN public.stats_dis_fclty_welfare_usage.updated_by IS '데이터 수정자';


-- public.stats_dis_fclty_welfare_usage foreign keys

ALTER TABLE public.stats_dis_fclty_welfare_usage ADD CONSTRAINT fk_st_dis_fclty_welfare_usage FOREIGN KEY (src_data_id) REFERENCES public.stats_src_data_info(src_data_id);


-- ################################################
-- ## 통합 KOSIS 통계 테이블 — 자연키 UNIQUE 인덱스
-- ################################################
-- 위에서 만든 통합 통계 테이블 24종에 같은 형태의 UNIQUE 인덱스를 건다.
-- stats_intg_unique_v180.sql(기존 DB 용 마이그레이션)이 만드는 인덱스와 이름·정의가 같다.
-- 새 DB 는 이 파일만으로, 기존 DB 는 마이그레이션으로 같은 결과가 된다.
--
-- 키: (src_data_id, prd_de, c1, COALESCE(c2,''), COALESCE(c3,''), itm_id)
--   · 통합 테이블에는 PK(id) 외 유일성 제약이 없어, 같은 통계가 두 번 이관되면 같은 행이 2벌 들어간다.
--   · 자료갱신일(src_latest_chn_dt)은 키에 넣지 않는다. 통합 테이블은 통계별 최신 1벌만 보관하므로
--     같은 (통계, 시점, 분류, 항목)의 행은 갱신일과 무관하게 1행이어야 한다. 갱신일을 키에 넣으면
--     갱신일만 다른 같은 자료가 2벌로 공존하는 것을 막지 못한다.
--   · c2·c3 는 NULL 허용이라 COALESCE 로 '' 에 대응시킨다(UNIQUE 는 NULL 을 서로 다른 값으로 취급한다).
--   · 선두 컬럼이 src_data_id 라 적재 배치의 "DELETE ... WHERE src_data_id = ?" 도 이 인덱스를 쓴다.
-- 테이블을 추가·삭제하면 아래 배열과 stats_intg_unique_v180.sql 의 배열을 함께 고친다.
DO $$
DECLARE
    t      text;
    tables text[] := ARRAY[
        'stats_dis_reg_natl_by_new',
        'stats_dis_reg_natl_by_age_type_sev_gen',
        'stats_dis_reg_sido_by_type_sev_gen',
        'stats_dis_life_supp_need_lvl',
        'stats_dis_life_maincarer',
        'stats_dis_life_primcarer',
        'stats_dis_life_supp_field',
        'stats_dis_hlth_medical_usage',
        'stats_dis_hlth_disease_cost_sub',
        'stats_dis_hlth_sport_exec_type',
        'stats_dis_hlth_exrc_best_aid',
        'stats_dis_aid_device_usage',
        'stats_dis_aid_device_need',
        'stats_dis_edu_voca_exec',
        'stats_dis_edu_voca_exec_way',
        'stats_dis_emp_natl',
        'stats_dis_emp_natl_public',
        'stats_dis_emp_natl_private',
        'stats_dis_emp_natl_gov_org',
        'stats_dis_emp_natl_dis_type_sev',
        'stats_dis_emp_natl_dis_type_indust',
        'stats_dis_soc_partic_freq',
        'stats_dis_soc_contact_cntfreq',
        'stats_dis_fclty_welfare_usage'
    ];
BEGIN
    FOREACH t IN ARRAY tables LOOP
        EXECUTE format(
            'CREATE UNIQUE INDEX IF NOT EXISTS %I ON public.%I USING btree '
            '(src_data_id, prd_de, c1, COALESCE(c2, ''''), COALESCE(c3, ''''), itm_id)',
            'uidx_' || replace(t, 'stats_', 'st_') || '_key', t
        );
    END LOOP;
END
$$;


-- ============================================================================
-- 지역 단위 등록장애인 통계 (v1.14.0)
--  · stats_dis_reg_sgg_by_sev_gen — KOSIS 「시군구별,장애정도별,성별 등록장애인수」(DT_11761_N009).
--    KOSIS 통합 테이블과 같은 모양·같은 자연키 UNIQUE 인덱스(위 24종과 같은 규칙)
--  · stats_gg_dis_reg_emd — 경기데이터드림 읍면동별·유형별·정도별 등록장애인(시군별 기준일 판을 쌓는다)
--    와 최신 판 뷰 v_stats_gg_dis_reg_emd_latest
-- 정의는 local_stats_welfare_v1140.sql 과 같다.
-- ============================================================================

DROP VIEW IF EXISTS public.v_stats_gg_dis_reg_emd_latest;
DROP TABLE IF EXISTS public.stats_gg_dis_reg_emd;
DROP TABLE IF EXISTS public.stats_dis_reg_sgg_by_sev_gen;

CREATE TABLE public.stats_dis_reg_sgg_by_sev_gen (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,          -- stats_src_data_info.src_data_id
	prd_de int2 NOT NULL,               -- 수록시점(연도)
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),   -- c1 시군구, c2 장애정도, c3 비움
	itm_id VARCHAR(24) NOT NULL,        -- 성별(T001 계·T002 남·T003 여)
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_reg_sgg_by_sev_gen PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_reg_sgg_by_sev_gen_year_c1t3
    ON public.stats_dis_reg_sgg_by_sev_gen USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_reg_sgg_by_sev_gen_key
    ON public.stats_dis_reg_sgg_by_sev_gen USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_reg_sgg_by_sev_gen IS '기초-주거 자립 현황-시군구별,장애정도별,성별 등록장애인수(KOSIS DT_11761_N009)';

CREATE TABLE public.stats_gg_dis_reg_emd (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 NO CYCLE) NOT NULL,
	base_dt date NOT NULL,              -- 원천 기준일(DATA_COLCT_DE). 시군마다 다르다
	sigun_nm varchar(40) NOT NULL,      -- 시군명
	gu_nm varchar(40) NULL,             -- 일반구명(구가 없는 시군은 NULL)
	emd_nm varchar(60) NOT NULL,        -- 읍면동명(원천 값 그대로 — 행정동 개칭 전 이름일 수 있다)
	dis_type varchar(20) NOT NULL,      -- 장애유형(15종). '소계'·'전체'·'합계' 행은 적재하지 않는다
	tot_cnt int4 NULL,                  -- 등록장애인 수
	male_cnt int4 NULL,
	female_cnt int4 NULL,
	sev_cnt int4 NULL,                  -- 심한 장애
	sev_male_cnt int4 NULL,
	sev_female_cnt int4 NULL,
	nsev_cnt int4 NULL,                 -- 심하지 않은 장애
	nsev_male_cnt int4 NULL,
	nsev_female_cnt int4 NULL,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_stats_gg_dis_reg_emd PRIMARY KEY (id)
);
CREATE UNIQUE INDEX uidx_stats_gg_dis_reg_emd_key
    ON public.stats_gg_dis_reg_emd USING btree (sigun_nm, COALESCE(gu_nm, ''), emd_nm, dis_type, base_dt);
CREATE INDEX idx_stats_gg_dis_reg_emd_sigun_dt
    ON public.stats_gg_dis_reg_emd USING btree (sigun_nm, base_dt);
COMMENT ON TABLE public.stats_gg_dis_reg_emd
    IS '경기도 내 등록장애인 집계현황(읍면동별·유형별·정도별, 경기데이터드림 GGREDISPERST). 시군별 기준일 판을 쌓는다';
COMMENT ON COLUMN public.stats_gg_dis_reg_emd.base_dt
    IS '원천 기준일 — 시군마다 다르다. 시군 비교·경기 합계에는 기준일을 함께 표시할 것';

CREATE OR REPLACE VIEW public.v_stats_gg_dis_reg_emd_latest AS
SELECT e.*
  FROM public.stats_gg_dis_reg_emd e
  JOIN (SELECT sigun_nm, max(base_dt) AS base_dt FROM public.stats_gg_dis_reg_emd GROUP BY sigun_nm) m
    ON m.sigun_nm = e.sigun_nm AND m.base_dt = e.base_dt;
COMMENT ON VIEW public.v_stats_gg_dis_reg_emd_latest IS '시군별 최신 기준일 판만 — 합산·비교는 이 뷰로';


-- ============================================================================
-- 정서 자립 현황 KOSIS 통계 20종 (v1.15.0)
--  · 장애인삶패널조사(438) 14종 + 장애인고용패널조사·발달장애인 일과 삶 실태조사(383) 6종
--  · KOSIS 통합 테이블과 같은 모양·같은 자연키 UNIQUE 인덱스
-- 정의는 emotion_stats_v1150.sql 과 같다.
-- ============================================================================

DROP TABLE IF EXISTS public.stats_dis_emo_depression;
DROP TABLE IF EXISTS public.stats_dis_emo_self_esteem;
DROP TABLE IF EXISTS public.stats_dis_emo_suicide_ideation;
DROP TABLE IF EXISTS public.stats_dis_emo_stress;
DROP TABLE IF EXISTS public.stats_dis_emo_resilience;
DROP TABLE IF EXISTS public.stats_dis_emo_happiness;
DROP TABLE IF EXISTS public.stats_dis_emo_life_satis;
DROP TABLE IF EXISTS public.stats_dis_emo_dis_accept;
DROP TABLE IF EXISTS public.stats_dis_emo_dis_experience;
DROP TABLE IF EXISTS public.stats_dis_emo_decision_maker;
DROP TABLE IF EXISTS public.stats_dis_emo_emo_support;
DROP TABLE IF EXISTS public.stats_dis_emo_social_support;
DROP TABLE IF EXISTS public.stats_dis_emo_counsel_partner;
DROP TABLE IF EXISTS public.stats_dis_emo_discrim;
DROP TABLE IF EXISTS public.stats_dis_emo_emp_self_esteem;
DROP TABLE IF EXISTS public.stats_dis_emo_emp_discrim;
DROP TABLE IF EXISTS public.stats_dis_emo_emp_discrim_respect;
DROP TABLE IF EXISTS public.stats_dis_emo_emp_social_support;
DROP TABLE IF EXISTS public.stats_dis_emo_emp_life_satis;
DROP TABLE IF EXISTS public.stats_dis_emo_dev_discrim;

CREATE TABLE public.stats_dis_emo_depression (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_depression PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_depression_year_c1t3
    ON public.stats_dis_emo_depression USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_depression_key
    ON public.stats_dis_emo_depression USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_depression IS '기초-정서 자립 현황-우울수준(KOSIS DT_438001_AC004)';

CREATE TABLE public.stats_dis_emo_self_esteem (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_self_esteem PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_self_esteem_year_c1t3
    ON public.stats_dis_emo_self_esteem USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_self_esteem_key
    ON public.stats_dis_emo_self_esteem USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_self_esteem IS '기초-정서 자립 현황-자아존중감(KOSIS DT_438001_AC005)';

CREATE TABLE public.stats_dis_emo_suicide_ideation (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_suicide_ideation PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_suicide_ideation_year_c1t3
    ON public.stats_dis_emo_suicide_ideation USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_suicide_ideation_key
    ON public.stats_dis_emo_suicide_ideation USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_suicide_ideation IS '기초-정서 자립 현황-자살 생각, 이유, 충동 행동 시도 경험 및 횟수(KOSIS DT_438001_AC006)';

CREATE TABLE public.stats_dis_emo_stress (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_stress PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_stress_year_c1t3
    ON public.stats_dis_emo_stress USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_stress_key
    ON public.stats_dis_emo_stress USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_stress IS '기초-정서 자립 현황-스트레스 인지 정도(KOSIS DT_438001_AD0171)';

CREATE TABLE public.stats_dis_emo_resilience (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_resilience PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_resilience_year_c1t3
    ON public.stats_dis_emo_resilience USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_resilience_key
    ON public.stats_dis_emo_resilience USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_resilience IS '기초-정서 자립 현황-회복탄력성(KOSIS DT_438001_AC0061)';

CREATE TABLE public.stats_dis_emo_happiness (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_happiness PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_happiness_year_c1t3
    ON public.stats_dis_emo_happiness USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_happiness_key
    ON public.stats_dis_emo_happiness USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_happiness IS '기초-정서 자립 현황-주관적 행복감(KOSIS DT_438001_AC018)';

CREATE TABLE public.stats_dis_emo_life_satis (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_life_satis PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_life_satis_year_c1t3
    ON public.stats_dis_emo_life_satis USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_life_satis_key
    ON public.stats_dis_emo_life_satis USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_life_satis IS '기초-정서 자립 현황-현재 삶의 만족도(KOSIS DT_438001_AF035)';

CREATE TABLE public.stats_dis_emo_dis_accept (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_dis_accept PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_dis_accept_year_c1t3
    ON public.stats_dis_emo_dis_accept USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_dis_accept_key
    ON public.stats_dis_emo_dis_accept USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_dis_accept IS '기초-정서 자립 현황-장애수용(KOSIS DT_438001_AC003)';

CREATE TABLE public.stats_dis_emo_dis_experience (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_dis_experience PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_dis_experience_year_c1t3
    ON public.stats_dis_emo_dis_experience USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_dis_experience_key
    ON public.stats_dis_emo_dis_experience USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_dis_experience IS '기초-정서 자립 현황-장애와 관련한 경험(KOSIS DT_438001_AC002)';

CREATE TABLE public.stats_dis_emo_decision_maker (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_decision_maker PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_decision_maker_year_c1t3
    ON public.stats_dis_emo_decision_maker USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_decision_maker_key
    ON public.stats_dis_emo_decision_maker USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_decision_maker IS '기초-정서 자립 현황-의사결정 주체(1순위)(KOSIS DT_438001_AC007)';

CREATE TABLE public.stats_dis_emo_emo_support (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_emo_support PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_emo_support_year_c1t3
    ON public.stats_dis_emo_emo_support USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_emo_support_key
    ON public.stats_dis_emo_emo_support USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_emo_support IS '기초-정서 자립 현황-정서적 도움 및 지지(KOSIS DT_438001_AC012)';

CREATE TABLE public.stats_dis_emo_social_support (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_social_support PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_social_support_year_c1t3
    ON public.stats_dis_emo_social_support USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_social_support_key
    ON public.stats_dis_emo_social_support USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_social_support IS '기초-정서 자립 현황-사회적 지지(KOSIS DT_438001_AC0162)';

CREATE TABLE public.stats_dis_emo_counsel_partner (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_counsel_partner PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_counsel_partner_year_c1t3
    ON public.stats_dis_emo_counsel_partner USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_counsel_partner_key
    ON public.stats_dis_emo_counsel_partner USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_counsel_partner IS '기초-정서 자립 현황-어려움 상담 상대(KOSIS DT_438001_AC013)';

CREATE TABLE public.stats_dis_emo_discrim (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_discrim PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_discrim_year_c1t3
    ON public.stats_dis_emo_discrim USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_discrim_key
    ON public.stats_dis_emo_discrim USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_discrim IS '기초-정서 자립 현황-차별 경험 및 대처방법(KOSIS DT_438001_CE001)';

CREATE TABLE public.stats_dis_emo_emp_self_esteem (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_emp_self_esteem PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_emp_self_esteem_year_c1t3
    ON public.stats_dis_emo_emp_self_esteem USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_emp_self_esteem_key
    ON public.stats_dis_emo_emp_self_esteem USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_emp_self_esteem IS '기초-정서 자립 현황-자아존중 및 장애수용(KOSIS DT_383003_P141)';

CREATE TABLE public.stats_dis_emo_emp_discrim (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_emp_discrim PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_emp_discrim_year_c1t3
    ON public.stats_dis_emo_emp_discrim USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_emp_discrim_key
    ON public.stats_dis_emo_emp_discrim USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_emp_discrim IS '기초-정서 자립 현황-장애로 인한 차별 경험 정도 및 사회경제적 지위(KOSIS DT_383003_P161)';

CREATE TABLE public.stats_dis_emo_emp_discrim_respect (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_emp_discrim_respect PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_emp_discrim_respect_year_c1t3
    ON public.stats_dis_emo_emp_discrim_respect USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_emp_discrim_respect_key
    ON public.stats_dis_emo_emp_discrim_respect USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_emp_discrim_respect IS '기초-정서 자립 현황-일상생활에서 장애로 인한 차별 경험 및 존중 받는 수준(KOSIS DT_383003_C03085)';

CREATE TABLE public.stats_dis_emo_emp_social_support (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_emp_social_support PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_emp_social_support_year_c1t3
    ON public.stats_dis_emo_emp_social_support USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_emp_social_support_key
    ON public.stats_dis_emo_emp_social_support USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_emp_social_support IS '기초-정서 자립 현황-사회활동 참여 수준, 주변 사람 교류 정도, 사회적 지지체계(KOSIS DT_383003_C030831)';

CREATE TABLE public.stats_dis_emo_emp_life_satis (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_emp_life_satis PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_emp_life_satis_year_c1t3
    ON public.stats_dis_emo_emp_life_satis USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_emp_life_satis_key
    ON public.stats_dis_emo_emp_life_satis USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_emp_life_satis IS '기초-정서 자립 현황-일상생활 만족도(KOSIS DT_383003_C03084)';

CREATE TABLE public.stats_dis_emo_dev_discrim (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_dev_discrim PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_dev_discrim_year_c1t3
    ON public.stats_dis_emo_dev_discrim USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_dev_discrim_key
    ON public.stats_dis_emo_dev_discrim USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_dev_discrim IS '기초-정서 자립 현황-평소 장애로 인한 차별 경험 정도(KOSIS DT_383005_G0012)';


-- ============================================================================
-- 2023년 장애인실태조사 보고서 장애유형별 정서 지표 4종 (v1.16.0, 수기 입력)
-- 정의는 rpt_emotion_2023_v1160.sql 과 같다. 값은 그 마이그레이션이 넣는다.
-- ============================================================================

DROP TABLE IF EXISTS public.stats_dis_emo_rpt_mental;
DROP TABLE IF EXISTS public.stats_dis_emo_rpt_life_satis;
DROP TABLE IF EXISTS public.stats_dis_emo_rpt_support;
DROP TABLE IF EXISTS public.stats_dis_emo_rpt_discrim;

CREATE TABLE public.stats_dis_emo_rpt_mental (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_rpt_mental PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_rpt_mental_year_c1t3
    ON public.stats_dis_emo_rpt_mental USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_rpt_mental_key
    ON public.stats_dis_emo_rpt_mental USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_rpt_mental IS '기초-정서 자립 현황-장애유형별 정신건강 지표(스트레스·우울감·자살 생각·자살 시도·전문가 상담)(2023 장애인실태조사 보고서 수기 입력)';

CREATE TABLE public.stats_dis_emo_rpt_life_satis (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_rpt_life_satis PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_rpt_life_satis_year_c1t3
    ON public.stats_dis_emo_rpt_life_satis USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_rpt_life_satis_key
    ON public.stats_dis_emo_rpt_life_satis USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_rpt_life_satis IS '기초-정서 자립 현황-장애유형별 생활 영역별 만족도·행복감(2023 장애인실태조사 보고서 수기 입력)';

CREATE TABLE public.stats_dis_emo_rpt_support (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_rpt_support PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_rpt_support_year_c1t3
    ON public.stats_dis_emo_rpt_support USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_rpt_support_key
    ON public.stats_dis_emo_rpt_support USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_rpt_support IS '기초-정서 자립 현황-장애유형별 장애로 인한 어려움·도움받을 사람(2023 장애인실태조사 보고서 수기 입력)';

CREATE TABLE public.stats_dis_emo_rpt_discrim (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 CYCLE) NOT NULL,
	src_data_id int4 NOT NULL,
	prd_de int2 NOT NULL,
	c1 VARCHAR(24) NOT NULL, c2 VARCHAR(24), c3 VARCHAR(24),
	itm_id VARCHAR(24) NOT NULL,
	unit_nm VARCHAR(20),
	dt NUMERIC(15,3),
	dt_symbol VARCHAR(10),          -- 원천 수치가 숫자가 아닐 때의 원래 표기(예: '-'), 이때 dt 는 NULL (v1.19.0)
	lst_chn_de date,
	src_latest_chn_dt date,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP,
	created_by varchar(40) NOT NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_st_dis_emo_rpt_discrim PRIMARY KEY (id)
);
CREATE INDEX idx_st_dis_emo_rpt_discrim_year_c1t3
    ON public.stats_dis_emo_rpt_discrim USING btree (prd_de, c1, c2, c3);
CREATE UNIQUE INDEX uidx_st_dis_emo_rpt_discrim_key
    ON public.stats_dis_emo_rpt_discrim USING btree (src_data_id, prd_de, c1, COALESCE(c2, ''), COALESCE(c3, ''), itm_id);
COMMENT ON TABLE public.stats_dis_emo_rpt_discrim IS '기초-정서 자립 현황-장애유형별 차별 인식·장애인차별금지법 인지(2023 장애인실태조사 보고서 수기 입력)';


-- ################################################
-- ## v1.17.0 (2026-11-01) 공공데이터포털 장애인 파일데이터 정기 수집 표 — odcloud_dis_collect_v1170.sql 과 같은 정의
-- ## 수집: 08-IITP-DABT-PreProcessing ODCLOUD_DIS
-- ################################################

DROP TABLE IF EXISTS public.stats_dis_alone_service_sido;
DROP TABLE IF EXISTS public.stats_dis_allowance_sido;
DROP TABLE IF EXISTS public.stats_dis_pension_sido;
-- 1-12~14 시도별 복지 통계 (보건복지부) — 연도별 교체
CREATE TABLE IF NOT EXISTS public.stats_dis_alone_service_sido (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 NO CYCLE) NOT NULL,
	year int2 NOT NULL,                       -- 연도
	sido varchar(40) NOT NULL,                -- 시도
	act_support_male int4 NULL,               -- 활동지원서비스 이용 독거 장애인(남)
	act_support_female int4 NULL,             -- 활동지원서비스(여)
	emg_safety_male int4 NULL,                -- 응급안전서비스(남)
	emg_safety_female int4 NULL,              -- 응급안전서비스(여)
	src_base_dt date NOT NULL,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP NULL,
	created_by varchar(40) NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_stats_dis_alone_service_sido PRIMARY KEY (id)
);
CREATE UNIQUE INDEX IF NOT EXISTS uidx_stats_dis_alone_service_sido ON public.stats_dis_alone_service_sido (year, sido);
COMMENT ON TABLE public.stats_dis_alone_service_sido IS '기초-주거 자립 현황-독거 장애인 서비스 지원현황 시도별 (보건복지부, 공공데이터포털 15127844) — 연도별 교체';

CREATE TABLE IF NOT EXISTS public.stats_dis_allowance_sido (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 NO CYCLE) NOT NULL,
	year int2 NOT NULL,                       -- 연도
	sido varchar(40) NOT NULL,                -- 시도
	basic_living_general int4 NULL,           -- 기초생활보장 생계·의료급여 수급자(일반)
	basic_living_facility int4 NULL,          -- 기초생활보장 생계·의료급여 수급자(시설)
	near_poor_edu_housing int4 NULL,          -- 차상위 및 기초생활보장 교육·주거급여 수급자
	src_base_dt date NOT NULL,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP NULL,
	created_by varchar(40) NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_stats_dis_allowance_sido PRIMARY KEY (id)
);
CREATE UNIQUE INDEX IF NOT EXISTS uidx_stats_dis_allowance_sido ON public.stats_dis_allowance_sido (year, sido);
COMMENT ON TABLE public.stats_dis_allowance_sido IS '기초-경제 자립 현황-장애수당 수급자 현황 시도별 (보건복지부, 15001632) — 연도별 교체';

CREATE TABLE IF NOT EXISTS public.stats_dis_pension_sido (
	id int4 GENERATED BY DEFAULT AS IDENTITY( INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 START 1 CACHE 1 NO CYCLE) NOT NULL,
	year int2 NOT NULL,                       -- 연도
	sido varchar(40) NOT NULL,                -- 시도
	basic_living_general int4 NULL,           -- 기초생활보장 생계·의료급여 수급자(일반)
	basic_living_facility int4 NULL,          -- 기초생활보장 생계·의료급여 수급자(시설)
	near_poor_edu_housing int4 NULL,          -- 차상위 및 기초생활보장 교육·주거급여 수급자
	above_near_poor int4 NULL,                -- 차상위 초과
	src_base_dt date NOT NULL,
	created_at timestamptz DEFAULT CURRENT_TIMESTAMP NOT NULL,
	updated_at timestamptz DEFAULT CURRENT_TIMESTAMP NULL,
	created_by varchar(40) NULL,
	updated_by varchar(40) NULL,
	CONSTRAINT pkey_stats_dis_pension_sido PRIMARY KEY (id)
);
CREATE UNIQUE INDEX IF NOT EXISTS uidx_stats_dis_pension_sido ON public.stats_dis_pension_sido (year, sido);
COMMENT ON TABLE public.stats_dis_pension_sido IS '기초-경제 자립 현황-장애인연금 수급자 현황 시도별 (보건복지부, 15044286) — 연도별 교체';


-- ################################################
-- # 데이터 분석 모델 결과 (v1.20.0)
-- ##   08 PreProcessing 분석 배치(ext_sys = 'ANA_ML')가 적재한다. 운영 DB 에는 SQL/analysis_ml_v1200.sql 를 적용한다.
-- ################################################

DROP VIEW  IF EXISTS public.v_ana_model_latest;
DROP TABLE IF EXISTS public.ana_anomaly_alert;
DROP TABLE IF EXISTS public.ana_job_group_dist;
DROP TABLE IF EXISTS public.ana_dropout_factor;
DROP TABLE IF EXISTS public.ana_model_run;

-- 1) 모델 실행 기록 ----------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ana_model_run (
    run_id         bigint GENERATED BY DEFAULT AS IDENTITY NOT NULL, -- system id, 실행 식별자 (자동 증가)
    model_cd       varchar(40)  NOT NULL,   -- 모델 코드: DROPOUT_LOGIT | JOBGROUP_MNLOGIT | KOSIS_ANOMALY
    model_nm       varchar(200) NOT NULL,   -- 모델 이름(화면 표시용)
    model_ver      varchar(20)  NOT NULL,   -- 분석 모듈 버전 (08 PreProcessing 버전, 예: 1.27.0)
    algorithm      varchar(200) NULL,       -- 사용한 알고리즘 요약 (예: 로지스틱 회귀(statsmodels Logit) + 반복 층화 5겹 교차검증)
    src_tables     varchar(300) NOT NULL,   -- 학습에 쓴 원천 테이블 (쉼표 구분)
    src_base_dt    date         NULL,       -- 원천 판 기준일 (고용 파일데이터의 src_base_dt 최댓값 등, 판 개념이 없으면 NULL)
    src_note       varchar(500) NULL,       -- 원천 범위 설명 (예: 계획년도 2026, 5개 시점 이상 계열)
    n_rows         int          NULL,       -- 학습에 쓴 행 수
    metrics        jsonb        NOT NULL DEFAULT '{}'::jsonb, -- 평가지표 (예: {"auc":0.638,"auc_sd":0.036} / {"accuracy":0.487,"baseline":0.346})
    params         jsonb        NULL,       -- 재현에 필요한 설정 (기준 범주, 범주 묶음 규칙 버전, 난수 고정값, 알림 비율 등)
    status         varchar(10)  NOT NULL,   -- SUCCESS | ERROR
    error_summary  varchar(1000) NULL,      -- 실패 요약 한 줄
    batch_run_id   bigint       NULL,       -- 같은 배치의 sys_batch_run_log.run_id (배치 1회에 모델 여러 개가 돈다)
    started_at     timestamptz  NOT NULL,   -- 학습 시작 시각
    finished_at    timestamptz  NULL,       -- 적재 완료 시각
    created_at     timestamptz  DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
    CONSTRAINT pkey_ana_model_run PRIMARY KEY (run_id),
    CONSTRAINT ck_ana_model_run_status CHECK (status IN ('SUCCESS', 'ERROR'))
);
CREATE INDEX IF NOT EXISTS idx_ana_model_run_model_started
    ON public.ana_model_run USING btree (model_cd, started_at DESC);

COMMENT ON TABLE  public.ana_model_run IS '데이터 분석 모델 실행 기록 (실행 1회 = 1행). 결과 표 3종이 run_id 로 참조한다';
COMMENT ON COLUMN public.ana_model_run.run_id IS 'system id, 실행 식별자 (자동 증가)';
COMMENT ON COLUMN public.ana_model_run.model_cd IS '모델 코드 (DROPOUT_LOGIT 지원고용 탈락 요인 / JOBGROUP_MNLOGIT 취업 직종군 / KOSIS_ANOMALY 통계 이상 탐지)';
COMMENT ON COLUMN public.ana_model_run.model_nm IS '모델 이름 (화면 표시용)';
COMMENT ON COLUMN public.ana_model_run.model_ver IS '분석 모듈 버전 (08 PreProcessing 버전)';
COMMENT ON COLUMN public.ana_model_run.algorithm IS '사용한 알고리즘 요약';
COMMENT ON COLUMN public.ana_model_run.src_tables IS '학습에 쓴 원천 테이블 (쉼표 구분)';
COMMENT ON COLUMN public.ana_model_run.src_base_dt IS '원천 판 기준일 (판 개념이 없으면 NULL)';
COMMENT ON COLUMN public.ana_model_run.src_note IS '원천 범위 설명';
COMMENT ON COLUMN public.ana_model_run.n_rows IS '학습에 쓴 행 수';
COMMENT ON COLUMN public.ana_model_run.metrics IS '평가지표 (jsonb). 교차검증 성능과 기준선 값을 함께 둔다';
COMMENT ON COLUMN public.ana_model_run.params IS '재현에 필요한 설정 (jsonb) — 기준 범주, 범주 묶음 규칙, 난수 고정값, 알림 비율 등';
COMMENT ON COLUMN public.ana_model_run.status IS 'SUCCESS | ERROR';
COMMENT ON COLUMN public.ana_model_run.error_summary IS '실패 요약 한 줄';
COMMENT ON COLUMN public.ana_model_run.batch_run_id IS '같은 배치의 sys_batch_run_log.run_id';
COMMENT ON COLUMN public.ana_model_run.started_at IS '학습 시작 시각';
COMMENT ON COLUMN public.ana_model_run.finished_at IS '적재 완료 시각';
COMMENT ON COLUMN public.ana_model_run.created_at IS '레코드 생성 시각';

-- 2) 지원고용 훈련 탈락 요인 (이진 로지스틱 회귀) ----------------------------
--    요인(factor_cd)마다 기준 범주 1행(is_reference='Y', 오즈비 1)과 나머지 범주 행을 둔다.
--    오즈비 > 1 이면 기준 범주보다 탈락 가능성이 높다는 뜻이다(다른 요인은 같다고 볼 때).
CREATE TABLE IF NOT EXISTS public.ana_dropout_factor (
    run_id           bigint        NOT NULL, -- ana_model_run.run_id
    factor_cd        varchar(40)   NOT NULL, -- 요인 코드 (train_type 훈련구분 / dis 장애유형 / edu 학력 / ind 산업 / ageb 연령대 / gender 성별)
    factor_nm        varchar(100)  NOT NULL, -- 요인 이름 (화면 표시용)
    category_nm      varchar(200)  NOT NULL, -- 범주 값 (예: 고교중퇴)
    ref_category_nm  varchar(200)  NOT NULL, -- 그 요인의 기준 범주 (예: 고교졸업)
    is_reference     char(1)       DEFAULT 'N' NOT NULL, -- 기준 범주 행이면 Y (오즈비 1, 구간·유의확률 없음)
    n_obs            int           NOT NULL, -- 그 범주 훈련생 수
    n_events         int           NOT NULL, -- 그 범주 탈락자 수
    odds_ratio       numeric(12,4) NULL,     -- 오즈비 exp(계수)
    ci_low           numeric(12,4) NULL,     -- 오즈비 95% 신뢰구간 하한
    ci_high          numeric(12,4) NULL,     -- 오즈비 95% 신뢰구간 상한
    p_value          numeric(10,6) NULL,     -- 유의확률 (Wald 검정)
    created_at       timestamptz   DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
    CONSTRAINT pkey_ana_dropout_factor PRIMARY KEY (run_id, factor_cd, category_nm),
    CONSTRAINT fk_ana_dropout_factor_run FOREIGN KEY (run_id)
        REFERENCES public.ana_model_run (run_id) ON DELETE CASCADE,
    CONSTRAINT ck_ana_dropout_factor_ref CHECK (is_reference IN ('Y', 'N'))
);

COMMENT ON TABLE  public.ana_dropout_factor IS '중증장애인 지원고용 훈련 탈락 요인 — 이진 로지스틱 회귀 오즈비 (요인·범주 1개 = 1행). 요인 해석용이며 개인 예측에 쓰지 않는다';
COMMENT ON COLUMN public.ana_dropout_factor.run_id IS 'ana_model_run.run_id';
COMMENT ON COLUMN public.ana_dropout_factor.factor_cd IS '요인 코드 (train_type / dis / edu / ind / ageb / gender)';
COMMENT ON COLUMN public.ana_dropout_factor.factor_nm IS '요인 이름';
COMMENT ON COLUMN public.ana_dropout_factor.category_nm IS '범주 값';
COMMENT ON COLUMN public.ana_dropout_factor.ref_category_nm IS '그 요인의 기준 범주';
COMMENT ON COLUMN public.ana_dropout_factor.is_reference IS '기준 범주 행이면 Y (오즈비 1)';
COMMENT ON COLUMN public.ana_dropout_factor.n_obs IS '그 범주 훈련생 수';
COMMENT ON COLUMN public.ana_dropout_factor.n_events IS '그 범주 탈락자 수';
COMMENT ON COLUMN public.ana_dropout_factor.odds_ratio IS '오즈비 exp(계수). 1 보다 크면 기준 범주보다 탈락 가능성이 높다';
COMMENT ON COLUMN public.ana_dropout_factor.ci_low IS '오즈비 95% 신뢰구간 하한';
COMMENT ON COLUMN public.ana_dropout_factor.ci_high IS '오즈비 95% 신뢰구간 상한';
COMMENT ON COLUMN public.ana_dropout_factor.p_value IS '유의확률 (Wald 검정)';
COMMENT ON COLUMN public.ana_dropout_factor.created_at IS '레코드 생성 시각';

-- 3) 취업 직종군 분포 (다항 로지스틱 회귀) -----------------------------------
--    dist_type 으로 두 가지 표를 한 테이블에 둔다.
--      BY_DIS  장애유형·장애정도 묶음별 직종군 비율 — 관측 비율과 모델 예측 비율(연령·지역은 자료 분포 그대로)
--      BY_AGE  조건을 고정(dis_type·severity·sido 칸의 값)하고 연령대만 바꿨을 때의 예측 비율
--    해당 없는 묶음 칸은 '전체' 로 채운다(키에 NULL 을 두지 않기 위해).
--    관측 인원이 적은 묶음은 배치가 적재하지 않는다(장애유형은 200건 미만을 '기타'로 묶는다).
CREATE TABLE IF NOT EXISTS public.ana_job_group_dist (
    run_id           bigint       NOT NULL, -- ana_model_run.run_id
    dist_type        varchar(10)  NOT NULL, -- BY_DIS | BY_AGE
    dis_type         varchar(50)  NOT NULL, -- 장애유형 (예: 지적장애, 기타)
    severity         varchar(20)  NOT NULL, -- 장애정도 (중증 / 경증)
    age_band         varchar(20)  NOT NULL, -- 연령대 (BY_DIS 는 '전체')
    sido             varchar(20)  NOT NULL, -- 근무 지역 시도 (BY_DIS 는 '전체', BY_AGE 는 고정한 시도)
    job_group        varchar(50)  NOT NULL, -- 직종군 (8개 군)
    n_obs            int          NULL,     -- 그 묶음의 관측 취업 건수 (BY_AGE 는 NULL)
    observed_ratio   numeric(6,4) NULL,     -- 관측 비율 (BY_AGE 는 NULL)
    predicted_ratio  numeric(6,4) NOT NULL, -- 모델 예측 비율
    created_at       timestamptz  DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
    CONSTRAINT pkey_ana_job_group_dist PRIMARY KEY (run_id, dist_type, dis_type, severity, age_band, sido, job_group),
    CONSTRAINT fk_ana_job_group_dist_run FOREIGN KEY (run_id)
        REFERENCES public.ana_model_run (run_id) ON DELETE CASCADE,
    CONSTRAINT ck_ana_job_group_dist_type CHECK (dist_type IN ('BY_DIS', 'BY_AGE'))
);

COMMENT ON TABLE  public.ana_job_group_dist IS '장애인 취업 직종군 분포 — 다항 로지스틱 회귀 관측·예측 비율. 현재 취업 구조를 설명하며 적합 직종 추천이 아니다';
COMMENT ON COLUMN public.ana_job_group_dist.run_id IS 'ana_model_run.run_id';
COMMENT ON COLUMN public.ana_job_group_dist.dist_type IS 'BY_DIS 장애유형·정도별 / BY_AGE 조건 고정 연령대별';
COMMENT ON COLUMN public.ana_job_group_dist.dis_type IS '장애유형';
COMMENT ON COLUMN public.ana_job_group_dist.severity IS '장애정도';
COMMENT ON COLUMN public.ana_job_group_dist.age_band IS '연령대 (BY_DIS 는 전체)';
COMMENT ON COLUMN public.ana_job_group_dist.sido IS '근무 지역 시도 (BY_DIS 는 전체)';
COMMENT ON COLUMN public.ana_job_group_dist.job_group IS '직종군 (8개 군)';
COMMENT ON COLUMN public.ana_job_group_dist.n_obs IS '그 묶음의 관측 취업 건수 (BY_AGE 는 NULL)';
COMMENT ON COLUMN public.ana_job_group_dist.observed_ratio IS '관측 비율 (BY_AGE 는 NULL)';
COMMENT ON COLUMN public.ana_job_group_dist.predicted_ratio IS '모델 예측 비율';
COMMENT ON COLUMN public.ana_job_group_dist.created_at IS '레코드 생성 시각';

-- 4) KOSIS 통계 이상 의심 값 --------------------------------------------------
--    실행마다 점수 상위(알림 비율 기준) 값을 적재한다. 사람이 원천과 대조한 결과는
--    review_status 에 남긴다. 다음 실행에서 같은 값(통계표·분류·항목·시점)이 다시 잡히면
--    배치가 직전 검토 상태를 이어 받는다 — 이미 정상으로 판정한 값을 다시 묻지 않기 위해서다.
CREATE TABLE IF NOT EXISTS public.ana_anomaly_alert (
    alert_id       bigint GENERATED BY DEFAULT AS IDENTITY NOT NULL, -- system id, 고유 식별자 (자동 증가)
    run_id         bigint        NOT NULL, -- ana_model_run.run_id
    tbl_id         varchar(40)   NOT NULL, -- 통계표 ID (stats_kosis_origin_data.tbl_id)
    tbl_nm         varchar(300)  NULL,     -- 통계표명
    c1             varchar(24)   NOT NULL, -- 분류값 ID1
    c2             varchar(24)   NULL,     -- 분류값 ID2
    c3             varchar(24)   NULL,     -- 분류값 ID3
    c4             varchar(24)   NULL,     -- 분류값 ID4
    itm_id         varchar(24)   NOT NULL, -- 항목 ID
    series_label   varchar(1000) NULL,     -- 계열 설명 (분류값 명·항목명을 이어 붙인 것, 화면 표시용)
    unit_nm        varchar(20)   NULL,     -- 단위명
    prd_de         varchar(10)   NOT NULL, -- 의심 값의 수록시점
    dt_value       numeric       NULL,     -- 의심 값
    prev_prd_de    varchar(10)   NULL,     -- 비교한 직전 시점
    prev_value     numeric       NULL,     -- 직전 시점 값
    score          numeric(8,6)  NOT NULL, -- 모델 점수 (0~1, 클수록 오류 가능성이 높다)
    score_rank     int           NOT NULL, -- 실행 안 점수 순위 (1 = 가장 의심)
    reason         varchar(300)  NULL,     -- 점수에 가장 크게 기여한 특징 요약 (예: 전년 대비 10.2배, 같은 표 다른 계열은 변화 없음)
    review_status  varchar(10)   DEFAULT 'NEW' NOT NULL, -- 검토 상태: NEW 미검토 / ERROR 원천 오류 확인 / NORMAL 정상 변동 / EXCLUDE 탐지 대상 아님
    review_note    varchar(1000) NULL,     -- 검토 메모 (대조한 원천, 판단 근거)
    reviewed_by    varchar(40)   NULL,     -- 검토자
    reviewed_at    timestamptz   NULL,     -- 검토 시각
    created_at     timestamptz   DEFAULT CURRENT_TIMESTAMP NOT NULL, -- 레코드 생성 시각
    CONSTRAINT pkey_ana_anomaly_alert PRIMARY KEY (alert_id),
    CONSTRAINT fk_ana_anomaly_alert_run FOREIGN KEY (run_id)
        REFERENCES public.ana_model_run (run_id) ON DELETE CASCADE,
    CONSTRAINT ck_ana_anomaly_alert_review CHECK (review_status IN ('NEW', 'ERROR', 'NORMAL', 'EXCLUDE'))
);
-- 같은 실행 안에서 같은 값은 한 번만
CREATE UNIQUE INDEX IF NOT EXISTS uidx_ana_anomaly_alert_key
    ON public.ana_anomaly_alert USING btree
       (run_id, tbl_id, c1, coalesce(c2, ''), coalesce(c3, ''), coalesce(c4, ''), itm_id, prd_de);
-- 검토 상태 이어 받기·원천 대조용 조회
CREATE INDEX IF NOT EXISTS idx_ana_anomaly_alert_series
    ON public.ana_anomaly_alert USING btree (tbl_id, itm_id, prd_de);

COMMENT ON TABLE  public.ana_anomaly_alert IS 'KOSIS 통계 이상 의심 값 (실행별 점수 상위) 과 사람 검토 상태';
COMMENT ON COLUMN public.ana_anomaly_alert.alert_id IS 'system id, 고유 식별자 (자동 증가)';
COMMENT ON COLUMN public.ana_anomaly_alert.run_id IS 'ana_model_run.run_id';
COMMENT ON COLUMN public.ana_anomaly_alert.tbl_id IS '통계표 ID';
COMMENT ON COLUMN public.ana_anomaly_alert.tbl_nm IS '통계표명';
COMMENT ON COLUMN public.ana_anomaly_alert.c1 IS '분류값 ID1';
COMMENT ON COLUMN public.ana_anomaly_alert.c2 IS '분류값 ID2';
COMMENT ON COLUMN public.ana_anomaly_alert.c3 IS '분류값 ID3';
COMMENT ON COLUMN public.ana_anomaly_alert.c4 IS '분류값 ID4';
COMMENT ON COLUMN public.ana_anomaly_alert.itm_id IS '항목 ID';
COMMENT ON COLUMN public.ana_anomaly_alert.series_label IS '계열 설명 (분류값 명·항목명, 화면 표시용)';
COMMENT ON COLUMN public.ana_anomaly_alert.unit_nm IS '단위명';
COMMENT ON COLUMN public.ana_anomaly_alert.prd_de IS '의심 값의 수록시점';
COMMENT ON COLUMN public.ana_anomaly_alert.dt_value IS '의심 값';
COMMENT ON COLUMN public.ana_anomaly_alert.prev_prd_de IS '비교한 직전 시점';
COMMENT ON COLUMN public.ana_anomaly_alert.prev_value IS '직전 시점 값';
COMMENT ON COLUMN public.ana_anomaly_alert.score IS '모델 점수 (0~1, 클수록 오류 가능성이 높다)';
COMMENT ON COLUMN public.ana_anomaly_alert.score_rank IS '실행 안 점수 순위 (1 = 가장 의심)';
COMMENT ON COLUMN public.ana_anomaly_alert.reason IS '점수에 가장 크게 기여한 특징 요약';
COMMENT ON COLUMN public.ana_anomaly_alert.review_status IS 'NEW 미검토 / ERROR 원천 오류 확인 / NORMAL 정상 변동 / EXCLUDE 탐지 대상 아님. 같은 값이 다음 실행에 다시 잡히면 직전 상태를 이어 받는다';
COMMENT ON COLUMN public.ana_anomaly_alert.review_note IS '검토 메모';
COMMENT ON COLUMN public.ana_anomaly_alert.reviewed_by IS '검토자';
COMMENT ON COLUMN public.ana_anomaly_alert.reviewed_at IS '검토 시각';
COMMENT ON COLUMN public.ana_anomaly_alert.created_at IS '레코드 생성 시각';

-- 5) 모델별 최신 성공 실행 ----------------------------------------------------
CREATE OR REPLACE VIEW public.v_ana_model_latest AS
SELECT DISTINCT ON (r.model_cd)
       r.model_cd, r.run_id, r.model_nm, r.model_ver, r.src_base_dt, r.n_rows,
       r.metrics, r.started_at, r.finished_at
  FROM public.ana_model_run r
 WHERE r.status = 'SUCCESS'
 ORDER BY r.model_cd, r.started_at DESC, r.run_id DESC;

COMMENT ON VIEW public.v_ana_model_latest IS '모델별 가장 최근 성공 실행 (대시보드가 최신 결과만 고를 때 run_id 로 조인한다)';
