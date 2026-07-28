# AWS Infrastructure Task

## Overview

Terraform that provisions a small AWS service and a separate serverless
component, plus a GitHub Actions pipeline to validate and deploy it.

Two independent things get built:

1. A web service. One EC2 instance running httpd, behind an Application Load
   Balancer, reachable over a public endpoint.
2. A serverless component. A Lambda that returns the current UTC time, exposed
   through an API Gateway HTTP API.

They are deliberately separate. The brief allows Lambda for the compute tier but
then requires a second Lambda for the serverless requirement, so using EC2 for
the web tier keeps the two components genuinely distinct.

## Architecture

```mermaid
flowchart TB
    user([Client / Browser])

    subgraph AWS["AWS Region (eu-west-2)"]
        subgraph VPC["VPC 10.0.0.0/16"]
            subgraph AZs["Public subnets across 2 AZs"]
                ALB[Application Load Balancer]
                EC2[EC2 instance<br/>Amazon Linux 2023<br/>httpd]
            end
        end

        APIGW[API Gateway<br/>HTTP API]
        LAMBDA[Lambda function<br/>returns UTC time]
        CW[CloudWatch Logs]
    end

    user -->|HTTP :80| ALB
    ALB -->|forward to target group| EC2
    user -->|HTTPS GET /time| APIGW
    APIGW -->|AWS_PROXY| LAMBDA
    LAMBDA -.->|logs| CW

    EC2 -. "instance SG allows :80 from ALB SG only" .- ALB
```

There are two public entry points:

- `http://<alb-dns-name>/` for the EC2 web service
- `https://<api-id>.execute-api.<region>.amazonaws.com/time` for the Lambda

Only one of those is HTTPS, which is worth explaining rather than leaving as an
apparent inconsistency. API Gateway is HTTPS only and terminates TLS with an AWS
managed certificate, because AWS owns `execute-api.<region>.amazonaws.com` and
holds the certificate for it. The load balancer gets no equivalent. ACM will
only issue a public certificate for a domain you can prove you control, and
`elb.amazonaws.com` is not yours, so HTTPS on the ALB needs a domain you own.
See the assumptions at the end.

## Verified deployment

Both endpoints, captured from a real apply in `eu-west-2`.

The web service, served by httpd on EC2 through the load balancer:

![Web service responding through the Application Load Balancer](docs/screenshots/web-service.png)

The serverless component, returning the current UTC time:

![Lambda returning the current UTC time through API Gateway](docs/screenshots/lambda-time.png)

The instance was also confirmed unreachable on its own public IP while the same
content served correctly through the load balancer, which is the chained
security group doing its job.

The URLs in these screenshots are point in time. The stack was destroyed after
verification rather than left running, so they no longer resolve. `terraform
apply` recreates the whole thing in about four minutes.

## Repository layout

```text
.
├── README.md
├── main.tf                 # Composition only, wires the three modules
├── variables.tf            # Root inputs, with validation on environment
├── outputs.tf              # The two public endpoints, plus VPC id
├── providers.tf            # AWS provider and default tags
├── versions.tf             # Version constraints, commented S3 backend
├── .terraform.lock.hcl     # Resolved provider versions, committed on purpose
├── .gitignore
├── environments/
│   ├── dev.tfvars          # The one that gets deployed
│   ├── staging.tfvars      # Prod network shape, dev sizing
│   └── prod.tfvars         # Shape of the separation, not deployed
├── .github/workflows/
│   └── terraform.yml       # validate on every push, plan on PR, apply on main
├── docs/screenshots/       # Evidence of the deployed endpoints responding
└── modules/
    ├── network/            # VPC, two public subnets, IGW, routing
    ├── web/                # Security groups, instance profile, EC2, ALB
    └── serverless/         # Lambda, IAM, log group, API Gateway
        └── src/handler.py
```

Each module holds the same four files: `main.tf`, `variables.tf`, `outputs.tf`
and `versions.tf`. They are collapsed above to keep the tree readable.

Three modules with a thin root was the main structural decision. Each concern
reads on its own and the root file stays short enough to take in at a glance.
For a project this size a single directory would also have worked, but it would
not have shown how the pieces are meant to be composed.

