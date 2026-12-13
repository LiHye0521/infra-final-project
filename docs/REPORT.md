# Safe HI(세이프하이) 인프라 설계 및 구축 보고서

## 1. 기획 및 요구사항
- **시스템명:** Safe HI (Human Information — 사내 인사·급여 민감정보 관리 포털)
- **타깃 고객 및 규모:** 임직원 약 300명 규모의 기업 내부 사용자(일반 직원 ~280명, 인사·급여 운영자 ~15명, 보안·시스템 관리자 ~5명). 평시 동시 접속 20~40명, 급여일·연말정산 피크 동시 접속 100~150명 가정.
- **우선순위 선정:**
  - **1순위: 보안·규제** — 인사·급여 민감정보의 기밀성·무결성 보호, 최소 권한 접근 제어, 계층 분리, 코드/저장소 내 시크릿 유출 차단, 인증·접근 감사 로그 확보
  - **2순위: 가용성** — 급여 조회 및 정산 기간 중 서비스 중단 최소화, 웹/앱 이중화를 통한 단일 장애점(SPOF) 제거 및 장애 대응·복구 검증
- **트레이드오프:**
  - **보안·가용성 우선 vs 비용·단순성 일부 양보:** 단일 서버 구성 대신 웹/앱 2중화 + 캐시 + DB 4노드 구조(총 5 vCPU / 10 GiB)를 채택하여 자원 한도(6 vCPU / 12 GiB) 내에서 가용성과 계층 분리를 확보함.
  - **격리망 MTU 제약 회피 및 VPN 경계 통제:** SOLID Cloud 환경의 격리망 MTU 이슈를 피하기 위해 Shared Network(`10.0.0.0/16`)를 사용하되, 외부 공인 인터넷 직접 노출 없이 OpenVPN 내부망 경계와 호스트 방화벽(`ufw`), 최소 권한 SSH 키 인증으로 접근을 통제함.

## 2. 아키텍처 설계 및 자원 배분
| 노드 역할 | 인스턴스명 | 스펙 (vCPU / RAM) | 주요 소프트웨어 및 보안·가용성 역할 |
| :--- | :--- | :--- | :--- |
| **Web/App 1** | `web-1-32200792` | Small (1 vCPU / 2 GiB) | Nginx 리버스 프록시 + 앱 서버, 보안 헤더/TLS·접근 제어, 이중화 노드 1 |
| **Web/App 2** | `web-2-32200792` | Small (1 vCPU / 2 GiB) | Nginx 리버스 프록시 + 앱 서버, 장애 시 트래픽 승계(이중화 노드 2) |
| **Cache/Session** | `cache-32200792` | Small (1 vCPU / 2 GiB) | Redis 세션·조회 캐시, 내부망(Web 서버 IP만 허용) 접근 제한 |
| **Database** | `db-32200792` | Medium (2 vCPU / 4 GiB) | MariaDB 인사·급여 원장 DB, 외부 차단 및 Web 서버 대역만 3306 허용 |
| **합계** | **총 4대** | **5 vCPU / 10 GiB** | **SOLID Cloud 계정 한도(6 vCPU / 12 GiB) 내 최적 배치** |

## 3. IaC 환경 및 리소스 조회 구성
- SOLID Cloud(`DKU`)의 Zone, Ubuntu 24.04 템플릿, Compute Offering(`Small`, `Medium`)을 `data` 블록으로 조회해 환경 종속 ID 하드코딩을 줄임.
- API 자격 증명(`api_key`, `secret_key`)과 네트워크 식별자(`shared_network_id`)는 변수 및 `terraform.tfvars`로 분리하고 `.gitignore`와 Gitleaks로 유출을 차단함.

## 4. Terraform 기반 인프라 프로비저닝 및 자동화 구축

### 4.1 선언형 인프라(IaC) 코드 구조 및 자원 배치

Safe HI 시스템의 웹·캐시·데이터베이스 계층을 수동 콘솔 작업 없이 일관되게 재현할 수 있도록 Terraform(`cloudstack/cloudstack ~> 0.5.0`) 기반의 IaC 코드를 작성하였다. 클라우드 환경 정보(`Zone`, `Template`, `Service Offering`)는 `data` 블록으로 동적 조회하고, 민감 정보(API Key, Secret Key)와 환경 종속 값(`Shared Network ID`, 학번 접미사)은 `terraform.tfvars`로 분리한 뒤 `.gitignore`에 등록하여 GitHub 저장소에 시크릿이 노출되지 않도록 관리하였다.

