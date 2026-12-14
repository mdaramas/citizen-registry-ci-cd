variable "subscription_id" {
  type = string
}

variable "prefix" {
  type    = string
  default = "citizen-l3689"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,23}$", var.prefix))
    error_message = "Χρησιμοποιήστε 3–24 πεζούς λατινικούς χαρακτήρες, αριθμούς ή παύλες."
  }
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/citizen-l3689.pub"
}

variable "client_cidr" {
  description = "Δημόσια IP του εξουσιοδοτημένου REST client σε CIDR (/32)."
  type        = string
  validation {
    condition     = can(cidrhost(var.client_cidr, 0)) && endswith(var.client_cidr, "/32") && !strcontains(var.client_cidr, ":")
    error_message = "Απαιτείται IPv4 /32 για το δημόσιο HTTP API (εκπαιδευτική χρήση)."
  }
}

variable "admin_cidr" {
  description = "Προαιρετικό ιδιωτικό δίκτυο διαχείρισης με VNet/VPN πρόσβαση."
  type        = string
  default     = null
  validation {
    condition     = var.admin_cidr == null ? true : can(cidrhost(var.admin_cidr, 0))
    error_message = "Δώστε έγκυρο CIDR ή null."
  }
}

variable "app_vm_size" {
  type    = string
  default = "Standard_B2s"
}

variable "db_vm_size" {
  type    = string
  default = "Standard_B2s"
}

