variable "api_url" {
  description = "CloudStack API 엔드포인트"
  type        = string
  default     = "https://dku.kloud.zone/client/api"
}

variable "api_key" {
  description = "API Key"
  type        = string
  sensitive   = true
}

variable "secret_key" {
  description = "Secret Key"
  type        = string
  sensitive   = true
}

variable "name_prefix" {
  description = "학번_이름 (리소스 이름 생성용)"
  type        = string
}

variable "shared_network_id" {
  description = "SOLID Cloud의 Shared Network ID"
  type        = string
}