output "app_image_id" {
  value      = local.image_ids["app"]
  depends_on = [terraform_data.build]
}

output "db_image_id" {
  value      = local.image_ids["db"]
  depends_on = [terraform_data.build]
}

output "location" {
  value = var.location
}

output "git_ref" {
  value = var.git_ref
}

