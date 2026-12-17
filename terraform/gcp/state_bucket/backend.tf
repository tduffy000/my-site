terraform {
  backend "gcs" {
    bucket = "thomas-duffy-prsnl-website-tfstate"
    prefix = "state_bucket"
  }
}