| 파일명 | 주요 역할 |
| :--- | :--- |
| `terraform/provider.tf` | Apache CloudStack Provider 버전(`~> 0.5.0`) 고정 및 API 엔드포인트 인증 연결 |
| `terraform/variables.tf` | API 자격 증명(`sensitive = true`), `web_count`, `name_prefix`, `shared_network_id`, `vm_password` 변수 정의 |
| `terraform/data.tf` | `DKU` Zone, `^Ubuntu_24.04$` Featured 템플릿, `Small`·`Medium` 컴퓨트 오퍼링 동적 조회 |
| `terraform/main.tf` | `web`(2대, `count`), `cache`(1대), `db`(1대) 총 4개 인스턴스 및 역할별 `user_data` 정의 |
| `terraform/templates/cloud-init.tftpl` | 부팅 시 역할별 패키지 설치 및 `/etc/dku-lab-role` 기록을 수행하는 초기화 템플릿 |
| `terraform/outputs.tf` | 프로비저닝된 4개 노드의 사설 IP 및 Ansible 연동용 `inventory.ini` 포맷 출력 |

전체 인프라는 계정 자원 한도(인스턴스 8대, 6 vCPU, 12 GiB RAM, 주 스토리지 120 GiB) 내에서 여유를 두고 **총 4대(5 vCPU, 10 GiB RAM, 주 스토리지 80 GiB)**로 배치하였다.

| 인스턴스명 | 역할 | 오퍼링 (vCPU / RAM) | 할당 사설 IP | 설치 패키지 (`cloud-init`) |
| :--- | :--- | :--- | :--- | :--- |
| `web-1-32200792` | 웹 서버 1 | Small (1 vCPU / 2 GiB) | `10.0.13.120` | `nginx`, `curl`, `ufw` |
| `web-2-32200792` | 웹 서버 2 | Small (1 vCPU / 2 GiB) | `10.0.13.119` | `nginx`, `curl`, `ufw` |
| `cache-32200792` | 캐시 서버 | Small (1 vCPU / 2 GiB) | `10.0.13.117` | `redis-server`, `ufw` |
| `db-32200792` | DB 서버 | Medium (2 vCPU / 4 GiB) | `10.0.13.118` | `mariadb-server`, `ufw` |
| **합계** | **4개 노드** | **5 vCPU / 10 GiB** | **Shared Network** | **역할별 자동 구성 완료** |

---

### 4.2 인프라 프로비저닝 실행 및 멱등성 검증

작성한 코드는 `terraform fmt` 및 `terraform validate`로 문법과 변수 참조를 검증한 뒤, `terraform apply`를 통해 SOLID Cloud(`DKU` Zone)에 배포하였다. `cache` 노드 단독 검증 이후 나머지 `web[0]`, `web[1]`, `db` 3개 노드를 병렬 생성한 결과 1분 이내(`db` 28초, `web[1]` 36초, `web[0]` 55초)에 모든 인스턴스가 정상 생성되었다.

![terraform apply 완료 결과]
> **[그림 3]** `terraform apply` 실행을 통한 Safe HI 4노드 인프라 프로비저닝 완료 결과

SOLID Cloud 웹 콘솔(`Compute > Instances`)에서 확인한 결과, 코드에 선언한 4개 인스턴스(`web-1-32200792`, `web-2-32200792`, `cache-32200792`, `db-32200792`)가 모두 `Running` 상태로 정상 기동되었으며, `Shared Network` 대역의 사설 IP(`10.0.13.117`~`10.0.13.120`)와 오퍼링(`Small`/`Medium`)이 설계대로 정확히 할당된 것을 확인하였다.

![SOLID Cloud 콘솔 인스턴스 목록]
> **[그림 4]** SOLID Cloud 콘솔에 정상 기동된 Safe HI 4개 노드 목록 및 사설 IP 할당 현황