## Prerequisites

- Terraform 1.10.0 or newer, which is the floor for native S3 state locking
- AWS CLI v2, for credentials and for invoking the Lambda directly
- An AWS account, ideally Free Tier eligible, see the cost note below
- Credentials configured locally, via `aws configure`, `AWS_PROFILE`, or an
  assumed role

The credentials need to create VPC, EC2, ELB, IAM, Lambda, API Gateway and
CloudWatch Logs resources. IAM is the one that catches people out: this stack
creates two roles and an instance profile, so a policy that allows everything
except `iam:CreateRole` will get most of the way through an apply and then fail
partway. If you are on a restricted account, check that first.

## Deploying

Clone the repository and confirm which account you are pointed at. Terraform
will happily build this in the wrong account if your shell is set to one.

```bash
git clone https://github.com/ozzyaluyi/aws-terraform-task.git
cd aws-terraform-task

aws sts get-caller-identity
```

Initialise, review the plan, then apply. Pass the environment file so you are
never relying on whatever the defaults happen to be.

```bash
terraform init
terraform plan  -var-file=environments/dev.tfvars
terraform apply -var-file=environments/dev.tfvars
```

`plan` should report **26 resources to add** and nothing to change or destroy.
If it wants to change or destroy something, you are running against state that
already has this stack in it, so stop and work out why.

Apply takes roughly four minutes. Most of that is the load balancer, which
alone takes about three.

On success you get four outputs:

```text
lambda_function_name = "aws-terraform-task-dev-time"
lambda_invoke_url    = "https://<api-id>.execute-api.eu-west-2.amazonaws.com/time"
vpc_id               = "vpc-..."
web_url              = "http://aws-terraform-task-dev-alb-<id>.eu-west-2.elb.amazonaws.com"
```

Check both endpoints. Each should return HTTP 200.

```bash
curl "$(terraform output -raw web_url)"
curl "$(terraform output -raw lambda_invoke_url)"
```

Tear it down when you are finished. This stack is not free to leave running,
see the cost note below.

```bash
terraform destroy
```

Defaults are `eu-west-2` and `dev`, both overridable, for example
`terraform apply -var="aws_region=eu-west-1"`.

State is local by default, so the person who ran `terraform apply` is the only
one who can cleanly destroy it. Before more than one person works on this,
enable the remote backend described below.

The ALB health check needs a minute or so after apply before the target goes
healthy, because user data has to install httpd first. A 503 immediately after
apply usually just means the target is still registering.

The Lambda can also be invoked directly, without going through API Gateway:

```bash
aws lambda invoke \
  --function-name "$(terraform output -raw lambda_function_name)" \
  --cli-binary-format raw-in-base64-out \
  response.json && cat response.json
```

## Cost

Rates are on demand in `eu-west-2`, excluding VAT, taken from the AWS Pricing
API on 27 July 2026. They move, so check the pricing calculator before relying
on them.

| Component | Rate | Per month if left running |
| :-- | :-- | :-- |
| Application Load Balancer | 0.02646 USD per hour, plus 0.0084 per LCU hour | about 19.32 USD |
| EC2 `t3.micro` | 0.0118 USD per hour | about 8.61 USD |
| EBS `gp3` root volume, 8 GB | 0.0928 USD per GB month | about 0.74 USD |
| API Gateway HTTP API | 1.16 USD per million requests | negligible |
| Lambda | per request and per GB second | negligible |
| CloudWatch Logs | ingestion and storage, 14 day retention | pennies |
| VPC, subnets, internet gateway, route tables, security groups, IAM | no charge | nil |

That is roughly **0.04 USD per hour, 0.94 per day, or 29 per month** on an
account past its first 12 months.

On a Free Tier eligible account most of this is covered, and 750 free monthly
hours go further than they sound because a month is 730 hours, so one load
balancer can run continuously.

The EC2 line needs a caveat rather than a blanket claim. The 12 month allowance
is 750 hours of `t2.micro` in regions that offer t2, and only falls back to
`t3.micro` where t2 is unavailable. `eu-west-2` offers both, so `t3.micro` may
bill at the rate above rather than being covered. It is still the better
instance, cheaper per hour than `t2.micro` and with twice the vCPU, so the
default stays. Switch `instance_type` to `t2.micro` if Free Tier coverage
matters more than the specification.

