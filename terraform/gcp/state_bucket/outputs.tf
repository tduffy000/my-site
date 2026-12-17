output "state_bucket" {
  description = "Bucket name for the Terraform GCS backend."
  value       = google_storage_bucket.state.name
}

output "state_bucket_location" {
  description = "Google Cloud location of the Terraform state bucket."
  value       = google_storage_bucket.state.location
}

output "state_bucket_url" {
  description = "Cloud Storage URL of the Terraform state bucket."
  value       = google_storage_bucket.state.url
}
