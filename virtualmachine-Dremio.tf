# Criando um IP público (permitir conexão fora da rede Azure)
resource "azurerm_public_ip" "ipdinamico-dremio" {
  name                = "ipdinamico-dremio"
  location            = "${local.tags["azureregion"]}"
  resource_group_name = "${local.tags["resourcegroup"]}"
  allocation_method   = "Static"
  sku                 = "Standard"
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_subnet.subrede-aulas
  ]
}

# Configurando uma interface de rede
resource "azurerm_network_interface" "interfaceredevm-dremio" {
  name                = "cardinterface-dremio"
  location            = "${local.tags["azureregion"]}"
  resource_group_name = "${local.tags["resourcegroup"]}"

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subrede-aulas.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.ipdinamico-dremio.id
  }
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_subnet.subrede-aulas,
    azurerm_public_ip.ipdinamico-dremio
  ]
}

resource "azurerm_virtual_machine" "vm-linux-dremio" {
  name                  = "${local.tags["virtualmachineDremio"]}"
  location              = "${local.tags["azureregion"]}"
  resource_group_name   = "${local.tags["resourcegroup"]}"
  network_interface_ids = [azurerm_network_interface.interfaceredevm-dremio.id]
  vm_size               = "${local.tags["instancetype1"]}"

   delete_os_disk_on_termination = true
   delete_data_disks_on_termination = true

  storage_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  storage_os_disk {
    name              = "discosistemadremio"
    caching           = "ReadWrite"
    create_option     = "FromImage"
    managed_disk_type = "Standard_LRS"
  }

  os_profile {
    computer_name  = "ubuntu-dremio"
    admin_username = "${local.tags["nomeusuariovm"]}"
    admin_password = "${local.tags["senhausuariovm"]}"
  }
  os_profile_linux_config {
    disable_password_authentication = false
  } 
  tags = var.tags
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-dremio,
    azurerm_public_ip.ipdinamico-dremio
  ]
}

resource "time_sleep" "esperar_por_criacao_vm_linux_dremio" {
  depends_on = [azurerm_virtual_machine.vm-linux-dremio,
  azurerm_public_ip.ipdinamico-dremio,
  azurerm_resource_group.resourcegroup_aulas,
  azurerm_network_interface.interfaceredevm-dremio]

  create_duration = "30s"
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "desligar-vm-dremio-automatico" {
  virtual_machine_id = azurerm_virtual_machine.vm-linux-dremio.id
  location           = azurerm_resource_group.resourcegroup_aulas.location
  enabled            = true

  daily_recurrence_time = "0200" # Coloque o horário desejável (padrao, 02h00min)
  timezone              = "E. South America Standard Time"

  notification_settings {
    enabled         = true
    time_in_minutes = "60"
    email = var.tags.Email
  }
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-dremio,
    azurerm_virtual_machine.vm-linux-dremio
  ]
}

data "azurerm_public_ip" "ip_dremio" {
  name                = azurerm_public_ip.ipdinamico-dremio.name
  resource_group_name = azurerm_public_ip.ipdinamico-dremio.resource_group_name
  depends_on = [azurerm_virtual_machine.vm-linux-dremio]
}

output "ip_publico_dremio" {
  value = data.azurerm_public_ip.ip_dremio.ip_address
}

resource "null_resource" "carregar_arquivos_virtualmachine-dremio" {
  provisioner "remote-exec" {
      connection {
        type = "ssh"
        host = data.azurerm_public_ip.ip_dremio.ip_address
        user = "${local.tags["nomeusuariovm"]}"
        password = "${local.tags["senhausuariovm"]}"
      }
      inline = [
        "sudo sed -i \"s/^#\\?\\$nrconf{restart}.*/\\$nrconf{restart} = 'a';/\" /etc/needrestart/needrestart.conf || echo \"\\$nrconf{restart} = 'a';\" | sudo tee -a /etc/needrestart/needrestart.conf"
      ]
    }

  provisioner "remote-exec" {
    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_dremio.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = "${local.install_docker}"
  }
  
  provisioner "file" {
    source      = "install_dremio_docker.sh"
    destination = "/home/${local.tags["nomeusuariovm"]}/install_dremio_docker.sh"

    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_dremio.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
  }


  provisioner "remote-exec" {
    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_dremio.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = [
      "chmod 777 ./install_dremio_docker.sh",
      "./install_dremio_docker.sh"
    ]
  }

  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-dremio,
    azurerm_virtual_machine.vm-linux-dremio,
    time_sleep.esperar_por_criacao_vm_linux_dremio
  ]
}

resource "azurerm_network_interface_security_group_association" "associa-grupo-recursos-vm-dremio" {
  network_interface_id      = azurerm_network_interface.interfaceredevm-dremio.id
  network_security_group_id = azurerm_network_security_group.securitygroup-aulas.id
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-dremio,
    azurerm_virtual_machine.vm-linux-dremio
  ]
}