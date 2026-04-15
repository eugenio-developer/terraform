# Arquivo de variáveis de apoio
variable tags {
    default = {
        Aluno = "Eugênio Viana Ferreira" # Coloque seu nome completo
        Disciplina = "Preparação e Integração dos dados" # Insira o nome da disciplina
        Matrícula = "1068891" # Coloque o número que aparece no seu e-mail "XXXXXXX@sga.pucminas.br"
        Email = "1068891@sga.pucminas.br" # Insira o seu e-mail "XXXXXX@sga.pucminas.br"
        Professor = "Victor Sales Silva" # Nome do professor
        IPPessoal = "[\"177.137.210.53\"]" # Utilize o site https://whatismyip.com.br/ para descobrir seu endereço IP (coloque ["XXX.XXX.XXX.XXX", "YYY.YYY.YYY.YYY"] se quiser passar uma lista de IPs)
        Regiao = "canadacentral" # Insira a região onde os seus recursos serão criados - Substitua pela região onde as VM's a serem utilizadas em aula são compatíveis!
    }
}

variable IPPessoal {
    type    = list(string)
    default =  ["177.137.210.53"] # Utilize o site https://whatismyip.com.br/ para descobrir seu endereço IP (coloque ["XXX.XXX.XXX.XXX", "YYY.YYY.YYY.YYY"] se quiser passar uma lista de IPs)
}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

# LEIA OS COMENTÁRIOS ABAIXO, SÃO IMPORTANTES PARA O DECORRER DAS ATIVIDADES E EVITAR CUSTOS / DIFICULDADES COM AS PRÁTICAS!
# CERTIFIQUE-SE DE QUE O TERRAFORM ESTÁ CONFIGURADO CORRETAMENTE. ABRA O TERMINAL E ACESSE A PASTA COM OS SCRIPTS .tf PARA EXECUTAR OS PASSOS A SEGUIR

# 1. EXECUTE O terraform init - INICIALIZA O PROJETO TERRAFORM. NÃO PRECISA EXECUTAR DE NOVO (MAS NÃO APAGUE OS ARQUIVOS CRIADOS)
# 2. EXECUTE O terraform plan - PLANEJA A IMPLANTAÇÃO DOS RECURSOS
# 3. EXECUTE O terraform apply -auto-approve # CRIA A INFRAESTRUTURA NA NUVEM SEM NECESSIDADE DE CONFIRMAÇÃO
# CASO SEJA NECESSÁRIO ALTERAR QUALQUER ITEM (COM A INFRA JÁ CRIADA), EDITE O QUE FOR NECESSÁRIO E REPITA OS PASSOS 2 E 3.

# AVISO: CASO PRECISE REMOVER A INFRAESTRUTURA (E TODOS OS DADOS)
# EXECUTE O terraform destroy -auto-approve # DESTRUA A INFRAESTRUTURA NA NUVEM SEM NECESSIDADE DE CONFIRMAÇÃO

# A variável abaixo usa interpolação de valores da variável tags para definir os recursos que serão criados.
locals {
    descripiton = "Nome dos serviços que serão criados na nuvem. Não modificar (estão parametrizados)"
    tags = {
        azureregion = var.tags["Regiao"] # Região onde os recursos serão criados
        resourcegroup = "rg-${var.tags["Matrícula"]}" # Nome do grupo de recursos (Não modificar o padrão!)
        storageaccount = "stg${var.tags["Matrícula"]}${random_string.suffix.result}" # Nome da conta de armazenamento (Não modificar o padrão!)
        datalake = "datalake-${var.tags["Matrícula"]}" # Nome do datalake (Não modificar o padrão!)
        vnet = "vnet-${var.tags["Matrícula"]}" # Nome da rede virtual (Não modificar o padrão!)
        subnet = "subnet-${var.tags["Matrícula"]}" # Nome da subrede virtual (Não modificar o padrão!)
        securitygroup = "securitygroup-${var.tags["Matrícula"]}" # Nome do grupo de segurança (Não modificar o padrão!)
        virtualmachineAirflowDbt = "VmLinuxAirflowDbt${var.tags["Matrícula"]}" # Nome da máquina virtual onde Airflow e DataHub serão configurados (Não modificar o padrão!)
        virtualmachineDremio = "VmLinuxDremio${var.tags["Matrícula"]}" # Nome da máquina virtual onde o Dremio será configurado (Não modificar o padrão!)
        virtualmachineKafka = "VmLinuxKafka${var.tags["Matrícula"]}" # Nome da máquina virtual onde o Kafka será configurado (Não modificar o padrão!)
        instancetype1 = "Standard_E2as_v4" # Tipo de instância com 2 VCPUs e 16 GB de RAM (usada pelo AIRFLOW/DATAHUB e DREMIO)
        instancetype2 = "Standard_D2s_v3" # Tipo de instância com 2 VCPUs e 8 GB de RAM (usada pelo KAFKA)
        nomeusuariovm = "azureuser" # Nome do usuário para conectar-se as máquinas virtuais. Substituir (se quiser) por um nome de seu conhecimento
        senhausuariovm = "Xa1234@54?2" # Senha associada ao usuário para conectar-se as máquinas virtuais. Substituir (se quiser) por uma senha forte (mínimo de 12 dígitos), letras maiúsculas e minúsculas, caracteres especiais e números"
    }
}

# Variável com a instrução para instalar o Docker e Docker Compose em todas as máquinas virtuais
locals {
    install_docker = [
      "sudo usermod -aG sudo ${local.tags["nomeusuariovm"]}",
      "sudo apt-get update -y",
      "sudo apt-get install -y ca-certificates curl gnupg lsb-release",
      "curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo apt-key add -",
      "sudo add-apt-repository -y 'deb [arch=amd64] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable'",
      "sudo apt-get update -y",
      "sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin",
      "sudo apt install -y docker-compose",
      "sudo usermod -aG docker ${local.tags["nomeusuariovm"]}",
      "exit"
    ]
}