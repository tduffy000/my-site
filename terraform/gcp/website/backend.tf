terraform {
  backend "gcs" {
    bucket = "thomas-duffy-prsnl-website-tfstate"
    prefix = "website"
  }
}
