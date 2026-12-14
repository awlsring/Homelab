terraform {
  required_providers {
    unifi = {
      source  = "ubiquiti-community/unifi"
      version = "0.70.1"
    }
  }
}

provider "unifi" {
  allow_insecure = false
}
