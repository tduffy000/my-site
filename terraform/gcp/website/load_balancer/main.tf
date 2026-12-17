resource "google_compute_backend_bucket" "site" {
  name        = "static-bucket"
  bucket_name = var.bucket_name
  enable_cdn  = true

  cdn_policy {
    cache_mode = "CACHE_ALL_STATIC"
  }
}

resource "google_compute_global_address" "site" {
  name         = "site-external-address"
  ip_version   = "IPV4"
  address_type = "EXTERNAL"
}

resource "google_compute_managed_ssl_certificate" "main" {
  name = "site-ssl-cert"

  managed {
    domains = [var.domain, "www.${var.domain}"]
  }
}

resource "google_compute_url_map" "bucket" {
  name            = "static-bucket-url-map"
  default_service = google_compute_backend_bucket.site.id

  host_rule {
    hosts        = ["www.${var.domain}"]
    path_matcher = "www"
  }

  path_matcher {
    name = "www"

    default_url_redirect {
      host_redirect = var.domain
      strip_query   = false
    }
  }
}

resource "google_compute_target_https_proxy" "main" {
  name             = "my-site-https-proxy"
  url_map          = google_compute_url_map.bucket.id
  ssl_certificates = [google_compute_managed_ssl_certificate.main.id]
}

resource "google_compute_global_forwarding_rule" "https" {
  name                  = "https-rule"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  target                = google_compute_target_https_proxy.main.id
  port_range            = 443
  ip_address            = google_compute_global_address.site.address
}

resource "google_compute_url_map" "redirect" {
  name = "http-redirect-url-map"

  default_url_redirect {
    host_redirect  = var.domain
    https_redirect = true
    strip_query    = false
  }
}

resource "google_compute_target_http_proxy" "redirect" {
  name    = "my-site-http-proxy"
  url_map = google_compute_url_map.redirect.id
}

resource "google_compute_global_forwarding_rule" "http" {
  name                  = "http-rule"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  target                = google_compute_target_http_proxy.redirect.id
  port_range            = 80
  ip_address            = google_compute_global_address.site.address
}
