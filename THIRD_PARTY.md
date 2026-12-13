# 사용한 오픈소스 라이선스 및 출처

본 프로젝트의 인프라 구축, 자동화, 보안 검증 및 성능 측정에 사용한 오픈소스 소프트웨어의 라이선스와 공식 출처는 다음과 같다.

| 소프트웨어 | 활용 용도 | 라이선스 | 공식 출처 |
| :--- | :--- | :--- | :--- |
| **Terraform** | 선언형 인프라(IaC) 프로비저닝 | BSL 1.1 | https://github.com/hashicorp/terraform |
| **Terraform Provider for Apache CloudStack** | SOLID Cloud(CloudStack) API 연동 | MPL-2.0 | https://github.com/apache/cloudstack-terraform-provider |
| **Ubuntu Server 24.04 LTS** | VM 기본 운영체제 | GPL / Open Source | https://ubuntu.com/legal/intellectual-property-policy |
| **cloud-init** | VM 최초 부팅 시 역할별 패키지 자동 초기화 | GPLv3 / Apache-2.0 | https://github.com/canonical/cloud-init |
| **Nginx** | 웹 서버 및 L7 라운드로빈 로드밸런서 | 2-Clause BSD | https://nginx.org/LICENSE |
| **Redis** | 인메모리 세션 및 조회 캐시 서버 | RSALv2 / SSPLv1 | https://github.com/redis/redis |
| **MariaDB** | 인사·급여 원장 관계형 데이터베이스 | GPLv2 | https://github.com/MariaDB/server |
| **UFW (Uncomplicated Firewall)** | 호스트 기반 최소 권한 방화벽 통제 | GPLv3 | https://launchpad.net/ufw |
| **Trivy** | Terraform IaC 코드 정적 보안 분석 | Apache-2.0 | https://github.com/aquasecurity/trivy |
| **ApacheBench (`apache2-utils`)** | 웹 계층 부하 테스트(RPS/지연시간 측정) | Apache-2.0 | https://httpd.apache.org/docs/2.4/programs/ab.html |

# 버전정리
Terraform (>= 1.x), CloudStack Provider (~> 0.5.0), Ubuntu (24.04 LTS), Nginx (1.24.0), Redis (7.x), MariaDB (10.11), ApacheBench (2.3), Trivy (0.x)