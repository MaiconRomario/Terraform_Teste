# ==============================================================================
# CONFIGURAÇÃO DO TERRAFORM E DO PROVEDOR GOOGLE
# ==============================================================================

terraform {
  # Define que vamos usar o provedor "google" da HashiCorp
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0" # Usar qualquer versão compatível a partir da 5.0
    }
  }
}

# Configura o provedor Google com o projeto e a região que vamos usar.
# Os valores vêm das nossas variáveis.
provider "google" {
  project = var.project_id
  region  = var.region
}

# ==============================================================================
# VARIÁVEIS DE ENTRADA
# O "formulário" que define as informações que nosso código precisa.
# ==============================================================================

variable "project_id" {
  description = "O ID do seu projeto no Google Cloud."
  type        = string
  # Sem 'default', o Terraform vai exigir que este valor seja fornecido.
}

variable "region" {
  description = "A região onde os recursos serão criados."
  type        = string
  default     = "southamerica-east1" # Padrão para São Paulo
}

# ==============================================================================
# RECURSOS DE REDE (VPC)
# A fundação da nossa infraestrutura.
# ==============================================================================

# Cria a rede VPC (o "terreno" privado)
resource "google_compute_network" "vpc_network" {
  name                    = "minha-vpc-basica"
  auto_create_subnetworks = true # Google cria as sub-redes automaticamente
}

# ==============================================================================
# RECURSOS DE COMPUTAÇÃO (MÁQUINA VIRTUAL)
# A "casa" que vamos construir no nosso terreno.
# ==============================================================================

resource "google_compute_instance" "vm_basica" {
  # Nome da VM que aparecerá na console do Google
  name         = "minha-primeira-vm"
  
  # Tipo da máquina (e2-micro está na camada gratuita do GCP)
  machine_type = "e2-micro"
  
  # A zona específica dentro da região de São Paulo
  zone         = "southamerica-east1-b"

  # Configuração do disco de inicialização (Boot Disk)
  boot_disk {
    initialize_params {
      # Imagem do sistema operacional que será instalado
      image = "debian-cloud/debian-11"
    }
  }

  # Configuração da interface de rede
  network_interface {
    # Conecta a VM na VPC que criamos acima
    network = google_compute_network.vpc_network.name

    # Este bloco vazio é necessário para que a VM receba um IP público
    access_config {}
  }

  # Tags são úteis para identificar e aplicar regras de firewall
  tags = ["web", "dev"]
}

# ==============================================================================
# SAÍDAS (OUTPUTS)
# Informações úteis que o Terraform exibirá no final.
# ==============================================================================

output "ip_externo_da_vm" {
  description = "O endereço de IP público da máquina virtual criada."
  value       = google_compute_instance.vm_basica.network_interface[0].access_config[0].nat_ip
}

# ==============================================================================
# RECURSOS DE SEGURANÇA (FIREWALL)
# Adicionando uma regra para permitir o tráfego de ping (ICMP).
# ==============================================================================

resource "google_compute_firewall" "allow_ping" {
  # Nome da regra de firewall
  name    = "permitir-ping-icmp"
  
  # Em qual rede esta regra deve ser aplicada? Na nossa VPC, claro.
  network = google_compute_network.vpc_network.name

  # Uma descrição para sabermos o que a regra faz
  description = "Permite tráfego ICMP (ping) de qualquer origem"

  # A ação a ser tomada quando o tráfego corresponder à regra
  allow {
    # O protocolo que queremos permitir. 'icmp' é para o ping.
    protocol = "icmp"
  }

  # De quais endereços de IP o tráfego é permitido?
  # "0.0.0.0/0" significa "qualquer IP da internet".
  # Ótimo para testes, mas em produção você restringiria isso.
  source_ranges = ["0.0.0.0/0"]

  # Aplica esta regra SOMENTE às VMs que tiverem a tag "dev".
  # Nós adicionamos essa tag na nossa VM!
  target_tags = ["dev"]
}