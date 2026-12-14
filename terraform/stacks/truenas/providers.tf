terraform {
  required_providers {
    truenas = {
      source  = "truenas/truenas"
      version = "1.9.3"
    }
  }
}

provider "truenas" {
  insecure = false
  ca_cert  = "${path.module}/../../certs/truenas.pem"
}
