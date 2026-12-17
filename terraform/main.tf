terraform {
  required_version = ">= 1.9.0"
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

variable "port" {
  type    = number
  default = 8082
}

variable "revision" {
  type    = string
  default = "one"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "jwt_secret" {
  type      = string
  sensitive = true
}

resource "docker_network" "app" {
  name = "ssed-tf-net"
}

resource "docker_volume" "db" {
  name = "ssed-tf-db"
}

resource "docker_image" "images" {
  for_each = {
    postgres = "postgres:16-alpine"
    redis    = "redis:7-alpine"
    backend  = "localhost:5000/ssed-backend:1.0.0"
    frontend = "localhost:5000/ssed-frontend:1.0.0"
  }
  name         = each.value
  keep_locally = true
}

resource "docker_container" "postgres" {
  name  = "ssed-tf-postgres"
  image = docker_image.images["postgres"].image_id
  env   = ["POSTGRES_DB=taskflow", "POSTGRES_USER=taskflow", "POSTGRES_PASSWORD=${var.db_password}"]
  networks_advanced {
    name    = docker_network.app.name
    aliases = ["postgres"]
  }
  volumes {
    volume_name    = docker_volume.db.name
    container_path = "/var/lib/postgresql/data"
  }
  upload {
    content = file("${path.module}/../backend/db/init.sql")
    file    = "/docker-entrypoint-initdb.d/init.sql"
  }
}

resource "docker_container" "redis" {
  name  = "ssed-tf-redis"
  image = docker_image.images["redis"].image_id
  networks_advanced {
    name    = docker_network.app.name
    aliases = ["redis"]
  }
}

resource "docker_container" "backend" {
  name       = "ssed-tf-backend"
  image      = docker_image.images["backend"].image_id
  depends_on = [docker_container.postgres, docker_container.redis]
  restart    = "unless-stopped"
  env = [
    "DATABASE_URL=postgres://taskflow:${var.db_password}@postgres:5432/taskflow",
    "REDIS_URL=redis://redis:6379",
    "JWT_SECRET=${var.jwt_secret}"
  ]
  networks_advanced {
    name    = docker_network.app.name
    aliases = ["backend"]
  }
}

resource "docker_container" "frontend" {
  name       = "ssed-tf-frontend"
  image      = docker_image.images["frontend"].image_id
  depends_on = [docker_container.backend]
  networks_advanced {
    name = docker_network.app.name
  }
  labels {
    label = "revision"
    value = var.revision
  }
  ports {
    internal = 80
    external = var.port
    ip       = "127.0.0.1"
  }
}

output "app_url" {
  value = "http://127.0.0.1:${var.port}"
}


variable "environment_label" {
  type    = string
  default = "local"
}

resource "terraform_data" "metadata" {
  input = {
    environment = var.environment_label
    frontend    = docker_container.frontend.name
  }
}

output "deployment_metadata" {
  value = terraform_data.metadata.output
}
