# Criando um IP público (permitir conexão fora da rede Azure)
resource "azurerm_public_ip" "ipdinamico-kafka" {
  name                = "ipdinamico-kafka"
  location            = "${local.tags["azureregion"]}"
  resource_group_name = "${local.tags["resourcegroup"]}"
  allocation_method   = "Static"
  sku                 = "Standard"
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_subnet.subrede-aulas
  ]
}

# Configurando uma interface de rede
resource "azurerm_network_interface" "interfaceredevm-kafka" {
  name                = "cardinterface-kafka"
  location            = "${local.tags["azureregion"]}"
  resource_group_name = "${local.tags["resourcegroup"]}"

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subrede-aulas.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.ipdinamico-kafka.id
  }
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_subnet.subrede-aulas,
    azurerm_public_ip.ipdinamico-kafka
  ]
}

resource "azurerm_virtual_machine" "vm-linux-kafka" {
  name                  = "${local.tags["virtualmachineKafka"]}"
  location              = "${local.tags["azureregion"]}"
  resource_group_name   = "${local.tags["resourcegroup"]}"
  network_interface_ids = [azurerm_network_interface.interfaceredevm-kafka.id]
  vm_size               = "${local.tags["instancetype2"]}"

   delete_os_disk_on_termination = true
   delete_data_disks_on_termination = true

  storage_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  storage_os_disk {
    name              = "discosistemaKafka"
    caching           = "ReadWrite"
    create_option     = "FromImage"
    managed_disk_type = "Standard_LRS"
  }

  os_profile {
    computer_name  = "ubuntu-kafka"
    admin_username = "${local.tags["nomeusuariovm"]}"
    admin_password = "${local.tags["senhausuariovm"]}"
  }
  os_profile_linux_config {
    disable_password_authentication = false
  } 
  tags = var.tags
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-kafka,
    azurerm_public_ip.ipdinamico-kafka
  ]
}

resource "time_sleep" "esperar_por_criacao_vm_linux_kafka" {
  depends_on = [azurerm_virtual_machine.vm-linux-kafka,
  azurerm_public_ip.ipdinamico-kafka,
  azurerm_resource_group.resourcegroup_aulas,
  azurerm_network_interface.interfaceredevm-kafka]

  create_duration = "30s"
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "desligar-vm-kafka-automatico" {
  virtual_machine_id = azurerm_virtual_machine.vm-linux-kafka.id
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
    azurerm_network_interface.interfaceredevm-kafka,
    azurerm_virtual_machine.vm-linux-kafka
  ]
}

data "azurerm_public_ip" "ip_kafka" {
  name                = azurerm_public_ip.ipdinamico-kafka.name
  resource_group_name = azurerm_public_ip.ipdinamico-kafka.resource_group_name
  depends_on = [azurerm_virtual_machine.vm-linux-kafka]
}

output "ip_publico_Kafka" {
  value = data.azurerm_public_ip.ip_kafka.ip_address
}

resource "null_resource" "carregar_arquivos_virtualmachine-Kafka" {
  provisioner "remote-exec" {
      connection {
        type = "ssh"
        host = data.azurerm_public_ip.ip_kafka.ip_address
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
      host = data.azurerm_public_ip.ip_kafka.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = "${local.install_docker}"
  }
  
  provisioner "file" {
    source      = "install_kafka_docker.sh"
    destination = "/home/${local.tags["nomeusuariovm"]}/install_kafka_docker.sh"

    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_kafka.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
  }

  provisioner "file" {
    source      = "docker-compose-kafka.yaml"
    destination = "/home/${local.tags["nomeusuariovm"]}/docker-compose-kafka.yaml"

    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_kafka.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
  }

  provisioner "remote-exec" {
    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_kafka.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = [
      "chmod 777 ./install_kafka_docker.sh",
      "./install_kafka_docker.sh"
    ]
  }

  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-kafka,
    azurerm_virtual_machine.vm-linux-kafka,
    time_sleep.esperar_por_criacao_vm_linux_kafka
  ]
}

resource "azurerm_network_interface_security_group_association" "associa-grupo-recursos-vm-kafka" {
  network_interface_id      = azurerm_network_interface.interfaceredevm-kafka.id
  network_security_group_id = azurerm_network_security_group.securitygroup-aulas.id
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-kafka,
    azurerm_virtual_machine.vm-linux-kafka
  ]
}