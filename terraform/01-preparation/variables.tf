variable "subscription_id" {
  description = "Azure subscription ID (αποκλειστικά εκπαιδευτική συνδρομή)."
  type        = string
}

variable "location" {
  type    = string
  default = "westeurope"
}

variable "prefix" {
  type    = string
  default = "citizen-l3689"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,23}$", var.prefix))
    error_message = "Χρησιμοποιήστε 3–24 πεζούς λατινικούς χαρακτήρες, αριθμούς ή παύλες."
  }
}

variable "git_ref" {
  description = "Το πλήρες commit SHA του terraform-cloud που θα ενσωματωθεί στην εικόνα."
  type        = string
  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.git_ref))
    error_message = "Απαιτείται πλήρες Git commit SHA (40 πεζοί hex χαρακτήρες)."
  }
}

variable "image_version" {
  type    = string
  default = "1.0.0"
  validation {
    condition     = can(regex("^[0-9]+[.][0-9]+[.][0-9]+$", var.image_version))
    error_message = "Χρησιμοποιήστε αριθμητική έκδοση x.y.z."
  }
}

variable "builder_vm_size" {
  type    = string
  default = "Standard_D2s_v5"
}

