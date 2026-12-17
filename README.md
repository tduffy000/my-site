## `thomasduffy.io`
This repo contains _everything_ behind my personal website in code! It's a static website hosted on GCP's Cloud Storage using infrastructure provisioned on GCP by [Terraform](https://www.terraform.io/docs/providers/google/index.html) and static assets which I wrote myself.

## Terraform directories

Run Terraform separately in each of these directories.

| Root | Manages | Outputs |
| --- | --- | --- |
| [state_bucket](terraform/gcp/state_bucket) | Private Terraform state bucket | [Bucket name, location and URL](terraform/gcp/state_bucket/outputs.tf) |
| [website](terraform/gcp/website) | Site bucket, load balancer and DNS | [Website infrastructure](terraform/gcp/website/outputs.tf) |

After applying a root, read its saved values from the repository root with
`terraform -chdir=terraform/gcp/state_bucket output` or
`terraform -chdir=terraform/gcp/website output`. Before the first apply,
`terraform plan` previews the proposed outputs.

## Set up Terraform state in the new project

Terraform keeps a record of the resources it manages in a state file. The
[state bucket configuration](terraform/gcp/state_bucket) manages just the private bucket
for this file in `thomas-duffy-prsnl-website`. It runs independently of the
website so the state survives a website rebuild.

Use Terraform 1.7 or newer in the 1.x series. For local development, sign in
once with [Application Default Credentials](https://cloud.google.com/docs/terraform/authentication)
using `gcloud auth application-default login`. The project ID is in the
configuration. No service account key is needed for this step.

### First run

Only do this once, before the bucket exists. Start in the repository root.
The [GCS backend](https://developer.hashicorp.com/terraform/language/backend/gcs)
needs an existing bucket, so the first apply writes state locally.

```sh
cd terraform/gcp/state_bucket
terraform init
terraform plan -out=state_bucket.tfplan
```

Check that the plan creates only `thomas-duffy-prsnl-website-tfstate`
in `us-east1`. After reviewing it, create the bucket and migrate the state.

```sh
terraform apply state_bucket.tfplan
mv backend.tf.example backend.tf
terraform init -migrate-state
```

Confirm the copy when prompted. Keep the local backup until you verify
that `terraform state list` shows `google_storage_bucket.state` and
`terraform plan` reports no changes. The remote object is
`gs://thomas-duffy-prsnl-website-tfstate/state_bucket/default.tfstate`.
Commit the backend file rename and the provider lock file. Keep state,
backups, saved plans and credentials out of Git.

### Subsequent runs

Once `backend.tf` is committed, run `terraform init` and `terraform plan`
in `terraform/gcp/state_bucket` to check the bucket. The website will use a
separate state prefix. The original website configuration and GitHub Actions
workflow below still use the old authentication setup.

## Original website deployment (2021)
This [guide](https://cloud.google.com/storage/docs/hosting-static-website), serves as a decent high level walkthrough of the setup (which they do manually).

### Terraform
[Terraform](https://www.terraform.io/) is a super useful framework developed by HashiCorp which provides a declarative language (HCL) and accompanying cli `terraform` to manage your infrastructure like code (Infrastructure-as-Code / IaC). All you have to do is specify the infrastructure you want to provision (using the `provider` modules), and **BOOM** you've got infrastructure! And you don't have to remember all the steps to put your system in a working state. 

The [website configuration](./terraform/gcp/website) provisions a managed zone for DNS, load balancers with redirect rules for HTTP -> HTTPS, and the Storage bucket containing the static assets that are the website itself.

<< TODO: tidbits like service account IAM, account.json file, SSL cert in beta, how to integrate with Google domains >>

### GitHub Actions
GitHub Actions is essentially a CI/CD pipeline built into GitHub. The nice thing is it's free for a public repository! 

The [GCS sync workflow](.github/workflows/workflow.yaml) runs manually via `workflow_dispatch` while the website infrastructure is being rebuilt. Pushes to `master` no longer trigger a deployment.

Here we've made use of the following secrets that you can add to a GitHub repository:
* `GCP_PROJECT_ID`: The project id where your infrastructure lives on GCP.
* `GCP_SA_KEY`: This is your `account.json` file in base64 encoding. 
* `GCS_BUCKET`: The name of the bucket you provisioned (should be equivalent to your site's URL)

### Frontend
The static assets (e.g. the HTML pages and CSS configuration) live within [site/public](site/public). The beauty of the storage bucket approach is we can just place our assets in the bucket and they will get served by GCP as the "website" upon request. So, for now, we've just hand-written the HTML files to get this baby in the air.