The Lambda allowance of 1 million requests and 400,000 GB seconds is permanent
rather than 12 month limited, so the serverless half stays free whatever the
account age.

Three things worth drawing out.

The load balancer is two thirds of the cost and is billed by the hour whether
or not anything is talking to it. Idle traffic does not make it cheaper.

Burstable instances have a second charge that does not appear in an hourly
rate. t3 defaults to `unlimited` credits, which bills sustained CPU above the
baseline as a surplus charge on top of the figures above. This stack pins
`cpu_credits = "standard"`, so the instance throttles instead of billing and
the EC2 cost is bounded by construction rather than by assuming traffic stays
low.

There is deliberately no NAT gateway. Moving the instance into private subnets,
which the production notes recommend, needs one at 0.05 USD per hour plus 0.05
per GB processed, so about 36.50 USD per month before any traffic. That single
change would cost more than everything in the table above combined. It is the
right call for production and the wrong one for a Free Tier demo, which is why
it sits in the improvements section rather than in the code.

Nothing here is expensive for an hour of testing, but this is not a stack to
leave running. `terraform destroy` when you are done.

## CI

`.github/workflows/terraform.yml` has three jobs.

`validate` runs on every pull request and push. It does `fmt -check`,
`init -backend=false` and `validate`, none of which need AWS credentials, so
formatting and syntax are always checked even on a clone with no account
attached.

`plan` runs on pull requests, once per environment as a matrix over `dev`,
`staging` and `prod`, so a change that only breaks prod still gets caught on the
PR. `fail-fast` is off so one failing environment doesn't hide the others.

`apply` runs only on push to main, against `dev` only, through a `production`
GitHub environment that can require a reviewer before it proceeds. Promoting to
staging or prod should be a deliberate act rather than something that falls out
of a merge.

Both of those authenticate with GitHub OIDC. The workflow requests a short
lived OIDC token and exchanges it for a scoped IAM role via
`sts:AssumeRoleWithWebIdentity`. Nothing long lived is stored in GitHub, which
is usually the weakest point in a Terraform pipeline.

They are also gated on `vars.AWS_ROLE_ARN != ''` and skip when it is unset,
rather than failing on a missing secret. To switch them on:

1. Create an IAM OIDC identity provider for `token.actions.githubusercontent.com`.
2. Create a role whose trust policy pins `sub` to this repository and branch,
   for example `repo:<owner>/<repo>:ref:refs/heads/main`. Scoping the trust
   policy this tightly is what stops another repository assuming the role.
3. Add the role ARN as a repository variable called `AWS_ROLE_ARN`.
4. Create a `production` environment and add required reviewers.

## Security decisions

- Chained security groups. The instance accepts port 80 only from the ALB's
  security group, not from a CIDR, so it is never reachable on its own. The
  ALB's egress is scoped back to the instance group rather than left open, since
  that is the only thing it ever talks to. Rules are separate resources rather
  than inline blocks, which is what makes that reference possible without a
  dependency cycle.
- No SSH and no key pair. The instance carries an instance profile with only
  `AmazonSSMManagedInstanceCore`, so administration goes through Session
  Manager, which is IAM authorised and audited.
- IMDSv2 required, so an SSRF bug in the application cannot be turned into
  credential theft from the metadata endpoint.
- Encrypted root volume.
- The Lambda execution role has the basic execution policy and nothing else,
  and API Gateway's invoke permission is scoped to that one API's ARN.
- The AMI filter matches `al2023-ami-2023.*` rather than `al2023-ami-*`. The
  looser pattern also matches the minimal images, which would make the selected
  AMI depend on AWS publishing order and would drop the SSM Agent.
- Log retention is set explicitly at 14 days. If Lambda creates its own log
  group it keeps logs forever, which costs money quietly.
- Default tags on every resource, for cost allocation and later policy checks.

## Environments

