resource "google_compute_network" "this" {
  name                    = "${var.name_prefix}-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "private" {
  name                     = "${var.name_prefix}-private-subnet"
  ip_cidr_range            = var.subnet_cidr
  region                   = var.region
  network                  = google_compute_network.this.id
  private_ip_google_access = true # Izinkan akses Google APIs tanpa public IP
}

# Cloud Router & Cloud NAT untuk akses internet keluar (egress) dari private VM
resource "google_compute_router" "nat_router" {
  name    = "${var.name_prefix}-router"
  region  = var.region
  network = google_compute_network.this.id
}

resource "google_compute_router_nat" "this" {
  name                               = "${var.name_prefix}-nat"
  router                             = google_compute_router.nat_router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

# Firewall: Izinkan SSH hanya melalui Google Identity-Aware Proxy (IAP), bukan 0.0.0.0/0!
resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "${var.name_prefix}-allow-iap-ssh"
  network = google_compute_network.this.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"] # Range IP resmi Google IAP
  target_tags   = ["app-server"]
}

# Firewall: Izinkan traffic aplikasi hanya dari internal subnet
resource "google_compute_firewall" "allow_internal_http" {
  name    = "${var.name_prefix}-allow-internal-http"
  network = google_compute_network.this.name

  allow {
    protocol = "tcp"
    ports    = ["8080"]
  }

  source_ranges = [var.subnet_cidr]
  target_tags   = ["app-server"]
}
