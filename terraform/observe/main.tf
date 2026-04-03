terraform {
  required_version = ">= 1.2.0"

  required_providers {
    observe = {
      source  = "observeinc/observe"
      version = "~> 0.14"
    }
  }
}

provider "observe" {
  customer  = var.observe_customer_id
  api_token = var.observe_api_token
  domain    = var.observe_domain
}
