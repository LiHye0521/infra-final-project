# Safe HI (세이프 하이) 클라우드 인프라 설계 및 구축

- **GitHub 공개 저장소:**
[https://github.com/LiHye0521/infra-final-project](https://github.com/LiHye0521/infra-final-project)
- **과목 / 작성자:** 인프라 설계 및 구축 / 단국대학교 컴퓨터공학과 32200792 김리혜
- **주제:** 사내 인사·급여 민감정보 관리 포털(Safe HI) 클라우드 인프라 아키텍처
- **핵심 우선순위:** 1순위 보안·규제 (Security & Compliance) / 2순위 가용성 (Availability)

## 프로젝트 구조
- `terraform/`: SOLID Cloud(Apache CloudStack) 4노드(`web-1`, `web-2`, `cache`, `db`) 선언형 프로비저닝 코드 및 `cloud-init.tftpl`
- `docs/REPORT.md`: 전체 설계·구축·검증·비용·상용화 보고서 (Markdown 버전)
- `scenarios/`: 보안·장애 대응 시나리오 검증 기록
- `ai-log.md`: 생성형 AI 활용 및 직접 검증·수정 이력
- `THIRD_PARTY.md`: 사용 오픈소스 라이선스 및 출처 명세

## 인프라 재현 방법 (Terraform)
> 보안 준수를 위해 실제 자격 증명이 담긴 `terraform.tfvars`와 상태 파일(`*.tfstate`)은 저장소 및 제출물에서 제외하였다.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # 본인 API Key, Secret Key, Shared Network ID 입력
terraform init
terraform fmt && terraform validate
trivy config .                                 # IaC 코드 정적 보안 분석
terraform plan
terraform apply