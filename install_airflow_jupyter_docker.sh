#!/bin/bash

# Variaveis
# Nome do container Jupyter
CONTAINER_NAME=jupyter-notebook-aula
# Nome da rede virtual Docker (aplicações multi-container)
NETWORK_NAME="network-airflow-dbt-jupyter"
# Diretório base do usuário
USER_HOME="/home/azureuser"
# Caminho completo para o diretório airflow
AIRFLOW_DIR="$USER_HOME/airflow"
# Obtém IP da máquina
IP_PUBLICO=$(curl -s ifconfig.me/ip | grep -oE '[0-9.]+')

sudo echo "Iniciando a instalação do Jupyter Notebook e Apache Airflow..."
sudo echo "Configurando o Jupyter Notebook..."

# Verifica se o container já existe e remove se necessário
if [ "$(docker ps -aq -f name=$CONTAINER_NAME)" ]; then
  echo "🧹 Removendo container existente $CONTAINER_NAME..."
  sudo docker rm -f $CONTAINER_NAME
fi

# Cria pastas de trabalho se nao existirem
sudo rm -rf {airflow,notebooks,data,dags,logs,plugins}
sudo mkdir -p {airflow,notebooks,data}
sudo chmod -R 777 {airflow,notebooks,data}

echo "Criando a interface de rede e configurando o Jupyter Notebook..."

# Força remocao de containers conectados a rede
sudo docker network inspect "$NETWORK_NAME" -f '{{range .Containers}}{{.Name}} {{end}}' | xargs -r sudo docker rm -f

# Remove e recria a rede
sudo docker network rm "$NETWORK_NAME"
sudo docker network create "$NETWORK_NAME"

# Cria imagem personalizada do Jupyter Notebook com as bibliotecas necessárias para as práticas
echo "Configurando imagem do Jupyter Notebook para as práticas"
sudo docker build -f Dockerfile-Jupyter -t pyspark-notebook-custom .

# Inicia o container Jupyter com as dependências necessárias
docker run -d \
  --name $CONTAINER_NAME \
  --user root \
  -p 8888:8888 \
  --network network-airflow-dbt-jupyter \
  -v "$(pwd)/notebooks":/home/jovyan \
  -v "$(pwd)/data":/home/jovyan/data \
  pyspark-notebook-custom \
  start-notebook.sh \
  --NotebookApp.token='' \
  --NotebookApp.password='' \
  --NotebookApp.allow_origin='*'

# Aguarda container subir
sleep 3

sudo echo "🧹 Parando e removendo containers do Apache Airflow..."
# Remove containers relacionados ao Airflow
containers=$(sudo docker ps -a --filter "name=airflow" --format "{{.ID}} {{.Names}}")

if [ -z "$containers" ]; then
  echo "Nenhum container do Airflow encontrado para remover."
else
  echo "Containers do Airflow encontrados:"
  echo "$containers"
  # Extrair só os IDs para remover
  container_ids=$(echo "$containers" | awk '{print $1}')
  echo "Removendo containers..."
  echo "$container_ids" | xargs sudo docker rm -f
  echo "Remoção concluída."
fi

# Pré processamento
if [ -d ~/airflow ]; then
    echo "Removendo diretorio existente airflow..."
    sudo rm -rf ~/airflow
fi

# Criar diretórios necessários com permissões adequadas
sudo mkdir -p ~/airflow/{dags,plugins,logs,scripts,datasets}
sudo chmod -R 777 "$AIRFLOW_DIR"/{dags,plugins,logs,scripts,datasets}

echo "Diretorio Airflow e subpastas criadas com sucesso."

# Entrar no diretório airflow
cd "$AIRFLOW_DIR"
echo "Acessando a pasta a seguir: "
echo $AIRFLOW_DIR
# Define as variáveis de usuário para executar o Airflow
# UID e GID do usuário atual
AIRFLOW_UID=$(id -u)
AIRFLOW_GID=$(id -g)

# Cria ou sobrescreve o arquivo .env com os valores
sudo touch "$AIRFLOW_DIR/.env"
sudo sh -c "echo 'AIRFLOW_UID=$AIRFLOW_UID' >> $AIRFLOW_DIR/.env"
sudo sh -c "echo 'AIRFLOW_GID=$AIRFLOW_GID' >> $AIRFLOW_DIR/.env"

# Baixar o docker-compose.yaml do Apache Airflow
sudo curl -LfO 'https://airflow.apache.org/docs/apache-airflow/2.9.3/docker-compose.yaml';
sudo chmod 777 docker-compose.yaml;

# Desabilitar os DAGs de exemplo
sudo sed -i "s/.*AIRFLOW__CORE__LOAD_EXAMPLES.*$/    AIRFLOW__CORE__LOAD_EXAMPLES: 'false'/" docker-compose.yaml
echo "Dags de exemplo desabilitadas no docker-compose.yaml com sucesso."

sudo sed -i '/^  volumes:/a \ \ \ \ \- /var/run/docker.sock:/var/run/docker.sock' "$AIRFLOW_DIR/docker-compose.yaml"
sudo sed -i '/^  airflow-worker:/a\    user: root' "$AIRFLOW_DIR/docker-compose.yaml"

# Subindo o Apache Airflow
sudo docker-compose up -d;

echo "Servico inicializado com sucesso. Aguarde alguns instantes para conectar-se ao Apache Airflow."

# Configurando o docker para ser iniciado automaticamente
echo "Incluindo o docker na inicialização automática do sistema"
sudo systemctl enable docker

echo "Configurando containeres para serem sempre reiniciados..."
# Reinicializa os cotnainers sempre que a máquina é iniciada
sudo docker update --restart=always $(sudo docker ps -q)

echo ""
echo "✅ Jupyter iniciado com sucesso!"
echo ""
echo "🌐 Para acessar o Jupyter Notebook, em um navegador WEB de sua preferencia (Microsoft Edge, Google Chrome, Mozilla Firefox e outros), digite http://$IP_PUBLICO:8888"
echo ""
echo "📂 Diretórios montados:"
echo "   notebooks/  →  /home/jovyan/notebooks/"
echo "   data/       →  /home/jovyan/data/"
echo ""
echo "✅ Apache Airflow iniciado com sucesso!"
echo ""
echo "🌐 Para acessar o Apache Airflow, em um navegador WEB de sua preferencia (Microsoft Edge, Google Chrome, Mozilla Firefox e outros), digite http://$IP_PUBLICO:8080"
echo "Na tela de login, insira as credenciais a seguir..."
echo "Usuario: airflow"
echo "Senha: airflow"