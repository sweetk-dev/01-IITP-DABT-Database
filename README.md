# 01-IITP-DABT-Database
1.장애인 통합 데이터베이스

![version](https://img.shields.io/badge/version-v1.20.0-blue)

장애인 자립 생활 지원 플랫폼 데이터베이스(`iitp_db`)의 **스키마 정의·초기화·데이터 교정 마이그레이션 스크립트** 저장소.

## 이미지 다운로더 소스 이관 안내

CSV 기반 이미지 다운로더(`downloader.py`)와 실패 로그 분석 유틸(`analyze_errors.py`)은
[04-IITP-DABT-DataCollector](https://github.com/sweetk-dev/04-IITP-DABT-DataCollector) 저장소로 **일원화**되었다.

- 본 저장소에 있던 사본은 v1.1.2 에서 제거됨 (구본 — 원자적 저장 개선 이전 버전)
- 최신 소스는 04 저장소에서 단일 관리: 다중 소스 수집 계층(`collectors/`), 원자적 저장, 후처리 모듈(라벨 보강·중복 검사·학습셋 분할) 포함
- 관련 실행 방법·CSV 규격은 04 저장소 README 참조

## SQL

`SQL/` 아래에 스키마 초기화 스크립트와 데이터 교정 마이그레이션을 둔다.

| 파일 | 용도 |
|---|---|
| `iitp_db_schemas_init-*.sql` | 도메인별 스키마 생성 (basic / poi / emp / mobility / unst / admin / webPlatform) |
| `iitp_db_schemas_init-deletion_and_creation_mobility.sql` | 이동편의 스키마 — 버스 노선·정류장(GBIS), 역 편의 현황·**설비 단위 승강기·화장실·승강장(국가철도공단, v1.3.0)**, 건물 편의시설, **문화·체육 시설(v1.10.0)**, **장애인복지시설(v1.14.0)** |
| `KOSIS_stats_data_creation.sql` | **참고용(실행 금지)** — 초기 설계 시점(ver 0.0.3)의 KOSIS 테이블 정의. 현행 KOSIS 테이블은 `iitp_db_schemas_init-deletion_and_creation_basic.sql` 이 만든다. basic 적용 후 이 파일을 실행하면 `stats_kosis_origin_data` 가 구버전 정의로 다시 만들어져 수집 데이터가 지워지고 적재 배치가 실패한다 |
| `mv_poi_latlng_fix.sql` | **mv_poi 위경도 뒤바뀜 교정 + CHECK 제약** (2026-07-16, GGTOUR 적재분 51,677건). 같은 CHECK 제약은 poi init 의 `mv_poi` 정의에도 들어 있으며, 제약이 이미 있으면 추가를 건너뛰므로 재실행 안전 |
| `accessibility_columns_v140.sql` | **접근성 컬럼 추가** (v1.4.0) — `poi_facility_accessibility.guide_facility_yn`·`accessible_room_yn`, `poi_public_toilet_info.unisex_yn`. NULL 허용·`IF NOT EXISTS` 라 재실행 안전 |
| `emergency_support_v160.sql` | **긴급대응 지원시설 표 신설 + 편의정보 원문 보존** (v1.6.0) — `poi_emergency_support`(보장구 수리·충전·콜택시, 운영시간·출처 신뢰도 포함) 신설, `poi_tour_bf_facility.detail_raw` 추가, ext_sys_code `GG_ASSIST_REPAIR`. 적재는 08 `GG_ASSIST_REPAIR` 수집기. 재실행 안전 |
| `emergency_support_v170.sql` | **설치 지점 구분 + 전국 원천 코드** (v1.7.0) — `poi_emergency_support.install_desc` 추가, 자연키를 `(support_type, name, addr_road, install_desc)` 로 확장. 같은 건물에 충전기가 여러 대 설치된 경우(김포시청 제3별관·민원동)를 별개 행으로 보존한다. ext_sys_code `STD_WCHAIR_CHARGER`·`KNAT_REPAIR`·`KNAT_CENTER`·`NHIS_ASSIST_STORE`. 재실행 안전 |
| `low_floor_bus_v150.sql` | **저상버스 운행 노선 기준일 컬럼** (v1.5.0) — `tran_bus_route_info.low_bus_base_dt` 추가, `low_bus_yn` 주석 갱신, ext_sys_code `GBIS_LOWFLOOR`. 적재는 08 `GBIS_LOWFLOOR` 수집기(노선번호+운수사 복합키). 재실행 안전 |
| `stats_intg_unique_v180.sql` | **통합 통계 테이블 중복 방지** — KOSIS 통합 테이블 24종(`stats_dis_*`)의 중복 행을 정리하고 자연키 `(src_data_id, prd_de, c1, c2, c3, itm_id)` 에 UNIQUE 인덱스를 건다(NULL 허용인 `c2`·`c3` 는 COALESCE 표현식, 자료갱신일은 키에 넣지 않는다 — 통계별 최신 1벌만 보관). 값이 같고 갱신일만 다른 행은 갱신일이 가장 늦은 1행을 남긴다. 키가 같고 값이 다른 행이나 `c4` 분류를 쓰는 통계가 있으면 아무것도 바꾸지 않고 중단한다. 같은 인덱스가 basic init 에도 들어 있다. 재실행 안전 |
| `kosis_struct_batch_alert_v190.sql` | **KOSIS 통계표 구조 변경 대응 + 수집 실행 기록·알림 설정** (v1.9.0) — `sys_stats_src_api_info.intg_col_map`(통합 테이블 칸 배치 규칙, jsonb) 추가, 구조가 바뀐 4종(`DT_11761_N007`·`N008`·`N010`, `DT_438001_AC016`)의 조회 주소·규칙 갱신, `sys_batch_run_log`(수집 배치 실행 1회 = 1행)·`sys_ops_setting`(운영 설정 키/값 — 알림 수신 주소·사용 여부) 신설. 08 v1.17.0 과 함께 적용한다(그 이전 배치가 바뀐 주소로 돌면 4종이 다른 모양으로 적재되거나 실패한다). 재실행 안전 |
| `culture_sports_facility_v1100.sql` | **문화·체육 시설 표 신설** (v1.10.0) — `poi_culture_sports_facility`(점자도서관·책나래 제공도서관·장애인체육시설·장애인체육회 4종, 종류 칸 `facility_type`, 활성 행 부분 유니크) 신설, ext_sys_code·외부 API 정보 `GG_CULTURE` 등록(인증키는 같은 경기데이터드림 키를 쓰는 `GG_TOILET` 행에서 복사 — 저장소에 두지 않음). 적재는 08 `GG_CULTURE` 수집기. 재실행 안전 |
| `emp_odcloud_collect_v1110.sql` | **장애인 고용 파일데이터 정기 수집 준비** (v1.11.0) — `emp_dis_dev_support_org.severe_integrated_care`(최중증 통합돌봄, 2025-09-30 판 신설 칸) 추가, 새 판에서 빈 값이 나오는 칸 4개(`emp_dis_jobseeker_status.salary_type`·`salary_amount`, `emp_dis_job_posting.job_type`, `emp_dis_std_workplace.tel`)의 NOT NULL 해제, ext_sys_code·외부 API 정보 `ODCLOUD_EMP` 등록(인증키는 같은 공공데이터포털 키를 쓰는 기존 행에서 복사 — 저장소에 두지 않음), 표별 판 추적 행 14개(`sys_stats_src_api_info`, `api_data_url=''` = 아직 적재한 판 없음) 등록. 적재는 08 `ODCLOUD_EMP` 수집기(v1.19.0). 재실행 안전 |
| `emp_src_base_dt_v1120.sql` | **장애인 고용 파일데이터 판 기준일 칸** (v1.12.0) — 수집 대상 14개 `emp_dis_*` 표에 `src_base_dt date`(원천 판 기준일 — 이 행을 넣은 공공데이터포털 파일데이터 판의 기준일) 추가, 연도 칸이 없는 9개 표에 `src_base_dt` 인덱스. 08 `ODCLOUD_EMP` v1.20.0 이 모든 행에 채우고, 연도 없는 표는 같은 판의 행만 교체해 지난 판을 남긴다. 기존 행은 채우지 않는다(NULL — 운영 환경별로 따로 채움). `emp_dis_obligation_by_type` 은 대상 아님. 재실행 안전 |
| `emp_latest_views_v1130.sql` | **장애인 고용 파일데이터 최신 판 뷰** (v1.13.0) — 연도 칸이 없는 9개 `emp_dis_*` 표마다 가장 최근 판(`src_base_dt` 최댓값)의 행만 보여 주는 뷰 `v_<표>_latest`. 분석 도구(Metabase) 질문이 여러 판을 합산하지 않도록 쓴다. 판 기준일이 모두 비어 있으면 표 전체. 원본 표에 칸을 추가하면 다시 실행. 재실행 안전 |
| `local_stats_welfare_v1140.sql` | **지역 단위 등록장애인 통계·장애인복지시설·공개 데이터 요약표 행** (v1.14.0) — KOSIS 「시군구별,장애정도별,성별 등록장애인수」(`DT_11761_N009`) 통합 테이블 `stats_dis_reg_sgg_by_sev_gen` 과 수집 정보 행, 경기 읍면동별·유형별·정도별 등록장애인 `stats_gg_dis_reg_emd`(시군마다 원천 기준일이 달라 기준일 판을 쌓는다)와 최신 판 뷰 `v_stats_gg_dis_reg_emd_latest`, 경기 장애인복지시설 5종 `poi_welfare_facility`(거주·단기거주·보호작업장·자립생활지원센터·관련 기관, 정원·현원 포함) 신설, 공통 코드·외부 API 정보 `GG_DIS_REG`·`GG_WELFARE`(인증키는 같은 경기데이터드림 키를 쓰는 `GG_CULTURE`/`GG_TOILET` 행에서 복사), 공개 데이터 요약표(`sys_data_summary_info`)에 새 표 3개와 OPEN API 로 공개된 5묶음(문화·체육, 건물 편의시설, 긴급대응 거점, 경기 버스, 철도 역사 편의설비) 행 추가. 적재는 08 `GG_DIS_REG`·`GG_WELFARE` 수집기와 KOSIS 적재 배치. 재실행 안전 |
| `emotion_stats_v1150.sql` | **정서 자립 현황 KOSIS 통계 20종** (v1.15.0) — 06 플랫폼 자립 테마 '정서적 자립'(`self_rlty_type = 'emo'`)에 실을 공개 통계. 장애인삶패널조사(한국장애인개발원, KOSIS 438) 14종(우울수준·자아존중감·자살 생각·스트레스·회복탄력성·주관적 행복감·삶의 만족도·장애수용·장애와 관련한 경험·의사결정 주체·정서적 도움 및 지지·사회적 지지·어려움 상담 상대·차별 경험 및 대처방법)과 장애인고용패널조사·발달장애인 일과 삶 실태조사(한국장애인고용공단, KOSIS 383) 6종의 통합 테이블 `stats_dis_emo_*` 20개, 수집 정보 행, 공개 데이터 요약표 행(분류: 심리·정서 현황 / 지지·관계 현황 / 차별 경험 현황). 적재는 08 KOSIS 적재 배치, 미리보기는 공개 API `/api/v1/basic/emotion/{통계키}`. 재실행 안전 |
| `rpt_emotion_2023_v1160.sql` | **2023년 장애인실태조사 보고서 장애유형별 정서 지표 4종** (v1.16.0) — KOSIS 표로 제공되지 않는 정서 지표를 보건복지부·한국보건사회연구원 「2023년 장애인 실태조사」 보고서(2024-11-13 공개)의 장애유형별 표에서 옮겨 넣는다: 정신건강 지표(표 6-2-79~83), 생활 영역별 만족도·행복감(6-9-1~10), 장애로 인한 어려움·도움받을 사람(6-9-11~15), 차별 인식·장애인차별금지법 인지(6-9-42~44). 통합 테이블 `stats_dis_emo_rpt_*` 4개(c1 장애유형, c2 문항, c3 응답), 분류값 이름, 요약표 행. 원천 코드 `MANUAL_RPT`(공개 보고서 수기 입력, 수집 배치 대상 아님). 다음 판(2026년 조사)은 새 마이그레이션으로 추가. 재실행 안전 |
| `odcloud_dis_collect_v1170.sql` | **장애인 공공 파일데이터 22종 정기 수집 표** (v1.17.0) — 공공데이터포털 파일데이터(자동 변환 OpenAPI)로 08 수집 작업 `ODCLOUD_DIS` 가 매월 최신 판을 적재하는 표 16개. 고용 기록·실적 11종(`emp_dis_employment_info` 취업 정보·`emp_dis_supported_emp` 중증장애인 지원고용·`emp_dis_work_support_cost` 근로지원비용·`emp_dis_placement_subsidy` 취업알선지원금·`emp_dis_vehicle_support` 차량지원결정·`emp_dis_loan_support` 사업주 융자·`emp_dis_levy_report` 부담금 신고 사업체·`emp_dis_incentive_company` 장려금 지원 사업체·`emp_dis_noncompliance_list` 고용의무 불이행 명단공표·`emp_dis_counselor_obligation` 직업생활상담원 선임의무사업체·`emp_dis_job_program_edu` 일자리사업 참여자 교육), 시도별 복지 통계 3종(`stats_dis_alone_service_sido`·`stats_dis_allowance_sido`·`stats_dis_pension_sido`), BF 인증 시설(`poi_bf_certification`), 지원기관 목록 7종을 종류(`org_type`)로 나눈 `poi_dis_support_org`(근로지원인 양성교육기관·인식개선 교육 강사지원 수행기관·인식개선 지정 교육기관·장애인일자리사업 수행기관·중증장애인직업재활 수행기관·고용복지플러스센터·장애인평생교육기관, 원천별 고유 칸은 `detail` JSON). 공통 코드·외부 API 정보 `ODCLOUD_DIS`(인증키는 `ODCLOUD_EMP` 행 값 복사)와 데이터셋별 판 추적 행 22개 (지원기관 목록은 `stat_tbl_id` = `poi_dis_support_org:<종류>`). 공개 데이터 요약표 행은 넣지 않는다(06 플랫폼·OPEN API 노출은 별도). 재실행 안전 |
| `calltaxi_std_collect_v1180.sql` | **교통약자이동지원센터(장애인콜택시) 표준데이터 정기 수집 등록** (v1.18.0) — 08 수집 작업 `STD_CALLTAXI` 가 공공데이터포털 표준데이터 「전국교통약자이동지원센터정보표준데이터」(15028207)를 매월 받아 `poi_emergency_support`(`calltaxi`)에 동기화하도록 공통 코드·외부 API 정보 `STD_CALLTAXI` 등록(인증키는 `ODCLOUD_EMP` 등 같은 포털 키 행 값 복사). 표 변경 없음. 재실행 안전 |
| `kosis_dt_symbol_v1190.sql` | **통계 수치 칸 원천 기호 보존** (v1.19.0) — 숫자형 `dt` 를 가진 `stats_*` 통합 테이블 전부(운영 기준 48개)에 `dt_symbol varchar(10)`(원천 수치가 숫자가 아닐 때의 원래 표기, 예: `'-'`)을 추가하고 `dt` NOT NULL 을 푼다. CHECK `ck_<테이블>_dt_value` — `dt` 와 `dt_symbol` 중 정확히 하나만 값이 있다(숫자 행: `dt`=숫자·`dt_symbol`=NULL / 기호 행: `dt`=NULL·`dt_symbol`=원래 표기). 지금까지 '-'·빈 값이 0 으로 들어가 "0%" 와 "해당 없음" 이 섞이던 것을 구분하기 위한 칸이다. 데이터는 바꾸지 않는다 — 08 v1.26.0 적재기 반영 뒤 KOSIS 배치를 한 번 돌리면 원본에서 다시 옮겨진다. 문자형 `dt` 인 `stats_dis_hlth_disease_cost_sub`(다빈도 상병 순위 — 값이 질병코드·질병명)는 대상이 아니다. 08 v1.26.0 보다 먼저 적용한다. 재실행 안전 |
| `analysis_ml_v1200.sql` | **데이터 분석 모델 결과 테이블** (v1.20.0) — 08 분석 배치(`ANA_ML`)가 적재하는 표 4개와 뷰 1개. `ana_model_run`(모델 실행 1회 = 1행 — 모델·버전·원천 판·건수·평가지표 jsonb·상태), `ana_dropout_factor`(중증장애인 지원고용 훈련 탈락 요인 — 이진 로지스틱 회귀 오즈비·95% 구간·유의확률, 요인·범주 1개 = 1행), `ana_job_group_dist`(취업 직종군 8개 군의 관측·예측 비율 — 다항 로지스틱 회귀, 장애유형·정도별 `BY_DIS` / 조건 고정 연령대별 `BY_AGE`), `ana_anomaly_alert`(KOSIS 통계 이상 의심 값과 검토 상태 `NEW`·`ERROR`·`NORMAL`·`EXCLUDE` — 같은 값이 다음 실행에 다시 잡히면 검토 상태를 이어 받는다), `v_ana_model_latest`(모델별 최근 성공 실행). 결과 표는 실행 행을 참조하며 함께 지워진다. 개인별 예측값은 저장하지 않는다. basic init 에 같은 정의가 있다. 재실행 안전 |

### 스크립트 적용 순서

**새 DB 를 만들 때** — 아래 순서대로 적용한다. init 스크립트는 `DROP TABLE IF EXISTS` 로 시작하므로 **데이터가 있는 DB 에는 실행하지 않는다.**

| 순서 | 파일 | 비고 |
|---|---|---|
| 1 | `iitp_db_schemas_init-deletion_and_creation_basic.sql` | 공통 코드·외부 API 정보·KOSIS 원본/통합 통계 테이블. 다른 파일이 참조하는 `sys_common_code`, `stats_src_data_info` 를 만든다 |
| 2 | `iitp_db_schemas_init-deletion_and_creation_poi.sql` | |
| 3 | `iitp_db_schemas_init-deletion_and_creation_emp.sql` | |
| 4 | `iitp_db_schemas_init-deletion_and_creation_mobility.sql` | |
| 5 | `iitp_db_schemas_init-deletion_and_creation_unst.sql` | |
| 6 | `iitp_db_schemas_init-deletion_and_creation_admin.sql` | |
| 7 | `iitp_db_schemas_init-deletion_and_creation_webPlatform.sql` | |
| 8 | `iitp_db_schemas_init-Required_data_insert-Sys.sql` | 공통 코드·외부 API·통계 소스 초기 데이터. 대상 테이블을 비우고 다시 넣는다(`TRUNCATE ... CASCADE` 포함 — 통계 소스 정보를 참조하는 통합 통계 테이블도 함께 비워진다) |
| 9 | 버전별 마이그레이션 (아래) | |

2~7 은 서로 참조하지 않아 순서를 바꿔도 되지만, 1 은 맨 앞, 8 은 테이블 생성이 모두 끝난 뒤여야 한다.

이 순서만으로 만든 새 DB 의 `sys_data_summary_info` 는 비어 있다(등록 행을 넣는 스크립트가 없다). KOSIS 적재 배치(08-IITP-DABT-PreProcessing)는 통합 테이블마다 이 테이블의 행(`sys_tbl_id` = 통합 테이블명, `status='A'`, `del_yn='N'`)이 있어야 적재를 완료하므로, **KOSIS 적재 전에 대상 통합 테이블의 행을 별도로 등록한다.**

**버전별 마이그레이션** — 파일명의 버전 순서대로 적용한다. 모두 재실행해도 결과가 같다.

| 순서 | 파일 | 새 DB(위 1~8 적용 직후)에서 |
|---|---|---|
| 1 | `mv_poi_latlng_fix.sql` | 데이터 교정 대상 없음, CHECK 제약은 이미 있어 건너뜀 |
| 2 | `accessibility_columns_v140.sql` | 컬럼이 이미 있어 변화 없음 |
| 3 | `low_floor_bus_v150.sql` | 컬럼이 이미 있어 변화 없음 |
| 4 | `emergency_support_v160.sql` | 테이블·컬럼은 이미 있음. 공통 코드 `GG_ASSIST_REPAIR` 등록 |
| 5 | `emergency_support_v170.sql` | 컬럼·인덱스는 이미 있음. 공통 코드 4건 등록 |
| 6 | `stats_intg_unique_v180.sql` | 인덱스가 이미 있어 변화 없음 |
| 7 | `kosis_struct_batch_alert_v190.sql` | 칼럼·표는 이미 있음. 4종 조회 주소·규칙은 초기 데이터와 같은 값으로 다시 씀 |
| 8 | `culture_sports_facility_v1100.sql` | 표·인덱스는 이미 있음. 공통 코드·외부 API 정보 `GG_CULTURE` 등록(인증키는 비어 있음 — 운영자가 채움) |
| 9 | `emp_odcloud_collect_v1110.sql` | 칸은 이미 있음(NOT NULL 해제도 이미 반영). 공통 코드·외부 API 정보 `ODCLOUD_EMP`·판 추적 행 14개 등록(인증키는 공공데이터포털 키를 쓰는 행이 없으면 비어 있음 — 운영자가 채움). 판 추적 행이 `sys_data_summary_info` 의 고용 표 행(`sys_tbl_id` = 표 이름)을 함께 갱신하므로, 새 DB 에서는 그 행을 먼저 등록한다 |
| 10 | `emp_src_base_dt_v1120.sql` | 칸·인덱스가 이미 있어 변화 없음 |
| 11 | `emp_latest_views_v1130.sql` | 뷰가 이미 있어 같은 정의로 다시 만듦 |
| 12 | `local_stats_welfare_v1140.sql` | 표·뷰·인덱스는 이미 있음. N009 수집 정보 행은 초기 데이터에 있어 건너뜀. 공통 코드·외부 API 정보 `GG_DIS_REG`·`GG_WELFARE` 등록(인증키는 같은 원천 키 행이 없으면 비어 있음 — 운영자가 채움), 요약표 행 8개 등록 |
| 13 | `emotion_stats_v1150.sql` | 표·인덱스는 이미 있음. 수집 정보 행은 초기 데이터에 있어 건너뜀, 요약표 행 20개 등록 |
| 14 | `rpt_emotion_2023_v1160.sql` | 표·인덱스는 이미 있음. 공통 코드·외부 API 정보 `MANUAL_RPT`, 수집 정보·분류값·값·요약표 행 4종 등록 |
| 15 | `odcloud_dis_collect_v1170.sql` | 표·인덱스는 이미 있음. 공통 코드·외부 API 정보 `ODCLOUD_DIS`·판 추적 행 22개 등록(인증키는 `ODCLOUD_EMP` 등 같은 포털 키 행이 없으면 비어 있음 — 운영자가 채움) |
| 16 | `calltaxi_std_collect_v1180.sql` | 공통 코드·외부 API 정보 `STD_CALLTAXI` 등록(인증키는 같은 포털 키 행이 없으면 비어 있음 — 운영자가 채움) |
| 17 | `kosis_dt_symbol_v1190.sql` | 칸·NULL 허용은 이미 있음(init 반영). CHECK 제약과 `dt`·`dt_symbol` 설명을 넣는다 |
| 18 | `analysis_ml_v1200.sql` | 표·뷰가 이미 있어 변화 없음 |

init 스크립트는 최신 버전의 테이블 정의를 담고 있으므로, 새 DB 에서 마이그레이션이 하는 일은 공통 코드(`ext_sys_code`) 등록과 일부 제약·설명(17번) 추가뿐이다. 8번(초기 데이터)은 `ext_sys_code` 그룹을 지우고 다시 넣으므로 **마이그레이션은 반드시 8번 뒤에** 적용한다(먼저 적용하면 마이그레이션이 등록한 코드가 지워진다).

**운영 중인 DB** 에는 init·초기 데이터 스크립트를 실행하지 않고, 아직 적용하지 않은 마이그레이션만 버전 순서대로 적용한다. 데이터를 고치는 마이그레이션(`mv_poi_latlng_fix.sql`, `stats_intg_unique_v180.sql`)은 실행 전 대상 테이블을 백업한다.

`KOSIS_stats_data_creation.sql` 은 위 순서에 포함되지 않는다(참고용).

### 이동편의 역 설비 단위 테이블 (v1.3.0)

`poi_station_access_status` 는 역별 개수·유무만 가진다. 국가철도공단 파일데이터를 설비 단위로 적재하는 표 3종을 더했다
(적재는 08-IITP-DABT-PreProcessing `scripts/load_krna_station_csv.py`).

| 테이블 | 원천 파일(공공데이터포털) | 내용 |
|---|---|---|
| `poi_station_elevator_unit` | 수도권1호선_엘리베이터 15041389 · 수도권4호선_엘리베이터 15041392 | 출입구번호·상세위치·정원 |
| `poi_station_toilet_unit` | 수도권1/4호선_화장실 15041254·15041257 · 장애인화장실 15041222·15041225 | 게이트 안/밖·출구·상세위치·구분 (`disabled_yn`) |
| `poi_station_platform` | 수도권1/4호선_승강장_정보 15041192·15041194 · 승강장이격거리 15041514·15041517 | 상하행·안전발판·스크린도어 + 열차 이격거리 min/max/avg(cm) |

⚠️ 이 파일은 앞부분에 `DROP TABLE IF EXISTS` 가 있으므로 운영 DB 에는 **신규 테이블 블록만 발췌**해 적용한다.

교정 마이그레이션은 실행 전 백업이 필요하다.

```bash
pg_dump -U postgres -d iitp_db -t mv_poi --data-only -f mv_poi_backup.sql
psql -U postgres -d iitp_db -v ON_ERROR_STOP=1 -f SQL/mv_poi_latlng_fix.sql
```

## 라이선스

이 프로젝트는 MIT 라이선스로 배포됩니다. 전문은 [LICENSE](LICENSE) 파일을 참고하십시오.

본 연구는 정부(과학기술정보통신부)의 재원으로 정보통신기획평가원의 지원을 받아 수행된 연구입니다.
(연구개발과제번호 RS-2024-003976, 데이터 기반 장애인 데이터 탐색·활용 해결기술 개발)