프로비저닝 완료 후 `terraform plan`을 재실행하여 실제 클라우드 인프라와 Terraform State 파일 간의 일치 여부를 점검하였다. 그 결과 `No changes. Your infrastructure matches the configuration. 메시지가 출력되어, 동일 코드를 반복 실행해도 불필요한 변경이 발생하지 않는 IaC 멱등성(Idempotency)을 검증하였다.

![terraform plan 멱등성 검증]
> **[그림 5]** `terraform plan` 재실행을 통한 인프라 상태 일치 및 멱등성(`No changes`) 검증 결과

---

### 4.3 `cloud-init` 기반 역할별 초기화 검증

OpenVPN을 통해 내부망에 접속한 뒤, 웹 서버 1번 노드(`web-1-32200792`, `10.0.13.120`)에 SSH로 로그인하여 `cloud-init` 자동화 스크립트가 정상 수행되었는지 확인하였다.

1. `/etc/dku-lab-role` 파일 조회 결과 해당 노드의 역할인 `web`이 정상 기록되어 있음을 확인하였다.
2. `cloud-init status --wait` 실행 결과 `status: done`이 반환되어 부팅 시 초기화 작업이 오류 없이 종료되었음을 확인하였다.
3. `systemctl is-active nginx` 실행 결과 `active`가 출력되어, 별도의 수동 설치 없이 웹 서버 패키지가 자동 설치 및 기동되었음을 확인하였다.

![web-1 SSH 및 cloud-init 검증]
> **[그림 6]** `web-1-32200792`(`10.0.13.120`) SSH 접속을 통한 `cloud-init` 완료 상태, 역할 식별 파일 및 `nginx` 서비스 정상 기동 검증

---

### 4.4 구축 과정 트러블슈팅

프로비저닝 과정에서 발생한 주요 오류와 원인 분리·해결 절차는 다음과 같다.

| 발생 오류 | 원인 분석 | 해결 조치 |
| :--- | :--- | :--- |
| `Reference to undeclared input variable` (`var.web_count`) | `main.tf`의 `count` 속성에서 참조하는 `web_count` 변수가 `variables.tf`에 누락됨 | `variables.tf`에 `web_count`(기본값 `2`) 변수를 선언하고 `terraform validate` 재검증 |
| `CloudStack API error 530 (4250)` — 호스트명 오류 | `name_prefix`에 한글(`김리혜`)과 언더바(`_`)가 포함되어 CloudStack 호스트명 규칙 위반 | `terraform.tfvars`의 `name_prefix`를 영문·숫자 형식(`32200792`)으로 수정 |
| `CloudStack API error 530 (4250)` — `user_data` 전달 오류 | `user_data` 주석 처리 후 `cache` 1대 단독 생성 테스트에서 정상 생성됨을 확인하여 `cloud-init.tftpl` 전달 문제로 원인 특정 | `cloud-init.tftpl` 내 한글 주석 제거, 파일 줄바꿈 형식 `LF` 통일 및 인코딩 적용 후 전체 4대 배포 성공 |

---

## 5. 핵심 시나리오 실증 검증 및 포스트모템

### 5.1 시나리오 1: 최소 권한 기반 호스트 방화벽(`ufw`) 계층 분리 검증
- `db-32200792`(`10.0.13.118`)에 `ufw default deny incoming` 적용 후 SSH(`22/tcp`) 및 웹 계층(`10.0.13.119`, `10.0.13.120`)의 `3306/tcp` 접근만 허용하였다.
- `nc -vz -w 3` 교차 검증 결과 `web-1`(`10.0.13.120`) → `db:3306`은 `succeeded!`로 연결된 반면, 비인가 노드 `cache`(`10.0.13.117`) → `db:3306`은 `timed out`으로 완전 차단됨을 확인하였다.

### 5.2 시나리오 2-A: 웹 노드 단일 장애(SPOF) 대응 및 IaC 재구축 검증
- 장애 전 `web-1`, `web-2` 모두 `HTTP/1.1 200 OK`를 확인한 뒤, `terraform destroy -target='cloudstack_instance.web[0]'`로 `web-1`을 강제 삭제(15초 소요)하였다.
- 장애 중에도 `web-2`(`10.0.13.119`)는 `HTTP/1.1 200 OK` 응답을 무중단 유지하였으며, `time terraform apply -auto-approve` 실행 결과 **`22.473초`(`real 0m22.473s`)** 만에 신규 `web-1`이 재구축되고 `cloud-init` 완료(`status: done`, `18:29:21`) 및 `nginx active`가 정상 복구되었다.

### 5.3 시나리오 2-B: DB 장애 주입 및 오프사이트 백업 기반 RPO/RTO 실측
- `db-32200792`의 `safehi.payroll` 테이블에 10건을 입력해 `mysqldump`로 백업(`safehi_backup.sql`, 2,490 Bytes)하고 외부 제어 호스트(`~/dr-backup/`)에 오프사이트 격리 보관하였다.
- 2건을 추가(총 12건)한 뒤 `db` 인스턴스를 강제 삭제하고 `time terraform apply -auto-approve`로 재구축한 결과 **`22.544초`(`real 0m22.544s`)** 만에 동일 사양(`Medium`)의 DB 노드가 복구되었다.
- `cloud-init` 및 `mariadb active` 확인 후 오프사이트 백업을 복원(`18:39:19`)하여 **10건(`after_restore: 10`)의 데이터 정합성**과 실제 RPO(백업 이후 2건 손실)를 정량 검증하였다.

### 5.4 포스트모템 및 개선 과제
1. **DB SPOF 및 RPO 공백 개선:** 주기적 자동 백업(`cron`)과 MariaDB Binlog 기반 시점 복구(PITR) 또는 Primary-Replica 이중화 도입 필요.
2. **보안 설정 드리프트 방지:** 재구축 시 초기화되는 `ufw` 규칙을 `cloud-init.tftpl` 또는 `outputs.tf`(`inventory.ini`) 연계 Ansible 플레이북으로 코드화 필요.
3. **자동 페일오버:** 웹 계층 앞단에 Health Check 기반 로드밸런서를 상시 배치하여 장애 노드 자동 제외 완성 필요.

---

## 6. 추가 검증: IaC 정적 분석, 부하 분산·성능, 캐시 및 관측성

### 6.1 IaC 코드 정적 분석 (Trivy)
- `trivy config terraform/` 실행 결과 **`Misconfigurations: 0` (Clean)**을 확인하였으며, 파서 로그를 통해 `api_key`, `secret_key` 등 민감 변수가 `.tf` 코드에 하드코딩되지 않고 `terraform.tfvars`로 안전하게 분리되어 있음을 이중 검증하였다.

### 6.2 부하 분산(LB) 및 부하 테스트 성능 검증
- Nginx 라운드로빈 로드밸런서(`upstream safehi_web`, `max_fails=2 fail_timeout=5s`) 구성 후 6회 연속 요청에서 `web-1`과 `web-2`가 1:1로 교차 응답함을 확인하였다.
- `ab -n 1000 -c 50 http://127.0.0.1/` 부하 테스트 결과 **실패 0건(에러율 0%)**, 처리량 **`8,150.89 RPS`**, 평균 지연시간 `6.134 ms`, 중앙값 `5 ms`, **`p95 10 ms`**, 최대 `15 ms`를 달성하였다.

