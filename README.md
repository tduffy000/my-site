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

## Pull request checks

The [Terraform workflow](.github/workflows/terraform-plan.yaml) runs two
independent checks on pull requests into `master` or `main`.

- `Terraform plan (state_bucket)`
- `Terraform plan (website)`

Both run on every update to the PR, including changes outside Terraform.
Each checks formatting, initializes its own GCS backend, validates the
configuration and runs a plan. A successful plan can propose changes.
Review the Plan step in both job logs before merging. Neither job applies
changes or uploads a saved plan. Fork and Dependabot PRs skip these jobs
because they need private state and Google credentials.

### GitHub credentials

| Scope | Secret | Purpose |
| --- | --- | --- |
| Repository Actions secrets | `GCP_TF_PLAN_KEY` | Dedicated planning service account for PRs |
| `GCP_Terraform` environment | `GCP_TF_KEY` | Production service account `github-tf` for manual runs from `master` |

Both actions expect raw service account JSON. Keep the production key out of
repository secrets. In **Settings → Environments → GCP_Terraform**, restrict
deployment branches to `master` and configure any required reviewers.

Give the planning account read access to the resources Terraform refreshes,
including the website bucket's IAM policy. On the existing state bucket,
allow object reads and listing. Use an [IAM condition](https://cloud.google.com/iam/docs/conditions-resource-attributes)
to limit object creation and deletion to `state_bucket/default.tflock` and
`website/default.tflock` for state locking. Initialize new state objects
with a trusted account first. Only trusted contributors should be able to
push branches that can read private state.

### Manual Terraform runs

After merging the [production workflow](.github/workflows/terraform-apply.yaml),
open **Actions → Terraform production → Run workflow**. Select `master` and
either `website` or `state_bucket`. Leave **Apply** unchecked for a preview.
Inspect the plan and commit before running again with **Apply** checked.
That run creates a fresh plan and immediately applies it after any GitHub
environment approvals. It never downloads a plan from a PR.

Merging a PR does not deploy infrastructure or upload website files.

## Terraform state

Terraform keeps a record of the resources it manages in a state file. The
[state bucket configuration](terraform/gcp/state_bucket) manages just the private bucket
for this file in `thomas-duffy-prsnl-website`. It runs independently of the
website so the state survives a website rebuild.

Use Terraform 1.7 or newer in the 1.x series. For local development, sign in
once with [Application Default Credentials](https://cloud.google.com/docs/terraform/authentication)
using `gcloud auth application-default login`. The project ID is in the
configuration. No service account key is needed for this step.

### Check the existing state bucket

The private bucket already exists. The two Terraform roots use distinct
objects in `gs://thomas-duffy-prsnl-website-tfstate` under `state_bucket/`
and `website/`. Run these commands from the repository root to check the
bucket and its state.

```sh
terraform -chdir=terraform/gcp/state_bucket init
terraform -chdir=terraform/gcp/state_bucket state list
terraform -chdir=terraform/gcp/state_bucket plan
```

<details>
<summary>One-time setup for a new state bucket</summary>

Only do this once, before the bucket exists. Start in the repository root.
The [GCS backend](https://developer.hashicorp.com/terraform/language/backend/gcs)
needs an existing bucket, so use a fresh checkout and temporarily move the
backend configuration aside for the first apply.

```sh
cd terraform/gcp/state_bucket
mv backend.tf backend.tf.example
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
Keep the provider lock file in Git. Keep state,
backups, saved plans and credentials out of Git.

</details>

## Website infrastructure

From the repository root, initialize the website backend and review a plan.

```sh
cd terraform/gcp/website
terraform init
terraform validate
terraform plan -out=website.tfplan
terraform show website.tfplan
```

Check that the project is `thomas-duffy-prsnl-website`. Only the
`thomas-duffy-prsnl-website-public` bucket should grant public read access.
The plan manages the Compute Engine and Cloud DNS APIs, Cloud CDN, a shared
IPv4 address, HTTP and HTTPS forwarding rules, a managed certificate and
a DNSSEC-enabled zone. The load balancer and DNS zone incur charges even
when the site has no visitors.

Once reviewed, apply the saved plan from the same directory. This command
starts immediately without another approval prompt.

```sh
terraform apply website.tfplan
terraform output site_bucket_name
terraform output root_static_external_ip_address
terraform output dns_name_servers
```

### Publish and connect the domain

Terraform creates the bucket empty. To upload the files manually, sign in
to the CLI with `gcloud auth login` if needed. From the repository root,
check the destination and preview the upload.

```sh
bucket=$(terraform -chdir=terraform/gcp/website output -raw site_bucket_name)
gcloud storage rsync --recursive --dry-run site/public "gs://$bucket"
```

Verify the destination is `gs://thomas-duffy-prsnl-website-public` and only
public files are listed. Repeat the sync without `--dry-run` to publish.
The legacy GitHub Actions workflow remains manual and still needs updating.

Before changing Squarespace, verify both A records directly against the new
nameservers and restore any needed mail or verification records. Remove the
old DNSSEC DS record at the registrar and wait for cached copies to expire
before switching to the nameservers in `dns_name_servers`. Once delegation
works, publish the new zone's DS record and verify DNSSEC. Follow the
[Cloud DNS guidance](https://docs.cloud.google.com/dns/docs/registrars).
The certificate can remain pending until both names resolve publicly to
the load balancer. Once it is active, check that HTTP and `www` requests
redirect to `https://thomasduffy.io` and preserve the path and query.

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
