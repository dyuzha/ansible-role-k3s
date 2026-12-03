# Параметры тестовых VM. Значения проверены на стенде (см. README сценария).
# Подключение к Proxmox задаётся переменными окружения PROXMOX_VE_* (provider.tf).
#
# VM ID не задаются по одной: три VM получают vm_id_base, vm_id_base + 1 и
# vm_id_base + 2, поэтому destroy использует то же значение, с которым создавался
# state, и не читает его из плана или state.

variable "proxmox_ve_endpoint" {
  description = "Proxmox VE API endpoint"
  type        = string
  default     = null
  nullable    = true
}

variable "proxmox_ve_api_token" {
  description = "Proxmox VE API token"
  type        = string
  sensitive   = true
  default     = null
  nullable    = true
}

variable "proxmox_ve_insecure" {
  description = "Disable TLS certificate verification for the local Proxmox certificate"
  type        = bool
  default     = false
  nullable    = false
}

variable "vm_id_base" {
  description = "VM ID первой тестовой VM; следующие две получают +1 и +2"
  type        = number
  default     = 4040
  nullable    = false

  validation {
    condition     = var.vm_id_base >= 4000 && var.vm_id_base <= 4997
    error_message = "vm_id_base должен лежать в диапазоне 4000-4997 стенда и не совпадать с VM ID шаблона 9002."
  }
}

variable "vm_name_prefix" {
  description = "Префикс имён тестовых VM"
  type        = string
  default     = "ansible-test-k3s"
  nullable    = false

  validation {
    condition     = can(regex("^ansible-test-[a-z0-9-]+$", var.vm_name_prefix))
    error_message = "vm_name_prefix должен начинаться с ansible-test- (маркер тестовых VM)."
  }
}

variable "vm_description" {
  description = "Описание тестовых VM"
  type        = string
  default     = "Molecule scenario proxmox (role k3s). Managed by OpenTofu, destroyed after the test."
  nullable    = false
}

variable "template_id" {
  description = "VM ID cloud-init шаблона для клонирования"
  type        = number
  default     = 9002
  nullable    = false
}

variable "node_name" {
  description = "Нода Proxmox, на которой создаются VM"
  type        = string
  default     = "pve"
  nullable    = false
}

variable "pool_id" {
  description = "Пул Proxmox; права API-токена выданы на этот пул"
  type        = string
  default     = "Tofu-pull"
  nullable    = false
}

variable "datastore_id" {
  description = "Datastore для диска клона"
  type        = string
  default     = "local-lvm"
  nullable    = false
}

variable "bridge" {
  description = "Сетевой мост для интерфейса VM"
  type        = string
  default     = "vmbr0"
  nullable    = false
}

variable "agent_wait_timeout" {
  description = "Таймаут ожидания IPv4 от QEMU Guest Agent"
  type        = string
  default     = "10m"
  nullable    = false
}
