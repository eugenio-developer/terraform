#!/bin/bash

# Diretorio base do usuario
USER_HOME="$HOME"

# Diretorio onde o Apache Kafka sera instalado
KAFKA_DIR="$USER_HOME/kafka/"

# Definindo o caminho do arquivo docker-compose.yaml
DOCKER_COMPOSE_FILE="docker-compose-kafka.yaml"

# Obtem o IP privado
IP_PRIVADO=$(hostname -I | awk '{print $1}')

# Obtem o IP publico
IP_PUBLICO=$(curl -s ifconfig.me/ip | grep -oE '[0-9.]+')

cd "$KAFKA_DIR"

# Modifica a linha KAFKA_ADVERTISED_LISTENERS para usar o IP privado
sed -i "s|PLAINTEXT_HOST://localhost:9092|PLAINTEXT_HOST://${IP_PRIVADO}:9092|g" "$DOCKER_COMPOSE_FILE"

# Inicializa os containeres do Apache Kafka

sudo docker-compose -f "$DOCKER_COMPOSE_FILE" up -d;

sudo docker ps -a -q | xargs -n1 docker update --restart=always

# Configurando o docker para ser iniciado automaticamente
echo "Incluindo o docker na inicialização automática do sistema"
sudo systemctl enable docker

echo "Configurando containeres para serem sempre reiniciados..."
# Reinicializa os cotnainers sempre que a máquina é iniciada
sudo docker update --restart=always $(sudo docker ps -q)

echo ""
echo "✅ Apache Kafka iniciado com sucesso!"
echo ""
echo "🌐 Para acessar o Apache Kafka, em um navegador WEB de sua preferencia (Microsoft Edge, Google Chrome, Mozilla Firefox e outros), digite http://$IP_PUBLICO:8080"
echo ""