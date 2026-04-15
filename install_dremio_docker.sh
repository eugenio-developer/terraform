#!/bin/bash

# Fazer o download da imagem do Dremio
sudo docker pull dremio/dremio-oss

# Executar imagem do Dremio
sudo docker run -d -p 9047:9047 -p 31010:31010 -p 45678:45678 dremio/dremio-oss

# Configurando o docker para ser iniciado automaticamente
echo "Incluindo o docker na inicialização automática do sistema"
sudo systemctl enable docker

echo "Configurando containeres para serem sempre reiniciados..."
# Reinicializa os cotnainers sempre que a máquina é iniciada
sudo docker update --restart=always $(sudo docker ps -q)

# Exibindo mensagem para o usuario
IP_PUBLICO=$(curl -s ifconfig.me/ip | grep -oE '[0-9.]+')

echo "Para acessar, em um navegador WEB de sua preferencia (Microsoft Edge, Google Chrome, Mozilla Firefox e outros), digite http://$IP_PUBLICO:9047"
echo "Faça o cadastro do seu usuário (dica: utilize como username e senha as messmas do arquivo variables.tf)."
echo "Não esqueça o usuário e senha cadastrados, pois não é possível recuperar a conta!"