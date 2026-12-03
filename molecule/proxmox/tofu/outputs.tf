# Выходы для lifecycle Molecule. Секретов здесь нет: только ID, имя и адреса,
# которые сообщает QEMU Guest Agent.

output "nodes" {
  description = "Тестовые VM по именам Molecule instance: ID, имя и IPv4-адреса"
  value = {
    "server" = {
      vm_id = proxmox_virtual_environment_vm.k3s_server.vm_id
      name  = proxmox_virtual_environment_vm.k3s_server.name
      ipv4  = proxmox_virtual_environment_vm.k3s_server.ipv4_addresses
    }
    "agent-1" = {
      vm_id = proxmox_virtual_environment_vm.k3s_agent_1.vm_id
      name  = proxmox_virtual_environment_vm.k3s_agent_1.name
      ipv4  = proxmox_virtual_environment_vm.k3s_agent_1.ipv4_addresses
    }
    "agent-2" = {
      vm_id = proxmox_virtual_environment_vm.k3s_agent_2.vm_id
      name  = proxmox_virtual_environment_vm.k3s_agent_2.name
      ipv4  = proxmox_virtual_environment_vm.k3s_agent_2.ipv4_addresses
    }
  }
}

output "network_interface_names" {
  description = "Имена сетевых интерфейсов, которые видит QEMU Guest Agent"
  value = {
    "server"  = proxmox_virtual_environment_vm.k3s_server.network_interface_names
    "agent-1" = proxmox_virtual_environment_vm.k3s_agent_1.network_interface_names
    "agent-2" = proxmox_virtual_environment_vm.k3s_agent_2.network_interface_names
  }
}
