# The state bucket and its dataset are bootstrapped outside OpenTofu.
resource "truenas_periodic_snapshot_task" "state" {
  dataset        = "WD-6D-8T/s3/awlsring-homelab-tfstate"
  recursive      = false
  lifetime_value = 7
  lifetime_unit  = "DAY"
  naming_schema  = "tofu-%Y-%m-%d_%H-%M"
  enabled        = true

  schedule = {
    minute = "15"
    hour   = "*"
    dom    = "*"
    month  = "*"
    dow    = "*"
  }
}
