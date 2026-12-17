resource "google_project_service" "compute" {
  service            = "compute.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "dns" {
  service            = "dns.googleapis.com"
  disable_on_destroy = false
}

module "static-site-bucket" {
  source = "./storage_bucket"

  bucket_name      = "${var.project_id}-public"
  bucket_location  = upper(local.region)
  main_page_suffix = "index.html"
  not_found_page   = "404.html"
}

module "https_lb_to_backend_bucket" {
  source = "./load_balancer"

  bucket_name = module.static-site-bucket.bucket_name
  domain      = local.domain

  depends_on = [google_project_service.compute]
}

module "dns" {
  source = "./dns"

  dns_name   = "${local.domain}."
  visibility = "public"
  target_ip  = module.https_lb_to_backend_bucket.https_global_forwarding_rule_ip_address
  ttl        = 300

  depends_on = [google_project_service.dns]
}
