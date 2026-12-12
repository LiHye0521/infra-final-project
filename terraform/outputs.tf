output "web_ips" {
  description = "웹 서버 IP 목록"
  value       = cloudstack_instance.web[*].ip_address
}

output "cache_ip" {
  description = "캐시 서버 IP"
  value       = cloudstack_instance.cache.ip_address
}

output "db_ip" {
  description = "DB 서버 IP"
  value       = cloudstack_instance.db.ip_address
}

output "ansible_inventory" {
  description = "Ansible 인벤토리 형식 출력"
  value       = <<-EOT
    [web]
    %{ for ip in cloudstack_instance.web[*].ip_address ~}
    ${ip}
    %{ endfor ~}

    [cache]
    ${cloudstack_instance.cache.ip_address}

    [db]
    ${cloudstack_instance.db.ip_address}

    [all:vars]
    ansible_user=ubuntu
  EOT
}