`environments/` holds one file per environment: `dev`, `staging` and `prod`.
Nothing secret goes in them, so they are committed. The blanket `*.tfvars`
ignore is still in place for anything else.

They differ in more than a name. Each gets its own non overlapping VPC CIDR so
they could be peered later, and only dev is open to the internet. Staging and
prod restrict `allowed_http_cidr` to a placeholder range that would be swapped
for a real office or VPN range. Staging runs prod's network shape at dev's
sizing, which is the point of having it.

The environment name is part of every resource name, not just the tags. The
root builds a prefix out of `project_name` and `environment`, so a dev stack and
a prod stack can sit in the same account without both trying to create
`aws-terraform-task-alb`.

One caveat worth being straight about. Var files separate configuration, not
state. With local state, or with a single backend key, applying prod would write
over the same state file as dev, which is the exact accident this is supposed to
prevent. State separates at init time, with a different key per environment:

```bash
terraform init -backend-config="key=dev/terraform.tfstate"
terraform init -backend-config="key=prod/terraform.tfstate" -reconfigure
```

That only applies once the S3 backend below is switched on. Until then this is
a single local state file and a single environment, which is why `prod.tfvars`
is here to show the shape rather than to be applied.

## Remote state

State is local here, which is fine for one person and one environment. Anything
shared needs a remote backend with locking. The block is in `versions.tf`,
commented out:

```hcl
backend "s3" {
  bucket       = "aws-terraform-task-tfstate-<unique-suffix>"
  key          = "global/terraform.tfstate"
  region       = "eu-west-2"
  encrypt      = true
  use_lockfile = true
}
```

S3 holds the state, with versioning and encryption enabled on the bucket so a
bad apply can be rolled back.

Locking is `use_lockfile`, which is worth explaining because most examples still
show something else. Terraform used to need a DynamoDB table to hold the lock,
because S3 had no way to say "create this object only if it does not already
exist". S3 gained conditional writes in 2024, so Terraform 1.10 added native
locking: it writes a `.tflock` object next to the state and the conditional
write itself is the mutex. `dynamodb_table` was deprecated in 1.11.

That removes a whole resource, its IAM policy and its cost from the design, and
there is no longer a second store that can drift out of step with the first.

The bucket still has to exist before the backend is enabled, so it is a one time
bootstrap in a separate configuration. Managing the state store in the state it
stores is a chicken and egg problem worth avoiding.

## What I would change for production

Security. Move the instance into private subnets with a NAT gateway for egress,
so nothing in the compute tier has a public IP. Terminate TLS at the ALB with an
ACM certificate and redirect 80 to 443, and put WAF in front. Turn on ALB access
logs and VPC flow logs, neither of which are enabled here, so traffic is
auditable after the fact. At account level, GuardDuty, Security Hub, Config
rules and CloudTrail centralised into a separate logging account.

Scalability. Replace the single instance with an Auto Scaling Group across both
AZs, target tracking on CPU or request count. If the workload were containerised
I would use ECS Fargate instead and stop managing instances at all. CloudFront
in front for static content and edge caching.

Reliability. At least two instances across two AZs, which is why the ALB already
spans two. CloudWatch alarms on target health, 5xx rate and latency, wired to
notifications. The single instance here is the obvious weak point: it is a
deliberate Free Tier tradeoff, not an oversight.

Environments. Separate state per environment and per environment root
configurations rather than workspaces. Workspaces share a backend key structure
and make it too easy to apply to the wrong place, and they do not let
environments diverge in configuration.

Delivery. Add Checkov or tfsec to the pipeline and post the plan as a PR
comment, so non compliant changes are visible before merge rather than after.

## Assumptions

- One instance is enough for the demo. HA is described above rather than built,
  to stay inside Free Tier.
- The web tier sits in public subnets for simplicity. Production would not.
- `eu-west-2` as the default region, since the workload is UK based.
- HTTP rather than HTTPS on the load balancer, because a certificate needs a
  domain I own and ACM will not issue one for `elb.amazonaws.com`. The Lambda
  endpoint is HTTPS because API Gateway terminates TLS with an AWS managed
  certificate on its own domain. Production would put a real domain and an ACM
  certificate in front of the ALB, as described above.
