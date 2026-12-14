bucket    = "awlsring-homelab-tfstate"
region    = "us-east-1"
endpoints = { s3 = "https://10.0.10.180:9000" }

use_lockfile                = true
use_path_style              = true
skip_credentials_validation = true
skip_region_validation      = true
skip_requesting_account_id  = true
skip_metadata_api_check     = true