### 6.3 Redis 캐시 히트율 및 보안 감사 로그 관측성 검증
- Redis(`cache-32200792`)에서 `payroll:32200792` 10회 조회 및 미존재 키 1회 조회 후 `INFO stats` 확인 결과 `keyspace_hits: 10`, `keyspace_misses: 1`로 **캐시 히트율 `90.9%`**를 기록하였다.
- `/var/log/auth.log`에서 내부망(`10.0.0.10`) SSH 인증 성공(`Accepted password`) 및 `sudo` 루트 권한 실행 이력이 정상 수집됨을 확인하였다.

### 6.4 목표 SLO 대비 실측 결과 종합 비교

| 검증 영역 | 지표 (SLI) | 목표 (SLO) | 실측 결과 | 달성 여부 |
| :--- | :--- | :--- | :--- | :---: |
| 보안 (계층 분리) | 비인가 노드(`cache`)의 DB(`3306`) 차단 | 100% 차단 | `timed out` 완전 차단 (`web-1`만 허용) | 달성 |
| 보안 (IaC 스캔) | Trivy 정적 분석 설정 오류 | 0건 | `Misconfigurations: 0` | 달성 |
| 가용성 (부하) | 동시 접속 50명, 1,000건 에러율 | < 0.1% | 0% (실패 0건, 8,150.89 RPS) | 달성 |
| 성능 (지연시간) | p95 응답 지연시간 | 500 ms 이하 | 10 ms (최대 15 ms) | 달성 |
| 캐시 효율 | Redis 캐시 히트율 | 80% 이상 | 90.9% (`hits: 10 / misses: 1`) | 달성 |
| 장애 복구 (RTO) | 단일 노드 장애 시 IaC 재구축 시간 | 5분 이내 | `web-1` 22.473초 / `db` 22.544초 | 달성 |
| 데이터 복구 (RPO) | DB 소실 시 백업 정합성 복원 | 최근 백업 시점 | 12건 중 10건 복원 (2건 손실) | 검증 완료 |

