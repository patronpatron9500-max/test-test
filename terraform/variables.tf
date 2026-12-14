variable "resource_group" {
  description = "Contract value 'resource_group'."
  type        = string
  default     = "rg-tikner-test"
}

variable "location" {
  description = "Contract value 'location'."
  type        = string
  default     = "francecentral"
}

variable "address_space" {
  description = "Contract value 'address_space'."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_endpoint_subnet_prefix" {
  description = "Contract value 'private_endpoint_subnet_prefix'."
  type        = string
  default     = "10.0.1.0/24"
}

variable "storage_account_name" {
  description = "Contract value 'storage_account_name'."
  type        = string
  default     = "sttiknertest01"
}

variable "account_tier" {
  description = "Contract value 'account_tier'."
  type        = string
  default     = "Standard"
}

variable "replication_type" {
  description = "Contract value 'replication_type'."
  type        = string
  default     = "LRS"
}
