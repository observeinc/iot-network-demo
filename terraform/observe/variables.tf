variable "observe_customer_id" {
  type      = string
  sensitive = true
}

variable "observe_api_token" {
  type      = string
  sensitive = true
}

variable "observe_domain" {
  type    = string
  default = "observeinc.com"
}

variable "workspace_name" {
  type    = string
  default = "Default"
}