---

## 7. 클라우드 비용 산정, 상용화 검토 및 AI 활용 회고

### 7.1 AWS 동급 사양 기준 월간 예상 비용 산정 (서울 리전 On-Demand 730h)

| 구성 요소 | SOLID Cloud 사양 | AWS 동급 리소스 | 수량 | 월 예상 비용 (USD) |
| :--- | :--- | :--- | :---: | :---: |
| Web/App 노드 | Small (1 vCPU / 2 GiB) | `t3.small` (2 vCPU / 2 GiB) | 2대 | 약 $38.00 |
| Cache/LB 노드 | Small (1 vCPU / 2 GiB) | `t3.small` (2 vCPU / 2 GiB) | 1대 | 약 $19.00 |
| Database 노드 | Medium (2 vCPU / 4 GiB) | `t3.medium` (2 vCPU / 4 GiB) | 1대 | 약 $38.00 |
| 블록 스토리지 | 노드당 20 GiB (총 80 GiB) | EBS `gp3` (80 GiB) | 80 GiB | 약 $7.30 |
| 백업 및 네트워크 | 오프사이트 백업 / 내부망 | S3 Standard (50 GB) + 전송 | 1식 | 약 $3.00 |
| **합계** | **4노드 (5 vCPU / 10 GiB)** | **EC2 기반 4노드 구성** | **-** | **약 $105.30 / 월** |

### 7.2 상용화 전환 로드맵
1. **관리형 데이터 계층 전환:** AWS RDS Multi-AZ(자동 페일오버, PITR, KMS 암호화) 및 ElastiCache 도입으로 DB SPOF와 RPO 공백 해소.
2. **네트워크·접근 제어 고도화:** AWS ALB + ACM(TLS 1.3) + WAF 배치 및 SSM Session Manager 기반 키리스 접근, Prometheus/Grafana 중앙 관측 구축.
3. **CI/CD 및 구성 자동화:** GitHub Actions에 `terraform validate`·`trivy`·`gitleaks` 연동 및 Ansible 기반 호스트 방화벽 코드화.

### 7.3 AI 활용 회고
- 생성형 AI(Gemini)를 설계 검토와 코드 초안 작성에 활용하되, `var.web_count` 누락, CloudStack 호스트명·`cloud-init` 인코딩 오류, 정적 분석 및 실측 검증을 모두 직접 수행하고 `ai-log.md`에 기록하였다.

---

## 8. 결론

사내 인사·급여 민감정보 관리 포털 Safe HI를 대상으로 **보안·규제(1순위)**와 **가용성(2순위)**을 최우선 목표로 삼아 SOLID Cloud 위에 4노드 인프라를 Terraform과 `cloud-init`으로 선언형 구축하였다. Trivy 정적 분석(`Misconfigurations: 0`), `ufw` 교차 차단, Nginx LB 부하 테스트(`8,150.89 RPS`, 에러 `0건`, `p95 10 ms`), Redis 캐시(`90.9%`), 보안 감사 로그, 웹·DB 장애 재구축(`22.473초`/`22.544초`) 및 오프사이트 백업 복원(`10건`)을 정량적으로 검증하였으며, AWS 동급 비용 산정(`약 $105.30/월`)과 상용화 로드맵까지 도출하여 프로젝트를 완결하였다.