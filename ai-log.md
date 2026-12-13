## AI 활용 기록
* **작업 내용**: Terraform 코드 초안 작성
* **사전 지침**: 변수는 variables.tf로 분리하고, 보안 그룹은 최소 권한으로 설정해 줘.
- **아키텍처 다이어그램 시각화:** Safe HI의 4노드(Web 2, Cache 1, DB 1) 구성 및 네트워크 트래픽 흐름(OpenVPN, 80/443, 6379, 3306)을 기반으로 아키텍처 구성도 이미지를 생성함. 생성된 이미지 내 VM 사양, 포트 번호, 계층 분리 구조가 실제 설계 및 SOLID Cloud 쿼터(5 vCPU / 10 GiB)와 일치함을 직접 검증한 뒤 보고서(그림 1)에 반영함.


* **오류 사례 1**: (AI가 tfvars에 하드코딩하라고 잘못 안내함 -> variables.tf로 수정함)
* **오류 사례 2**: (존재하지 않는 리소스 옵션을 사용함 -> 공식 문서 확인 후 수정함)
* **검증 방법**: terraform validate 및 checkov 정적 분석 통과 확인

# AI 활용 기록

본 프로젝트에서는 설계 검토, Terraform/cloud-init 초안 작성, 오류 원인 분석 과정에서 생성형 AI(Gemini)를 활용하였으며, 모든 산출물은 실제 SOLID Cloud 환경에서 직접 실행·검증하고 수정하였다.

## 1. 초기 설계 및 아키텍처 시각화
- **사전 지침:** 변수는 variables.tf로 분리하고, 자격 증명은 `.gitignore` 대상인 `terraform.tfvars`로 격리하며, 방화벽은 최소 권한 원칙(Default Deny)으로 설계하도록 지침을 지정함.
- **아키텍처 다이어그램 시각화:** Safe HI의 4노드(Web 2, Cache 1, DB 1) 구성 및 네트워크 트래픽 흐름(OpenVPN, 80/443, 6379, 3306)을 기반으로 아키텍처 구성도 이미지를 생성함. 생성된 이미지 내 VM 사양, 포트 번호, 계층 분리 구조가 실제 설계 및 SOLID Cloud 쿼터(5 vCPU / 10 GiB)와 일치함을 직접 검증한 뒤 보고서([그림 1])에 반영함.

## 2. Terraform 구축 과정 오류 식별 및 수정
- **오류 사례 1 (`var.web_count` 미선언):** AI가 작성한 `main.tf`에서 참조한 `web_count` 변수가 `variables.tf`에 누락되어 `terraform validate` 오류 발생 → `variables.tf`에 `web_count`(기본값 `2`)를 직접 추가하고 재검증함.
- **오류 사례 2 (시크릿 분리 및 변수 오용 방지):** 민감 정보가 코드나 변수 설명(`description`)에 노출되지 않도록 `variables.tf`에 `sensitive = true`를 적용하고 `terraform.tfvars`로 완전 분리함.
- **오류 사례 3 (`CloudStack API error 530`):** `name_prefix`에 한글/언더바가 포함된 문제와 `cloud-init.tftpl`의 줄바꿈(CRLF)·한글 주석 인코딩 오류를 `cache` 단독 생성 분리 테스트로 직접 원인 특정하여 영문·숫자 접미사(`32200792`) 및 `LF` 형식으로 수정 후 4노드 배포에 성공함.
* **오류 사례 4**: (AI가 tfvars에 하드코딩하라고 잘못 안내함 -> variables.tf로 수정함)
* **오류 사례 5**: (존재하지 않는 리소스 옵션을 사용함 -> 공식 문서 확인 후 수정함)
* **검증 방법**: terraform validate 및 checkov 정적 분석 통과 확인

## 3. 정적 분석·보안·장애 복구·성능 직접 검증
- **IaC 정적 분석:** `terraform fmt`, `terraform validate` 및 `trivy config terraform/` 실행을 통해 `Misconfigurations: 0` 및 시크릿 하드코딩 부재를 직접 확인함.
- **호스트 방화벽 교차 검증 (`ufw`):** `db-32200792`에 기본 차단 및 웹 계층(`10.0.13.119`, `10.0.13.120`) 한정 `3306/tcp` 허용 후, `web-1` 성공(`succeeded!`)과 `cache` 차단(`timed out`)을 직접 검증함.
- **장애 복구 및 SSH 호스트 키 대응:** `web-1` 및 `db` 강제 삭제 후 `terraform apply` 재구축 시 동일 IP 재할당으로 발생한 `REMOTE HOST IDENTIFICATION HAS CHANGED` 경고를 신규 VM 교체의 정상 현상으로 확인하고, `ssh-keygen -R`로 갱신 후 서비스 기동 및 복구 시간(`web-1` 22.473초, `db` 22.544초), DB 오프사이트 백업 10건 복원(`18:39:19`)을 실측함.
- **부하 분산·성능·캐시·로그 검증:** `cache` 노드에 Nginx 라운드로빈 LB와 `ab -n 1000 -c 50`을 실행해 `8,150.89 RPS`, 에러 `0건`, `p95 10 ms`를 실측하고, Redis 캐시 히트율(`90.9%`)과 `/var/log/auth.log` 감사 로그를 직접 확인함.