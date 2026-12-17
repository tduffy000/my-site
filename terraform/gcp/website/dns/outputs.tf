output "dns_managed_zone_id" {
  value = google_dns_managed_zone.site.id
}

output "name_servers" {
  value = google_dns_managed_zone.site.name_servers
}
