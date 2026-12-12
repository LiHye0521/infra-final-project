locals {
  user_data = {
    web = templatefile("${path.module}/templates/cloud-init.tftpl", {
      role        = "web"
      packages    = ["nginx", "curl", "ufw"]
      vm_password = var.vm_password
    })
    cache = templatefile("${path.module}/templates/cloud-init.tftpl", {
      role        = "cache"
      packages    = ["redis-server", "ufw"]
      vm_password = var.vm_password
    })
    db = templatefile("${path.module}/templates/cloud-init.tftpl", {
      role        = "db"
      packages    = ["mariadb-server", "ufw"]
      vm_password = var.vm_password
    })
  }
}

resource "cloudstack_instance" "web" {
  count            = var.web_count
  name             = "web-${count.index + 1}-${var.name_prefix}"
  display_name     = "web-${count.index + 1}-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = var.shared_network_id
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  expunge          = true
  user_data        = local.user_data["web"]
}

resource "cloudstack_instance" "cache" {
  name             = "cache-${var.name_prefix}"
  display_name     = "cache-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = var.shared_network_id
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  expunge          = true
  user_data        = local.user_data["cache"]
}

resource "cloudstack_instance" "db" {
  name             = "db-${var.name_prefix}"
  display_name     = "db-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.medium.id
  network_id       = var.shared_network_id
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  expunge          = true
  user_data        = local.user_data["db"]
}