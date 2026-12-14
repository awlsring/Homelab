resource "b2_bucket" "cnpg_backups" {
  bucket_name = "awlsring-homelab-cnpg-db-backups"
  bucket_type = "allPrivate"

  default_server_side_encryption {
    algorithm = "AES256"
    mode      = "SSE-B2"
  }

  lifecycle {
    prevent_destroy = true
  }
}
