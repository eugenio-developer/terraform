# Criando um IP público (permitir conexão fora da rede Azure)
resource "azurerm_public_ip" "ipdinamico-airflow-dbt" {
  name                = "ipdinamico-airflow-dbt"
  location            = "${local.tags["azureregion"]}"
  resource_group_name = "${local.tags["resourcegroup"]}"
  allocation_method   = "Static"
  sku                 = "Standard"
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_subnet.subrede-aulas
  ]
}

# Configurando uma interface de rede
resource "azurerm_network_interface" "interfaceredevm-airflow-dbt" {
  name                = "cardinterface-airflow-dbt"
  location            = "${local.tags["azureregion"]}"
  resource_group_name = "${local.tags["resourcegroup"]}"

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subrede-aulas.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.ipdinamico-airflow-dbt.id
  }
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_subnet.subrede-aulas,
    azurerm_public_ip.ipdinamico-airflow-dbt
  ]
}

resource "azurerm_virtual_machine" "vm-linux-airflow-dbt" {
  name                  = "${local.tags["virtualmachineAirflowDbt"]}"
  location              = "${local.tags["azureregion"]}"
  resource_group_name   = "${local.tags["resourcegroup"]}"
  network_interface_ids = [azurerm_network_interface.interfaceredevm-airflow-dbt.id]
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
    name              = "discosistemaAirflowDbt"
    caching           = "ReadWrite"
    create_option     = "FromImage"
    managed_disk_type = "Standard_LRS"
  }

  os_profile {
    computer_name  = "ubuntu-airflow-dbt"
    admin_username = "${local.tags["nomeusuariovm"]}"
    admin_password = "${local.tags["senhausuariovm"]}"
  }
  os_profile_linux_config {
    disable_password_authentication = false
  } 
  tags = var.tags
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-airflow-dbt,
    azurerm_public_ip.ipdinamico-airflow-dbt
  ]
}

resource "time_sleep" "esperar_por_criacao_vm_linux_airflow_dbt" {
  depends_on = [azurerm_virtual_machine.vm-linux-airflow-dbt,
  azurerm_public_ip.ipdinamico-airflow-dbt,
  azurerm_resource_group.resourcegroup_aulas,
  azurerm_network_interface.interfaceredevm-airflow-dbt]

  create_duration = "30s"
}

resource "azurerm_dev_test_global_vm_shutdown_schedule" "desligar-vm-airflow-dbt-automatico" {
  virtual_machine_id = azurerm_virtual_machine.vm-linux-airflow-dbt.id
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
    azurerm_network_interface.interfaceredevm-airflow-dbt,
    azurerm_virtual_machine.vm-linux-airflow-dbt
  ]
}

data "azurerm_public_ip" "ip_airflow_dbt" {
  name                = azurerm_public_ip.ipdinamico-airflow-dbt.name
  resource_group_name = azurerm_public_ip.ipdinamico-airflow-dbt.resource_group_name
  depends_on = [azurerm_virtual_machine.vm-linux-airflow-dbt]
}

output "ip_publico_airflow" {
  value = data.azurerm_public_ip.ip_airflow_dbt.ip_address
}

resource "null_resource" "carregar_arquivos_virtualmachine-Airflow" {
  provisioner "remote-exec" {
      connection {
        type = "ssh"
        host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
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
      host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = "${local.install_docker}"
  }
  
  provisioner "file" {
    source      = "install_airflow_jupyter_docker.sh"
    destination = "/home/${local.tags["nomeusuariovm"]}/install_airflow_jupyter_docker.sh"

    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
  }

  provisioner "file" {
    source      = "Dockerfile-Jupyter"
    destination = "/home/${local.tags["nomeusuariovm"]}/Dockerfile-Jupyter"

    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
  }

  provisioner "file" {
    source      = "install_dbt.sh"
    destination = "/home/${local.tags["nomeusuariovm"]}/install_dbt.sh"

    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
  }

  provisioner "remote-exec" {
    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = [
      "chmod 777 ./install_airflow_jupyter_docker.sh",
      "./install_airflow_jupyter_docker.sh"
    ]
  }
  
  provisioner "remote-exec" {
    connection {
      type = "ssh"
      host = data.azurerm_public_ip.ip_airflow_dbt.ip_address
      user = "${local.tags["nomeusuariovm"]}"
      password = "${local.tags["senhausuariovm"]}"
    }
    inline = [
      "chmod 777 ./install_dbt.sh",
      "./install_dbt.sh"
    ]
  }

  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-airflow-dbt,
    azurerm_virtual_machine.vm-linux-airflow-dbt,
    time_sleep.esperar_por_criacao_vm_linux_airflow_dbt
  ]
}

resource "azurerm_network_interface_security_group_association" "associa-grupo-recursos-vm-airflow-dbt" {
  network_interface_id      = azurerm_network_interface.interfaceredevm-airflow-dbt.id
  network_security_group_id = azurerm_network_security_group.securitygroup-aulas.id
  
  depends_on = [azurerm_resource_group.resourcegroup_aulas,
    azurerm_network_interface.interfaceredevm-airflow-dbt,
    azurerm_virtual_machine.vm-linux-airflow-dbt
  ]
}