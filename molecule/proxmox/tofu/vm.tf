# Тестовые VM для Molecule-сценария proxmox роли k3s: один server и два agent.
# Клоны cloud-init шаблона 9002 в пуле Tofu-pull; адреса получаются по DHCP
# и читаются через QEMU Guest Agent. Все VM подключены к одному мосту vmbr0,
# поэтому агенты видят API-сервер по внутреннему адресу.

locals {
  test_tags = ["molecule", "molecule-proxmox", "k3s"]
}

resource "proxmox_virtual_environment_vm" "k3s_server" {
  name        = "${var.vm_name_prefix}-server"
  description = var.vm_description
  vm_id       = var.vm_id_base
  tags        = concat(local.test_tags, ["server"])

  node_name = var.node_name
  pool_id   = var.pool_id

  clone {
    vm_id        = var.template_id
    datastore_id = var.datastore_id
  }

  network_device {
    bridge = var.bridge
  }

  agent {
    enabled = true
    timeout = var.agent_wait_timeout

    wait_for_ip {
      ipv4 = true
      ipv6 = false
    }
  }

  stop_on_destroy = true

  lifecycle {
    ignore_changes = [
      # Клон наследует cloud-init drive и EFI-диск шаблона; их пересоздание
      # при каждом apply не нужно.
      initialization,
      efi_disk,
    ]
  }
}

resource "proxmox_virtual_environment_vm" "k3s_agent_1" {
  name        = "${var.vm_name_prefix}-agent-1"
  description = var.vm_description
  vm_id       = var.vm_id_base + 1
  tags        = concat(local.test_tags, ["agent"])

  node_name = var.node_name
  pool_id   = var.pool_id

  clone {
    vm_id        = var.template_id
    datastore_id = var.datastore_id
  }

  network_device {
    bridge = var.bridge
  }

  agent {
    enabled = true
    timeout = var.agent_wait_timeout

    wait_for_ip {
      ipv4 = true
      ipv6 = false
    }
  }

  stop_on_destroy = true

  lifecycle {
    ignore_changes = [
      initialization,
      efi_disk,
    ]
  }
}

resource "proxmox_virtual_environment_vm" "k3s_agent_2" {
  name        = "${var.vm_name_prefix}-agent-2"
  description = var.vm_description
  vm_id       = var.vm_id_base + 2
  tags        = concat(local.test_tags, ["agent"])

  node_name = var.node_name
  pool_id   = var.pool_id

  clone {
    vm_id        = var.template_id
    datastore_id = var.datastore_id
  }

  network_device {
    bridge = var.bridge
  }

  agent {
    enabled = true
    timeout = var.agent_wait_timeout

    wait_for_ip {
      ipv4 = true
      ipv6 = false
    }
  }

  stop_on_destroy = true

  lifecycle {
    ignore_changes = [
      initialization,
      efi_disk,
    ]
  }
}
